import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../providers/auth_provider.dart';
import '../../providers/halqa_provider.dart';
import '../../widgets/primary_button.dart';

/// What a Nazim between seats sees.
///
/// ⚠️ THE ONE QUESTION THE APP CANNOT ANSWER FOR HIM. He has handed his halqa
/// over and the app knows only that he now runs nothing. Whether he is still
/// living in the same place — and should join it as a Rufqa under the man he
/// handed it to — or has been shifted and needs a halqa of his own, is a fact
/// about his life, not about the database.
///
/// Both answers are final in the sense that matters: "still here" gives up the
/// rank, and "shifted" founds a halqa that cannot then be removed. So the
/// screen states each consequence next to its own button rather than in a
/// dialog after the tap.
class SeatQuestionScreen extends ConsumerStatefulWidget {
  const SeatQuestionScreen({super.key});

  @override
  ConsumerState<SeatQuestionScreen> createState() => _SeatQuestionScreenState();
}

class _SeatQuestionScreenState extends ConsumerState<SeatQuestionScreen> {
  final _newHalqa = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _newHalqa.dispose();
    super.dispose();
  }

  Future<void> _answer({required bool stillHere}) async {
    if (!stillHere && _newHalqa.text.trim().isEmpty) {
      _error('Your new halqa needs a name.');
      return;
    }

    setState(() => _busy = true);
    try {
      await ref.read(halqaAdminProvider.notifier).settle(
            stillHere: stillHere,
            newHalqaName: stillHere ? null : _newHalqa.text,
          );
      if (!mounted) return;
      AppFeedback.successHaptic();
      context.go(Routes.waiting);
    } catch (e) {
      _error('$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _error(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
          SnackBar(content: Text(message), backgroundColor: colorRed));
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(currentProfileProvider).valueOrNull;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: context.pageSurface,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(spaceScreen),
          children: [
            const SizedBox(height: spaceXL),
            Center(
              child: Image.asset('assets/images/logov3.png',
                  height: 88,
                  cacheWidth: 264,
                  filterQuality: FilterQuality.high),
            ),
            const SizedBox(height: spaceLarge),
            Text(
              profile == null
                  ? 'Where are you now?'
                  : '${profile.fullName}, where are you now?',
              style: text.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: spaceMedium),
            Text(
              'You have handed your halqa over. Tell the app where you are '
              'and it will put you in the right place.',
              style: text.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: spaceXL),

            // ── Still here ──────────────────────────────────────────────
            _choice(
              context,
              icon: Icons.home_outlined,
              title: 'I am still in this halqa',
              body: 'You join it as a Rufqa under its new Nazim. He decides '
                  'what you take on from there. You give up the Nazim rank.',
              child: PrimaryButton(
                label: 'Stay here',
                isLoading: _busy,
                onPressed: () => _answer(stillHere: true),
              ),
            ),
            const SizedBox(height: spaceLarge),

            // ── Shifted ─────────────────────────────────────────────────
            _choice(
              context,
              icon: Icons.moving_outlined,
              title: 'I have been shifted',
              body: 'A new halqa is founded with you at the head of it. It '
                  'starts empty, and it cannot be removed afterwards.',
              child: Column(
                children: [
                  TextField(
                    controller: _newHalqa,
                    textCapitalization: TextCapitalization.words,
                    maxLength: 60,
                    decoration: const InputDecoration(
                      labelText: 'Name your halqa',
                      prefixIcon: Icon(Icons.location_city_outlined),
                    ),
                  ),
                  PrimaryButton(
                    label: 'Found it',
                    isLoading: _busy,
                    onPressed: () => _answer(stillHere: false),
                  ),
                ],
              ),
            ),
            const SizedBox(height: spaceXL),
          ],
        ),
      ),
    );
  }

  Widget _choice(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String body,
    required Widget child,
  }) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(spaceStandard),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(spaceStandard),
        border: Border.all(color: context.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: context.accent),
              const SizedBox(width: spaceMedium),
              Expanded(child: Text(title, style: text.titleMedium)),
            ],
          ),
          const SizedBox(height: spaceSmall),
          Text(body, style: text.bodySmall),
          const SizedBox(height: spaceStandard),
          child,
        ],
      ),
    );
  }
}
