#!/usr/bin/env node
/**
 * MUQADDIM — empty the four storage buckets.
 *
 * A TOOL, NOT A MIGRATION. The companion to `116_wipe_the_dummy_data.sql`,
 * which deliberately does NOT delete files.
 *
 * ── WHY THIS IS NOT SQL ───────────────────────────────────────────────────
 *
 * Supabase refuses `DELETE FROM storage.objects`:
 *
 *     42501: Direct deletion from storage tables is not allowed.
 *     Use the Storage API instead.
 *
 * The trigger is correct. A row in `storage.objects` is only the INDEX of a
 * file; the bytes live in object storage, which no SQL statement can reach.
 * Deleting the row would strand them — billed forever, referenced by nothing,
 * invisible to every dashboard, and with nothing left in the database that
 * knows they exist. The Storage API removes both halves together.
 *
 * ── RUNNING IT ────────────────────────────────────────────────────────────
 *
 *     export SUPABASE_URL="https://<ref>.supabase.co"
 *     export SUPABASE_SERVICE_ROLE_KEY="<the service_role key>"
 *     node supabase/empty_storage_buckets.mjs --dry-run
 *     node supabase/empty_storage_buckets.mjs --yes
 *
 * ⚠️ THE SERVICE_ROLE KEY BYPASSES EVERY ROW-LEVEL SECURITY POLICY IN THE
 * PROJECT. It is read from the environment and never from a file, never from
 * an argument, and is never printed. Do not put it in `.env.local`, do not
 * paste it into the app, and close the terminal afterwards — shell history
 * keeps `export` lines.
 *
 * Defaults to a DRY RUN. It will not delete anything until you pass `--yes`.
 */

const URL_BASE = process.env.SUPABASE_URL?.replace(/\/+$/, '');
const KEY = process.env.SUPABASE_SERVICE_ROLE_KEY;
const APPLY = process.argv.includes('--yes');

// The four `99i` writes policies against. Never the bucket itself — deleting a
// bucket drops its policies and means replaying 99i.
const BUCKETS = ['avatars', 'library-books', 'rudad-reports', 'wall-images'];

if (!URL_BASE || !KEY) {
  console.error(
    'Missing environment.\n' +
    '  export SUPABASE_URL="https://<ref>.supabase.co"\n' +
    '  export SUPABASE_SERVICE_ROLE_KEY="<service_role key>"\n\n' +
    'The key is read from the environment on purpose and is never logged.');
  process.exit(1);
}

const headers = {
  apikey: KEY,
  Authorization: `Bearer ${KEY}`,
  'Content-Type': 'application/json',
};

/**
 * List one folder of a bucket.
 *
 * The API returns at most `limit` entries per call and does not recurse, so
 * this pages until short and the caller walks the tree. An entry with no `id`
 * is a folder, not an object — that is the only way the response distinguishes
 * them, and treating a folder as a file is how these scripts usually miss
 * things.
 */
async function listFolder(bucket, prefix) {
  const out = [];
  const limit = 100;
  for (let offset = 0; ; offset += limit) {
    const res = await fetch(`${URL_BASE}/storage/v1/object/list/${bucket}`, {
      method: 'POST',
      headers,
      body: JSON.stringify({ prefix, limit, offset, sortBy: { column: 'name', order: 'asc' } }),
    });
    if (!res.ok) {
      throw new Error(`list ${bucket}/${prefix} → ${res.status} ${await res.text()}`);
    }
    const page = await res.json();
    out.push(...page);
    if (page.length < limit) return out;
  }
}

/** Every object path in a bucket, walking folders depth-first. */
async function walk(bucket, prefix = '') {
  const paths = [];
  for (const entry of await listFolder(bucket, prefix)) {
    const full = prefix ? `${prefix}/${entry.name}` : entry.name;
    if (entry.id === null || entry.id === undefined) {
      paths.push(...await walk(bucket, full));   // a folder
    } else {
      paths.push(full);                          // a real object
    }
  }
  return paths;
}

/** Delete in batches — the endpoint takes a list, and one call per file is rude. */
async function remove(bucket, paths) {
  const BATCH = 100;
  for (let i = 0; i < paths.length; i += BATCH) {
    const slice = paths.slice(i, i + BATCH);
    const res = await fetch(`${URL_BASE}/storage/v1/object/${bucket}`, {
      method: 'DELETE',
      headers,
      body: JSON.stringify({ prefixes: slice }),
    });
    if (!res.ok) {
      throw new Error(`delete ${bucket} → ${res.status} ${await res.text()}`);
    }
    process.stdout.write(`    removed ${Math.min(i + BATCH, paths.length)}/${paths.length}\n`);
  }
}

const host = new URL(URL_BASE).host;
console.log(`\nProject: ${host}`);
console.log(APPLY ? 'Mode:    DELETING\n' : 'Mode:    dry run — nothing will be deleted (pass --yes)\n');

let total = 0;
for (const bucket of BUCKETS) {
  let paths;
  try {
    paths = await walk(bucket);
  } catch (e) {
    // A missing bucket is worth saying out loud rather than skipping quietly:
    // it usually means 99i was never applied, or somebody deleted the bucket
    // instead of its contents.
    console.log(`  ${bucket.padEnd(14)} ERROR — ${e.message}`);
    continue;
  }
  total += paths.length;
  console.log(`  ${bucket.padEnd(14)} ${paths.length} file(s)`);
  if (APPLY && paths.length) await remove(bucket, paths);
}

console.log(
  APPLY
    ? `\nDone. ${total} file(s) removed. Now run 116_wipe_the_dummy_data.sql.\n`
    : `\n${total} file(s) would be removed. Re-run with --yes to do it.\n`);
