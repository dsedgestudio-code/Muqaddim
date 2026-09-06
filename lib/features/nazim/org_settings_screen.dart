import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/app_feedback.dart';
import '../../core/prayer_location.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/error_state.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/section_header.dart';
import '../../widgets/shimmer_list.dart';

/// The handful of facts about the organisation that only the Nazim can know.
///
/// ── ⚠️ WHY THESE FOUR AND NOT A CONFIGURATION SCREEN ──────────────────────
/// Owner instruction, 2026-09-05: "give them all that they could need and
/// that's all — just the need, not the want." The test applied was whether a
/// value is WRONG until someone can change it, not whether somebody might
/// enjoy tuning it:
///
///   • The name is stamped into every filed PDF and CSV. `settings_provider`
///     has claimed since it was written that "the Nazim can change it from a
///     settings screen without involving a developer". There was no such
///     screen and no write path — the whole table appeared in `lib/` exactly
///     once, in a SELECT.
///   • The location drives prayer times, the qibla compass and the adhan.
///     It was `const` at Karachi's coordinates, so for a unit anywhere else
///     every prayer time in the app was wrong and no amount of using the app
///     could fix it.
///
/// Streak thresholds, badge criteria, loan lengths and attendance grace
/// periods are all deliberately absent. The app is correct without touching
/// any of them; they are preferences, and a settings screen that mixes the two
/// teaches the reader that nothing on it matters much.
///
/// ⚠️ AND NOT THE LEADERBOARD SEASON, WHICH WOULD LOOK LIKE IT BELONGS HERE.
/// `period_index()` derives its 10-day block from day-of-year, and every
/// sealed snapshot on record was keyed by it. An editable season would not
/// reconfigure history, it would silently reinterpret it.
class OrgSettingsScreen extends ConsumerStatefulWidget {
  const OrgSettingsScreen({super.key});

  @override
  ConsumerState<OrgSettingsScreen> createState() => _OrgSettingsScreenState();
}

class _OrgSettingsScreenState extends ConsumerState<OrgSettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _lat = TextEditingController();
  final _lng = TextEditingController();
  final _tz = TextEditingController();

  /// Filled from the loaded settings exactly once. Rebinding on every build
  /// would overwrite what the Nazim is halfway through typing each time any
  /// watched provider ticks.
  bool _loaded = false;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _lat.dispose();
    _lng.dispose();
    _tz.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(orgSettingsProvider);

    return Scaffold(
      backgroundColor: context.pageSurface,
      appBar: const AppHeader(
        title: 'Organisation',
        subtitle: 'Name and location',
      ),
      body: async.when(
        loading: () => const ShimmerList(),
        error: (e, _) => ErrorState(
          message: 'Could not load the settings.',
          onRetry: () => ref.invalidate(orgSettingsProvider),
        ),
        data: (settings) {
          if (!_loaded) {
            _loaded = true;
            _name.text = settings['area_name'] ?? '';
            _lat.text = settings['latitude'] ?? '$fallbackLatitude';
            _lng.text = settings['longitude'] ?? '$fallbackLongitude';
            _tz.text = settings['timezone'] ?? fallbackTimeZone;
          }

          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.only(bottom: spaceXL),
              children: [
                const SectionHeader(title: 'Name'),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: spaceScreen),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextFormField(
                        controller: _name,
                        maxLength: 80,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Organisation name',
                        ),
                        validator: (v) => (v ?? '').trim().isEmpty
                            ? 'A name is required'
                            : null,
                      ),
                      Text(
                        'Appears on every report, PDF and spreadsheet the app '
                        'files.',
                        style: AppTextStyles.labelSmall
                            .copyWith(color: context.textSecondary),
                      ),
                    ],
                  ),
                ),

                const SectionHeader(title: 'Location'),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: spaceScreen),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Prayer times, the qibla compass and the adhan alarm '
                        'are all calculated from this. Change it only if the '
                        'organisation is not in Karachi.',
                        style: AppTextStyles.bodyMedium
                            .copyWith(color: context.textSecondary),
                      ),
                      const SizedBox(height: spaceMedium),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _lat,
                              keyboardType: const TextInputType
                                  .numberWithOptions(decimal: true, signed: true),
                              decoration: const InputDecoration(
                                  labelText: 'Latitude'),
                              validator: (v) => _degrees(v, 90),
                            ),
                          ),
                          const SizedBox(width: spaceMedium),
                          Expanded(
                            child: TextFormField(
                              controller: _lng,
                              keyboardType: const TextInputType
                                  .numberWithOptions(decimal: true, signed: true),
                              decoration: const InputDecoration(
                                  labelText: 'Longitude'),
                              validator: (v) => _degrees(v, 180),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: spaceMedium),
                      TextFormField(
                        controller: _tz,
                        decoration: const InputDecoration(
                          labelText: 'Time zone',
                          // A tz database name, not a UTC offset: the alarm
                          // schedules through `package:timezone`, which knows
                          // nothing about "+5".
                          hintText: 'e.g. Asia/Karachi',
                        ),
                        validator: (v) => (v ?? '').trim().isEmpty
                            ? 'A time zone is required'
                            : null,
                      ),
                      const SizedBox(height: spaceSmall),
                      Text(
                        'A time zone name from the standard list, like '
                        '"Asia/Karachi" or "Europe/London" — not an offset.',
                        style: AppTextStyles.labelSmall
                            .copyWith(color: context.textMuted),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: spaceLarge),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: spaceScreen),
                  child: PrimaryButton(
                    label: 'Save',
                    isLoading: _busy,
                    onPressed: _busy ? null : _save,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// A coordinate, or the reason it is not one.
  ///
  /// ⚠️ RANGE-CHECKED, NOT JUST PARSED. `double.tryParse` accepts '900'
  /// happily, and a latitude of 900 makes the prayer library return times for
  /// nowhere — with no error, just wrong numbers on every screen.
  String? _degrees(String? v, num limit) {
    final d = double.tryParse((v ?? '').trim());
    if (d == null) return 'Enter a number';
    if (d.abs() > limit) return 'Must be between -$limit and $limit';
    return null;
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _busy = true);
    try {
      await ref.read(orgSettingsActionsProvider.notifier).save({
        'area_name': _name.text.trim(),
        'latitude': _lat.text.trim(),
        'longitude': _lng.text.trim(),
        'timezone': _tz.text.trim(),
      });
      if (!mounted) return;
      AppFeedback.showSuccess(
        context,
        // ⚠️ SAYS WHAT DOES NOT HAPPEN YET. Prayer times recompute from the
        // new coordinates immediately, but alarms already armed were scheduled
        // against the old zone and are only re-armed when the adhan settings
        // are next touched or the app is next launched.
        message: 'Saved. Restart the app for alarms to use the new location.',
      );
    } catch (e) {
      if (!mounted) return;
      AppFeedback.showError(context, message: 'Could not save that.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
