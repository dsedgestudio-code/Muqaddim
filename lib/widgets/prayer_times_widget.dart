import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../app/theme.dart';
import '../core/prayer_schedule.dart';
import 'geometric_pattern_overlay.dart';

/// Today's prayer times, computed on-device via `adhan`.
///
/// Features a highlighted active/next prayer card, countdown pill,
/// and Islamic geometric backdrop.
class PrayerTimesWidget extends StatelessWidget {
  final double latitude;
  final double longitude;
  final CalculationMethod method;
  final Madhab madhab;

  const PrayerTimesWidget({
    required this.latitude,
    required this.longitude,
    this.method = CalculationMethod.karachi,
    this.madhab = Madhab.hanafi,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final params = method.getParameters()..madhab = madhab;
    final times = PrayerTimes.today(
      Coordinates(latitude, longitude),
      params,
    );

    final next = times.nextPrayer();
    final fmt = DateFormat.jm();

    final rows = <(String, DateTime?, IconData)>[
      ('Fajr', times.fajr, Icons.wb_twilight_rounded),
      ('Dhuhr', times.dhuhr, Icons.wb_sunny_rounded),
      ('Asr', times.asr, Icons.wb_cloudy_rounded),
      ('Maghrib', times.maghrib, Icons.nights_stay_rounded),
      ('Isha', times.isha, Icons.bedtime_rounded),
    ];

    return Container(
      decoration: BoxDecoration(
        color: context.deep,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: context.deep.withValues(alpha: 0.18),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: const GeometricPatternOverlay(
                opacity: 0.14,
                variant: PatternVariant.geo,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: context.onHeaderSoft.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(Icons.access_time_filled_rounded, color: context.highlight, size: 16),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Daily Prayer Times',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: context.onHeader,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                      decoration: BoxDecoration(
                        color: context.highlight.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(radiusPill),
                        border: Border.all(color: context.highlight.withValues(alpha: 0.4), width: 1),
                      ),
                      child: Text(
                        'Next: ${_prayerName(next)}',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: context.highlight,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: spaceMedium),
                for (final (name, time, icon) in rows) ...[
                  _PrayerRow(
                    name: name,
                    timeStr: time == null ? '—' : fmt.format(atPrayerZone(time)),
                    icon: icon,
                    isNext: _isNext(name, next),
                  ),
                  if (name != 'Isha') const SizedBox(height: 6),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _prayerName(Prayer p) => switch (p) {
        Prayer.fajr => 'Fajr',
        Prayer.dhuhr => 'Dhuhr',
        Prayer.asr => 'Asr',
        Prayer.maghrib => 'Maghrib',
        Prayer.isha => 'Isha',
        _ => 'Fajr tomorrow',
      };

  bool _isNext(String name, Prayer next) => switch (next) {
        Prayer.fajr => name == 'Fajr',
        Prayer.dhuhr => name == 'Dhuhr',
        Prayer.asr => name == 'Asr',
        Prayer.maghrib => name == 'Maghrib',
        Prayer.isha => name == 'Isha',
        _ => false,
      };
}

class _PrayerRow extends StatelessWidget {
  final String name;
  final String timeStr;
  final IconData icon;
  final bool isNext;

  const _PrayerRow({
    required this.name,
    required this.timeStr,
    required this.icon,
    required this.isNext,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: isNext ? context.highlight.withValues(alpha: 0.18) : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        border: isNext ? Border.all(color: context.highlight.withValues(alpha: 0.5), width: 1) : null,
      ),
      child: Row(
        children: [
          Icon(
            icon,
            size: 16,
            color: isNext ? context.highlight : context.onHeaderSoft.withValues(alpha: 0.6),
          ),
          const SizedBox(width: spaceMedium),
          Expanded(
            child: Text(
              name,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                fontWeight: isNext ? FontWeight.w700 : FontWeight.w500,
                color: isNext ? context.highlight : context.onHeader,
              ),
            ),
          ),
          Text(
            timeStr,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 13,
              fontWeight: isNext ? FontWeight.w700 : FontWeight.w500,
              color: isNext ? context.highlight : context.onHeader.withValues(alpha: 0.9),
            ),
          ),
        ],
      ),
    );
  }
}
