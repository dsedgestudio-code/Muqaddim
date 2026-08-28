import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../app/theme.dart';
import '../core/app_feedback.dart';

/// The day's Hadith card.
///
/// Features authentic typography, arch-inspired card container,
/// one-tap copy with haptic confirmation, and social share.
class DailyHadithCard extends StatefulWidget {
  const DailyHadithCard({super.key});

  @override
  State<DailyHadithCard> createState() => _DailyHadithCardState();
}

class _DailyHadithCardState extends State<DailyHadithCard> {
  Map<String, dynamic>? _hadith;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _loadHadith();
  }

  Future<void> _loadHadith() async {
    try {
      final raw = await rootBundle.loadString('assets/content/hadiths.json');
      final decoded = json.decode(raw) as Map<String, dynamic>;
      final list = (decoded['hadiths'] as List?) ?? const [];
      if (list.isEmpty) {
        if (mounted) setState(() => _failed = true);
        return;
      }

      final now = DateTime.now();
      final dayOfYear = now.difference(DateTime(now.year, 1, 1)).inDays;

      if (mounted) {
        setState(() =>
            _hadith = list[dayOfYear % list.length] as Map<String, dynamic>);
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_failed || _hadith == null) return const SizedBox.shrink();

    final h = _hadith!;
    final arabic = h['arabic'] as String?;
    final english = h['english_meaning'] as String? ?? '';
    final urdu = h['urdu_meaning'] as String?;
    final narrator = h['narrator'] as String?;
    final collection = h['collection'] as String? ?? '';
    final reference = h['reference'] as String? ?? '';

    final attribution = [
      if (narrator != null && narrator.isNotEmpty) narrator,
      if (collection.isNotEmpty) collection,
      if (reference.isNotEmpty) reference,
    ].join(' · ');

    final fullText = [
      if (arabic != null) arabic,
      english,
      if (urdu != null) urdu,
      if (attribution.isNotEmpty) '— $attribution',
    ].join('\n\n');

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: spaceScreen),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [colorNavy, colorNavyMid, colorPrimary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: colorNavy.withValues(alpha: 0.18),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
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
                      color: colorSkyLight.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.menu_book_rounded, color: colorAccent, size: 16),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    "Today's Hadith",
                    style: AppTextStyles.labelLarge.copyWith(color: colorWhite, fontSize: 13.5),
                  ),
                ],
              ),
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.copy_rounded, color: colorSkyLight, size: 18),
                    tooltip: 'Copy Hadith',
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: fullText));
                      AppFeedback.showSuccess(context, message: 'Hadith copied to clipboard');
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.share_rounded, color: colorSkyLight, size: 18),
                    tooltip: 'Share Hadith',
                    onPressed: () {
                      AppFeedback.tap();
                      Share.share(fullText, subject: "Today's Hadith");
                    },
                  ),
                ],
              ),
            ],
          ),

          Divider(color: colorWhite.withValues(alpha: 0.15), height: 16),

          if (arabic != null && arabic.isNotEmpty) ...[
            Text(
              arabic,
              style: const TextStyle(
                fontFamily: 'NotoNaskhArabic',
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: colorWhite,
                height: 1.8,
              ),
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
            ),
            const SizedBox(height: spaceMedium),
          ],

          Text(
            english,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 14.5,
              fontWeight: FontWeight.w400,
              color: colorWhite,
              height: 1.45,
            ),
            textAlign: TextAlign.center,
          ),

          if (urdu != null && urdu.isNotEmpty) ...[
            const SizedBox(height: spaceMedium),
            Text(
              urdu,
              style: TextStyle(
                fontFamily: 'NotoNaskhArabic',
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: colorWhite.withValues(alpha: 0.9),
                height: 1.85,
              ),
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
            ),
          ],

          if (attribution.isNotEmpty) ...[
            const SizedBox(height: spaceMedium),
            Text(
              '— $attribution',
              style: AppTextStyles.labelSmall.copyWith(color: colorSkyLight),
              textAlign: TextAlign.right,
            ),
          ],
        ],
      ),
    );
  }
}
