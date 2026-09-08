// A standalone entry point for LOOKING AT the leaderboard reveal.
//
// ── WHY THIS EXISTS ───────────────────────────────────────────────────────
// The ceremony is the hardest thing in this app to lay eyes on. Reaching it
// the honest way means a real account, a real board with a ranked circle, and
// a period boundary — and `LeaderboardRevealGate` then fires it exactly once
// and never again on that install. Goldens cover the composition, but they
// cannot show MOTION, and motion is most of what the crowning is: the rise,
// the laurel, the ground falling away, the tug.
//
// So this is a second `main()` that pushes the overlay directly. No Supabase,
// no auth, no Firebase, no gate. It is not part of the app — nothing in
// `lib/` imports it, and an entry point that is not `lib/main.dart` is not
// compiled into the shipped bundle.
//
//   flutter run -t lib/dev/reveal_preview.dart -d chrome     (no phone needed)
//   flutter run -t lib/dev/reveal_preview.dart               (a plugged-in phone)
//
// ⚠️ THE FIXTURE HERE AND THE ONE IN THE GOLDEN TEST ARE DELIBERATELY THE
// SAME SHAPE. If they drift, the thing you watch stops being the thing the
// goldens check, and the preview quietly becomes a different screen.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/theme.dart';
import '../features/shared/leaderboard_reveal.dart';
import '../models/leaderboard_detail.dart';
import '../models/leaderboard_standing.dart';
import '../providers/leaderboard_provider.dart';

const _podium = [
  LeaderboardStanding(
    rankPosition: 1,
    prevRankPosition: 2,
    entityId: 'circle-jama',
    displayName: 'CIRCLE JAMA',
    avatarUrl: null,
    streak: 0,
    consistency: 1.0,
    isRanked: true,
    isMine: false,
  ),
  LeaderboardStanding(
    rankPosition: 2,
    prevRankPosition: 1,
    entityId: 'circle-noor',
    displayName: 'CIRCLE NOOR',
    avatarUrl: null,
    streak: 0,
    consistency: 0.8,
    isRanked: true,
    isMine: false,
  ),
  LeaderboardStanding(
    rankPosition: 3,
    prevRankPosition: 4,
    entityId: 'circle-hira',
    displayName: 'CIRCLE HIRA',
    avatarUrl: null,
    streak: 0,
    consistency: 0.6,
    isRanked: true,
    isMine: false,
  ),
];

const _detail = LeaderboardDetail(
  rankPosition: 1,
  programsHeld: 35,
  attendances: 146,
  activeMembers: 5,
  consistency: 1.0,
  isRanked: true,
  seasonYear: 2026,
  periodIndex: 24,
);

void main() {
  runApp(ProviderScope(
    // The summary card reads its figures from the network. Overridden so the
    // preview needs no session — the last phase is part of the ceremony and
    // dropping it would hide the handoff into it.
    overrides: [
      standingDetailProvider(board: 'circle', entityId: 'circle-jama')
          .overrideWith((ref) async => _detail),
    ],
    child: MaterialApp(
      title: 'Reveal preview',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: const _Stage(),
    ),
  ));
}

class _Stage extends StatelessWidget {
  const _Stage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorDarkBg,
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'REVEAL PREVIEW',
                style: AppTextStyles.labelSmall.copyWith(
                  color: colorDarkTextMuted,
                  letterSpacing: 6,
                ),
              ),
              const SizedBox(height: spaceSection),

              // The whole ceremony, as a member actually meets it.
              _Button(
                label: 'Play from the countdown',
                onTap: () => showLeaderboardReveal(
                  context,
                  podium: _podium,
                  board: 'circle',
                ),
              ),
              const SizedBox(height: spaceMedium),

              // Straight to a phase. The countdown is ten ticks and watching
              // the crowning twenty times means skipping them twenty times.
              for (final phase in RevealPhase.values)
                Padding(
                  padding: const EdgeInsets.only(bottom: spaceSmall),
                  child: _Button(
                    label: 'Start at ${phase.name}',
                    quiet: true,
                    onTap: () => Navigator.of(context).push(
                      PageRouteBuilder<void>(
                        opaque: false,
                        barrierColor: colorDarkBg,
                        pageBuilder: (_, __, ___) => LeaderboardRevealOverlay(
                          podium: _podium,
                          board: 'circle',
                          initialPhase: phase,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Button extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool quiet;

  const _Button({
    required this.label,
    required this.onTap,
    this.quiet = false,
  });

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: quiet ? colorDarkTextMuted : colorDarkAccent,
        padding: const EdgeInsets.symmetric(
          horizontal: spaceSection,
          vertical: spaceMedium,
        ),
        side: BorderSide(
          color: (quiet ? colorDarkTextMuted : colorDarkAccent)
              .withValues(alpha: 0.35),
        ),
      ),
      child: Text(label),
    );
  }
}
