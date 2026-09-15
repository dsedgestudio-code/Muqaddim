// ═══════════════════════════════════════════════════════════════════════════
// send-push · the only thing in this system that talks to FCM
//
// Called by the `trg_push_notification` trigger on `in_app_notifications`
// (patch 127 §4), once per notification row, with the row's own fields. Looks
// up that user's devices, sends one FCM message per device, and prunes any
// token FCM says is dead.
//
// ── WHY THIS IS AN EDGE FUNCTION AND NOT SQL ──────────────────────────────
// FCM's legacy server-key API was shut down in 2024. The v1 API authenticates
// with an OAuth2 access token signed RS256 from a Google service account.
// Postgres cannot do that: pgcrypto has no RSA signing, and `pgjwt` is HS256
// only. So the signing has to happen somewhere with a real crypto library, and
// Deno's WebCrypto is the closest one to the database.
//
// ── SECRETS THIS NEEDS ────────────────────────────────────────────────────
//   key  (or FIREBASE_SERVICE_ACCOUNT)  the whole service-account JSON,
//        as one string. Both names are accepted — see serviceAccountJson().
//   SUPABASE_URL              set automatically by Supabase
//   SUPABASE_SERVICE_ROLE_KEY set automatically by Supabase
// ═══════════════════════════════════════════════════════════════════════════

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

interface Payload {
  /// Absent on a self-test — see the `selftest` branch in the handler.
  user_id?: string;

  /// Everyone getting this same title and body, when the database batched a
  /// fan-out into one call. Takes precedence over [user_id]; see the handler.
  recipients?: string[];
  title: string;
  body: string;
  type: string;
  data?: Record<string, unknown>;

  /// Diagnostic only. See the handler; delivers to nobody.
  selftest?: boolean;
}

// ⚠️ CACHED, AND THAT IS NOT A MICRO-OPTIMISATION. Google's token endpoint
// rate-limits, and a busy wall fan-out calls this function once PER RECIPIENT
// — a circle of thirty means thirty invocations in a second. Minting a fresh
// token each time is how you get 429s that look like FCM being down.
//
// The cache lives for the life of the isolate, which Supabase reuses across
// invocations. A cold start just mints a new one.
let cachedToken: { value: string; expiresAt: number } | null = null;

function base64url(input: ArrayBuffer | string): string {
  const bytes = typeof input === 'string'
    ? new TextEncoder().encode(input)
    : new Uint8Array(input);
  let binary = '';
  for (const b of bytes) binary += String.fromCharCode(b);
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

/// Turn the service account's PEM private key into something WebCrypto accepts.
async function importKey(pem: string): Promise<CryptoKey> {
  const body = pem
    .replace(/-----BEGIN PRIVATE KEY-----/, '')
    .replace(/-----END PRIVATE KEY-----/, '')
    .replace(/\s+/g, '');
  const der = Uint8Array.from(atob(body), (c) => c.charCodeAt(0));
  return await crypto.subtle.importKey(
    'pkcs8',
    der.buffer,
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign'],
  );
}

/// Mint a Google OAuth2 access token scoped to FCM.
async function accessToken(sa: {
  client_email: string;
  private_key: string;
  token_uri: string;
}): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  // 60s of slack: a token that expires while in flight fails the send, and the
  // trigger has already returned so nothing retries it.
  if (cachedToken && cachedToken.expiresAt > now + 60) return cachedToken.value;

  const header = base64url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const claims = base64url(JSON.stringify({
    iss: sa.client_email,
    scope: 'https://www.googleapis.com/auth/firebase.messaging',
    aud: sa.token_uri,
    iat: now,
    exp: now + 3600,
  }));

  const key = await importKey(sa.private_key);
  const signature = await crypto.subtle.sign(
    'RSASSA-PKCS1-v1_5',
    key,
    new TextEncoder().encode(`${header}.${claims}`),
  );
  const jwt = `${header}.${claims}.${base64url(signature)}`;

  const res = await fetch(sa.token_uri, {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion: jwt,
    }),
  });
  if (!res.ok) {
    throw new Error(`token endpoint ${res.status}: ${await res.text()}`);
  }
  const json = await res.json();
  cachedToken = { value: json.access_token, expiresAt: now + json.expires_in };
  return json.access_token;
}

/// The Firebase service-account JSON, under whichever name it was saved.
///
/// ⚠️ TWO NAMES ACCEPTED ON PURPOSE. The secret on this project is called
/// `key` — that is what it was created as, and renaming a live secret is a
/// step that breaks push for however long it takes to notice. The documented
/// name is `FIREBASE_SERVICE_ACCOUNT` and it is preferred when both exist, so
/// a later rename is a no-op here rather than an outage.
///
/// `key` is a poor name for a secret in a project that will grow more of
/// them — worth renaming when there is a quiet moment, not urgently.
function serviceAccountJson(): string | undefined {
  return Deno.env.get('FIREBASE_SERVICE_ACCOUNT') ?? Deno.env.get('key');
}

Deno.serve(async (req: Request) => {
  try {
    const payload: Payload = await req.json();

    const raw = serviceAccountJson();
    if (!raw) {
      return new Response(
        JSON.stringify({
          error: 'no service account secret found (looked for: key, ' +
            'FIREBASE_SERVICE_ACCOUNT)',
        }),
        { status: 500, headers: { 'Content-Type': 'application/json' } },
      );
    }
    const sa = JSON.parse(raw);

    // Service role: this reads another user's device rows, which RLS
    // deliberately forbids to everyone. The function is only reachable with
    // the key the trigger sends, and it never returns a token to the caller.
    const supabase = createClient(
      Deno.env.get('SUPABASE_URL')!,
      Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,
    );

    const token = await accessToken(sa);
    const url =
      `https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`;

    // ── SELF-TEST ───────────────────────────────────────────────────────
    //
    // ⚠️ THIS DELIVERS TO NOBODY, ON PURPOSE. It targets an FCM TOPIC that
    // nothing subscribes to, so no phone anywhere receives it. What it does
    // is force FCM to accept our OAuth token and validate the message shape
    // and hand back a message id — the one link in the chain that cannot be
    // proven without a real device, and the one most likely to be subtly
    // wrong (a malformed private key, a bad scope, a clock skew).
    //
    // It exists because the alternative is finding out FCM rejects us on the
    // day the first person installs the app. Reachable only with the
    // service-role JWT, like everything else here.
    if (payload.selftest) {
      const res = await fetch(url, {
        method: 'POST',
        headers: {
          'Authorization': `Bearer ${token}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          message: {
            topic: 'push_selftest',
            notification: {
              title: payload.title,
              body: payload.body,
            },
          },
        }),
      });
      return new Response(
        JSON.stringify({
          selftest: true,
          fcm_status: res.status,
          fcm_response: await res.text(),
          project: sa.project_id,
          service_account: sa.client_email,
        }),
        { headers: { 'Content-Type': 'application/json' } },
      );
    }

    // ── ⚠️ ONE MESSAGE, MANY RECIPIENTS ─────────────────────────────────
    //
    // A fan-out notification — an announcement, a wall post, a Rudad due —
    // is ONE INSERT ... SELECT that writes an identical title and body to
    // every member of a halqa. Called `FOR EACH ROW`, that became one
    // invocation of this function per recipient: a halqa of 500 meant 500
    // pg_net queue rows, 500 cold isolates, 500 mints of the same OAuth
    // token — which is exactly the 429 storm the cache above was added to
    // prevent, arriving by a different door.
    //
    // `recipients` collapses all of that into one invocation holding one
    // token and one device query. FCM still needs a call per token (v1
    // retired the batch endpoint, and topics would mean subscribing every
    // device to a halqa topic — a bigger change than this is worth), but
    // everything in front of FCM is now paid once.
    //
    // `user_id` is still honoured so a single-recipient caller, and the
    // self-test, keep working unchanged.
    const recipients = payload.recipients ??
      (payload.user_id ? [payload.user_id] : []);
    if (recipients.length === 0) {
      return new Response(
        JSON.stringify({ sent: 0, reason: 'no recipients' }),
        { headers: { 'Content-Type': 'application/json' } },
      );
    }

    const { data: devices, error } = await supabase
      .from('user_devices')
      .select('fcm_token, platform')
      .in('user_id', recipients);

    if (error) throw error;
    // Nobody registered a device. Not an error — most people will not have
    // opened the app since push shipped.
    if (!devices || devices.length === 0) {
      return new Response(JSON.stringify({ sent: 0, reason: 'no devices' }), {
        headers: { 'Content-Type': 'application/json' },
      });
    }



    const dead: string[] = [];
    let sent = 0;

    for (const device of devices) {
      const message = {
        message: {
          token: device.fcm_token,
          notification: { title: payload.title, body: payload.body },
          // Every value must be a STRING. FCM rejects the whole message on a
          // number or a nested object, with a 400 that names the field but not
          // the rule.
          data: {
            type: payload.type,
            ...Object.fromEntries(
              Object.entries(payload.data ?? {}).map((
                [k, v],
              ) => [k, String(v)]),
            ),
          },
          android: {
            priority: 'HIGH',
            notification: { channel_id: 'muqaddim_push' },
          },
          apns: {
            payload: { aps: { sound: 'default', badge: 1 } },
          },
        },
      };

      const res = await fetch(url, {
        method: 'POST',
        headers: {
          'Authorization': `Bearer ${token}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify(message),
      });

      if (res.ok) {
        sent++;
        continue;
      }

      const text = await res.text();
      // ⚠️ 404 UNREGISTERED / 400 INVALID_ARGUMENT ON THE TOKEN MEAN THE
      // DEVICE IS GONE — the app was uninstalled, or the token was reissued.
      // Left in place these accumulate forever and every send to that user
      // gets slower. Anything else (a 5xx, a rate limit) is transient and the
      // token is kept.
      if (res.status === 404 || text.includes('UNREGISTERED')) {
        dead.push(device.fcm_token);
      } else {
        console.error(`fcm ${res.status} for ${device.platform}: ${text}`);
      }
    }

    if (dead.length > 0) {
      await supabase.from('user_devices').delete().in('fcm_token', dead);
    }

    return new Response(
      JSON.stringify({ sent, pruned: dead.length }),
      { headers: { 'Content-Type': 'application/json' } },
    );
  } catch (e) {
    // ⚠️ ALWAYS 200-SHAPED FAILURE INFORMATION, NEVER A THROW THAT VANISHES.
    // The caller is a database trigger that has already swallowed its own
    // errors (127 §4) so a failed push cannot roll back a Rudad submission.
    // That means nothing upstream will ever see this — the log is the only
    // record, so it has to say enough to diagnose from.
    console.error('send-push failed:', e instanceof Error ? e.message : e);
    return new Response(
      JSON.stringify({ error: e instanceof Error ? e.message : String(e) }),
      { status: 500, headers: { 'Content-Type': 'application/json' } },
    );
  }
});
