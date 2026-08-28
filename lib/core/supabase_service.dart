import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

part 'supabase_service.g.dart';

/// The single Supabase client for the whole app.
///
/// BUILD_03 shows providers importing this from `main.dart`. That works, but it
/// makes every provider depend on the app entrypoint and closes a cycle
/// (main → app → router → providers → main). BUILD_00's folder plan already
/// allocates `core/supabase_service.dart` for the client singleton, so it lives
/// here instead and `main.dart` no longer redeclares it.
///
/// Valid only after `Supabase.initialize()` has run in `main()`.
///
/// ⚠️ REFACTORED — the global getter is kept for backward compatibility during
/// the incremental migration to repositories. New code should inject the client
/// via [supabaseProvider] or through a repository instead of reaching for the
/// global.
SupabaseClient get supabase => Supabase.instance.client;

/// Injectable Supabase client. Repositories take this as a dependency, which
/// makes them unit-testable with a mocked client.
///
/// `keepAlive: true` because the client outlives any single screen and is
/// created once per app session.
@Riverpod(keepAlive: true)
SupabaseClient supabaseClient(Ref ref) => Supabase.instance.client;

/// The signed-in user's id, or null. This is what RLS reads as `auth.uid()`.
///
/// Never treat this as authorization on its own — it identifies the caller, it
/// does not grant anything. Every permission decision is made by RLS in
/// PostgreSQL; the client only decides what to show.
String? get currentUserId => supabase.auth.currentUser?.id;
