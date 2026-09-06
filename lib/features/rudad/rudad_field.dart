/// Where every Rudad field sits on its form scan, and what kind of value it
/// holds.
///
/// ── WHY COORDINATES AND NOT HTML ──────────────────────────────────────────
/// The form image IS the template. Nothing here re-types an Urdu label, so a
/// mistranscription cannot happen, and the rendering is a pixel-exact replica
/// of the paper form on every device (CLAUDE.md rule 24) without needing a
/// Nastaliq font that most Android devices do not ship.
///
/// ── COORDINATES ARE FRACTIONAL ────────────────────────────────────────────
/// [x], [y], [w] and [h] are 0.0–1.0 of the image's own width and height, never
/// pixels. One set of numbers therefore works at every screen size and every
/// zoom level, and survives the scans being re-exported at a different
/// resolution — including a swap from JPEG to SVG, which changes nothing here.
///
/// ── THESE POSITIONS ARE SURVEYED ──────────────────────────────────────────
/// Measured against the real scans, not estimated. Rows are written out one by
/// one rather than generated from a row-step, because they are measurements —
/// a loop would imply the spacing is exact when the survey says otherwise (both
/// forms' printed rows drift by up to a percent).
///
/// CIRCLE: re-surveyed 2026-08-27. POCKET: 2026-08-26, checked in the same
/// pass and unchanged.
///
/// ── HOW TO RE-SURVEY ──────────────────────────────────────────────────────
/// The tool itself was never deleted — `lib/features/rudad/
/// rudad_calibration_screen.dart` still exists, pinch-to-zoom, nudge pad and
/// "Copy Dart" intact — but its route and its Nazim → More tile were removed
/// 2026-09-04 on owner instruction: the forms are calibrated and a one-time
/// tool has no reason to keep occupying the nav. To re-survey, re-add its
/// `GoRoute` under `Routes.nazim` in `router.dart` (see git history for the
/// exact entry, or `nazim_more_screen.dart`'s history for the tile), run the
/// survey, then remove both again.
///
/// ⚠️ PREVIOUSLY this note said the SAME THING about an even earlier version
/// of the tool, before this project had a git repository to find it in. Do
/// not let that happen twice — the entry above is the recovery path, kept
/// deliberately concrete.
///
/// ⚠️ A FIELD'S `id` IS ITS IDENTITY. Answers are stored against it in
/// `rudad_reports.data`, so renaming one silently orphans every report already
/// filed. Diff the id list before pasting a new survey; the calibration
/// screen's export cannot change an id, which is why it only writes geometry.
library;

enum RudadFieldType {
  /// Whole number. The overwhelming majority of the form.
  number,

  /// Free text — تفصیلات, تبصرہ, کوئی اور بات.
  text,

  /// Longer free text, opens a multi-line sheet.
  multiline,

  /// Filled by the app and not editable — circle name, session, date.
  readonly,

  /// Computed from other fields. Never typed.
  computed,

  /// One of a fixed set — رجسٹر (منتظم / غیر منتظم).
  choice,
}

class RudadField {
  final String id;

  /// English description of the box, for the entry sheet. The FORM says it in
  /// Urdu; this is so the app can name the field without re-typing the Urdu.
  final String label;

  final double x;
  final double y;
  final double w;
  final double h;

  final RudadFieldType type;

  /// Options for [RudadFieldType.choice].
  final List<String> options;

  /// Which page of the scan this box is on, zero-based.
  ///
  /// ⚠️ DEFAULTS TO 0 SO EVERY EXISTING FIELD IS UNCHANGED. The circle and
  /// pocket forms are a single sheet and always were; only the Nazim report
  /// runs to two. A field whose page does not exist on its template is not
  /// drawn, which is a silent way to lose a box — `RudadTemplate.pages`
  /// asserts the two agree.
  final int page;

  const RudadField({
    required this.id,
    required this.label,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    this.type = RudadFieldType.number,
    this.options = const [],
    this.page = 0,
  });

  /// A copy with new geometry, for the calibration screen.
  ///
  /// Only the four coordinates can change. Id, label, type and options are the
  /// field's IDENTITY — a survey moves a box, it never turns one field into
  /// another, and leaving them out of the signature makes that unarguable.
  RudadField copyWith({double? x, double? y, double? w, double? h}) =>
      RudadField(
        id: id,
        label: label,
        x: x ?? this.x,
        y: y ?? this.y,
        w: w ?? this.w,
        h: h ?? this.h,
        type: type,
        options: options,
        page: page,
      );

  bool get isEditable =>
      type != RudadFieldType.readonly && type != RudadFieldType.computed;

  /// Counts towards the completeness percentage. Readonly and computed fields
  /// are excluded — the app fills those, so including them would inflate the
  /// figure with work nobody did.
  bool get countsForProgress => type == RudadFieldType.number;
}

/// A form scan and the fields laid over it.
/// One sheet of a form.
///
/// ⚠️ EVERY PAGE CARRIES ITS OWN ASPECT RATIO, AND THAT IS NOT PEDANTRY.
/// The two Nazim scans are 986x1595 and 970x1600 — 0.618 against 0.606. They
/// are separate photographs of separate sheets, so a template-wide ratio
/// would stretch one of them and every fractional coordinate on it would
/// land slightly wrong, in a way that looks like sloppy calibration rather
/// than a bug.
class RudadPage {
  final String asset;

  /// Width / height of the scan. Fixes the canvas aspect so fractional
  /// coordinates land in the right place regardless of the widget's box.
  final double aspectRatio;

  const RudadPage({required this.asset, required this.aspectRatio});
}

class RudadTemplate {
  final String key; // 'circle' | 'pocket' | 'bazm_summary' | 'nazim'

  /// One entry per sheet. Single-page forms have exactly one.
  final List<RudadPage> pages;

  final List<RudadField> fields;

  const RudadTemplate({
    required this.key,
    required this.pages,
    required this.fields,
  });

  /// The first page, for the many call sites that predate multi-page forms
  /// and only ever deal with single-sheet templates.
  String get asset => pages.first.asset;
  double get aspectRatio => pages.first.aspectRatio;

  /// The fields on one sheet, in declaration order.
  List<RudadField> fieldsOn(int page) =>
      [for (final f in fields) if (f.page == page) f];

  RudadField? byId(String id) {
    for (final f in fields) {
      if (f.id == id) return f;
    }
    return null;
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// سرکل کا خاکہ — Circle report
//
// Portrait. 82 fields.
// ═══════════════════════════════════════════════════════════════════════════

const circleTemplate = RudadTemplate(
  key: 'circle',
  pages: [
    RudadPage(asset: 'assets/rudad/circle_rudad.jpeg', aspectRatio: 1050 / 1500),
  ],
  // ── SURVEYED 2026-08-27, exported from the in-app calibration screen ──────
  //
  // Every coordinate below was measured against the real scan by the Nazim in
  // `/nazim/rudad-calibration`, not estimated. Rows are written out one by one
  // rather than generated from a row-step because they ARE measurements: the
  // survey shows the printed rows drift by up to a percent, and a loop would
  // assert a regularity the paper does not have.
  //
  // Only the four geometry values changed. The id, label, type and options of
  // all 82 fields are identical to the previous set — verified by diffing the
  // id lists before the paste, because a renamed id silently orphans every
  // answer already saved against it in `rudad_reports.data`.
  //
  // The POCKET template was checked in the same pass and needed no change.
  //
  // To re-survey: the calibration screen's route was removed from the nav
  // 2026-09-04 (see this file's top doc comment) — re-add its `GoRoute`
  // temporarily, then Copy Dart and paste over this list.
  fields: [
    RudadField(
      id: 'circle_name', label: 'Circle / Usra',
      x: 0.7264, y: 0.1723, w: 0.2200, h: 0.0160,
      type: RudadFieldType.readonly,
    ),
    RudadField(
      id: 'halqa', label: 'Halqa',
      x: 0.5397, y: 0.1755, w: 0.1600, h: 0.0160,
      type: RudadFieldType.readonly,
    ),
    RudadField(
      id: 'area', label: 'Area',
      x: 0.2874, y: 0.1755, w: 0.1600, h: 0.0160,
      type: RudadFieldType.readonly,
    ),
    RudadField(
      id: 'report_session', label: 'Report session',
      x: 0.0619, y: 0.1730, w: 0.1400, h: 0.0160,
      type: RudadFieldType.readonly,
    ),
    RudadField(
      id: 'rufaqa_count', label: 'Rufaqa — count',
      x: 0.4800, y: 0.2560, w: 0.1150, h: 0.0230,
    ),
    RudadField(
      id: 'rufaqa_izafa', label: 'Rufaqa — added',
      x: 0.3750, y: 0.2560, w: 0.1050, h: 0.0230,
    ),
    RudadField(
      id: 'rufaqa_kami', label: 'Rufaqa — left',
      x: 0.2700, y: 0.2560, w: 0.1100, h: 0.0230,
    ),
    RudadField(
      id: 'rufaqa_details', label: 'Rufaqa — details',
      x: 0.0700, y: 0.2560, w: 0.2000, h: 0.0230,
      type: RudadFieldType.text,
    ),
    RudadField(
      id: 'karkunan_count', label: 'Karkunan — count',
      x: 0.4800, y: 0.2775, w: 0.1150, h: 0.0230,
    ),
    RudadField(
      id: 'karkunan_izafa', label: 'Karkunan — added',
      x: 0.3740, y: 0.2775, w: 0.1100, h: 0.0230,
    ),
    RudadField(
      id: 'karkunan_kami', label: 'Karkunan — left',
      x: 0.2700, y: 0.2775, w: 0.1100, h: 0.0230,
    ),
    RudadField(
      id: 'karkunan_details', label: 'Karkunan — details',
      x: 0.0700, y: 0.2775, w: 0.2000, h: 0.0230,
      type: RudadFieldType.text,
    ),
    RudadField(
      id: 'karkunan_circle_count', label: 'Karkunan (circle) — count',
      x: 0.4800, y: 0.2990, w: 0.1150, h: 0.0230,
    ),
    RudadField(
      id: 'karkunan_circle_izafa', label: 'Karkunan (circle) — added',
      x: 0.3750, y: 0.2990, w: 0.1100, h: 0.0230,
    ),
    RudadField(
      id: 'karkunan_circle_kami', label: 'Karkunan (circle) — left',
      x: 0.2700, y: 0.2990, w: 0.1100, h: 0.0230,
    ),
    RudadField(
      id: 'total_afraadi', label: 'Total strength',
      x: 0.4750, y: 0.3205, w: 0.1200, h: 0.0230,
      type: RudadFieldType.computed,
    ),
    RudadField(
      id: 'circle_meeting_tay_shuda', label: 'Circle meeting — planned',
      x: 0.5900, y: 0.3820, w: 0.1200, h: 0.0230,
    ),
    RudadField(
      id: 'circle_meeting_ho_yein', label: 'Circle meeting — held',
      x: 0.4800, y: 0.3820, w: 0.1100, h: 0.0230,
    ),
    RudadField(
      id: 'circle_meeting_haazri_halqa',
      label: 'Circle meeting — attendance (Halqa)',
      x: 0.3800, y: 0.3820, w: 0.1000, h: 0.0230,
    ),
    RudadField(
      id: 'circle_meeting_haazri_circle',
      label: 'Circle meeting — attendance (Circle)',
      x: 0.2750, y: 0.3820, w: 0.1050, h: 0.0180,
    ),
    RudadField(
      id: 'circle_meeting_haazri_total',
      label: 'Circle meeting — attendance (Total)',
      x: 0.1700, y: 0.3820, w: 0.1050, h: 0.0180,
    ),
    RudadField(
      id: 'circle_meeting_notes', label: 'Circle meeting — note',
      x: 0.0700, y: 0.3820, w: 0.1000, h: 0.0180,
      type: RudadFieldType.text,
    ),
    RudadField(
      id: 'dars_quran_tay_shuda', label: 'Dars-e-Quran — planned',
      x: 0.5900, y: 0.4035, w: 0.1200, h: 0.0180,
    ),
    RudadField(
      id: 'dars_quran_ho_yein', label: 'Dars-e-Quran — held',
      x: 0.4800, y: 0.4035, w: 0.1100, h: 0.0230,
    ),
    RudadField(
      id: 'dars_quran_haazri_halqa',
      label: 'Dars-e-Quran — attendance (Halqa)',
      x: 0.3800, y: 0.4035, w: 0.1000, h: 0.0180,
    ),
    RudadField(
      id: 'dars_quran_haazri_circle',
      label: 'Dars-e-Quran — attendance (Circle)',
      x: 0.2700, y: 0.3985, w: 0.1100, h: 0.0230,
    ),
    RudadField(
      id: 'dars_quran_haazri_total',
      label: 'Dars-e-Quran — attendance (Total)',
      x: 0.1700, y: 0.3985, w: 0.1000, h: 0.0230,
    ),
    RudadField(
      id: 'dars_quran_notes', label: 'Dars-e-Quran — note',
      x: 0.0650, y: 0.3985, w: 0.1050, h: 0.0230,
      type: RudadFieldType.text,
    ),
    RudadField(
      id: 'rawabit_party_tay_shuda', label: 'Rawabit party — planned',
      x: 0.5900, y: 0.4200, w: 0.1200, h: 0.0230,
    ),
    RudadField(
      id: 'rawabit_party_ho_yein', label: 'Rawabit party — held',
      x: 0.4800, y: 0.4250, w: 0.1100, h: 0.0180,
    ),
    RudadField(
      id: 'rawabit_party_haazri_halqa',
      label: 'Rawabit party — attendance (Halqa)',
      x: 0.3800, y: 0.4200, w: 0.1000, h: 0.0180,
    ),
    RudadField(
      id: 'rawabit_party_haazri_circle',
      label: 'Rawabit party — attendance (Circle)',
      x: 0.2700, y: 0.4200, w: 0.1100, h: 0.0180,
    ),
    RudadField(
      id: 'rawabit_party_haazri_total',
      label: 'Rawabit party — attendance (Total)',
      x: 0.1700, y: 0.4200, w: 0.1000, h: 0.0180,
    ),
    RudadField(
      id: 'rawabit_party_notes', label: 'Rawabit party — note',
      x: 0.0700, y: 0.4200, w: 0.1000, h: 0.0180,
      type: RudadFieldType.text,
    ),
    RudadField(
      id: 'custom_1_name', label: 'Other activity 1 — name',
      x: 0.7100, y: 0.4365, w: 0.2400, h: 0.0230,
      type: RudadFieldType.text,
    ),
    RudadField(
      id: 'custom_1_tay_shuda', label: 'Other activity 1 — planned',
      x: 0.5900, y: 0.4415, w: 0.1200, h: 0.0180,
    ),
    RudadField(
      id: 'custom_1_ho_yein', label: 'Other activity 1 — held',
      x: 0.4800, y: 0.4415, w: 0.1100, h: 0.0180,
    ),
    RudadField(
      id: 'custom_1_haazri_halqa',
      label: 'Other activity 1 — attendance (Halqa)',
      x: 0.3800, y: 0.4365, w: 0.1000, h: 0.0230,
    ),
    RudadField(
      id: 'custom_1_haazri_circle',
      label: 'Other activity 1 — attendance (Circle)',
      x: 0.2700, y: 0.4365, w: 0.1100, h: 0.0180,
    ),
    RudadField(
      id: 'custom_1_haazri_total',
      label: 'Other activity 1 — attendance (Total)',
      x: 0.1700, y: 0.4365, w: 0.1000, h: 0.0230,
    ),
    RudadField(
      id: 'custom_1_notes', label: 'Other activity 1 — note',
      x: 0.0700, y: 0.4365, w: 0.1000, h: 0.0230,
      type: RudadFieldType.text,
    ),
    RudadField(
      id: 'custom_2_name', label: 'Other activity 2 — name',
      x: 0.7100, y: 0.4580, w: 0.2400, h: 0.0180,
      type: RudadFieldType.text,
    ),
    RudadField(
      id: 'custom_2_tay_shuda', label: 'Other activity 2 — planned',
      x: 0.5900, y: 0.4580, w: 0.1200, h: 0.0180,
    ),
    RudadField(
      id: 'custom_2_ho_yein', label: 'Other activity 2 — held',
      x: 0.4800, y: 0.4580, w: 0.1100, h: 0.0180,
    ),
    RudadField(
      id: 'custom_2_haazri_halqa',
      label: 'Other activity 2 — attendance (Halqa)',
      x: 0.3800, y: 0.4580, w: 0.1000, h: 0.0180,
    ),
    RudadField(
      id: 'custom_2_haazri_circle',
      label: 'Other activity 2 — attendance (Circle)',
      x: 0.2700, y: 0.4530, w: 0.1100, h: 0.0230,
    ),
    RudadField(
      id: 'custom_2_haazri_total',
      label: 'Other activity 2 — attendance (Total)',
      x: 0.1700, y: 0.4580, w: 0.1000, h: 0.0180,
    ),
    RudadField(
      id: 'custom_2_notes', label: 'Other activity 2 — note',
      x: 0.0700, y: 0.4580, w: 0.1000, h: 0.0180,
      type: RudadFieldType.text,
    ),
    RudadField(
      id: 'custom_3_name', label: 'Other activity 3 — name',
      x: 0.7050, y: 0.4745, w: 0.2450, h: 0.0230,
      type: RudadFieldType.text,
    ),
    RudadField(
      id: 'custom_3_tay_shuda', label: 'Other activity 3 — planned',
      x: 0.5900, y: 0.4745, w: 0.1200, h: 0.0230,
    ),
    RudadField(
      id: 'custom_3_ho_yein', label: 'Other activity 3 — held',
      x: 0.4800, y: 0.4745, w: 0.1100, h: 0.0230,
    ),
    RudadField(
      id: 'custom_3_haazri_halqa',
      label: 'Other activity 3 — attendance (Halqa)',
      x: 0.3750, y: 0.4745, w: 0.1050, h: 0.0230,
    ),
    RudadField(
      id: 'custom_3_haazri_circle',
      label: 'Other activity 3 — attendance (Circle)',
      x: 0.2700, y: 0.4745, w: 0.1100, h: 0.0230,
    ),
    RudadField(
      id: 'custom_3_haazri_total',
      label: 'Other activity 3 — attendance (Total)',
      x: 0.1700, y: 0.4745, w: 0.1000, h: 0.0230,
    ),
    RudadField(
      id: 'custom_3_notes', label: 'Other activity 3 — note',
      x: 0.0717, y: 0.4751, w: 0.1000, h: 0.0230,
      type: RudadFieldType.text,
    ),
    RudadField(
      id: 'rawabit_tadaad', label: 'Rawabit — count',
      x: 0.7000, y: 0.4980, w: 0.1700, h: 0.0160,
    ),
    RudadField(
      id: 'rawabit_izafa', label: 'Rawabit — added',
      x: 0.4850, y: 0.4980, w: 0.1850, h: 0.0160,
    ),
    RudadField(
      id: 'rawabit_kami', label: 'Rawabit — left',
      x: 0.2250, y: 0.4980, w: 0.2350, h: 0.0160,
    ),
    RudadField(
      id: 'rawabit_register', label: 'Register kept',
      x: 0.0167, y: 0.4992, w: 0.0550, h: 0.0160,
      type: RudadFieldType.choice,
      options: ['منتظم', 'غیر منتظم'],
    ),
    RudadField(
      id: 'ijtamai_namaz', label: 'Congregational prayer — count',
      x: 0.5975, y: 0.5171, w: 0.2400, h: 0.0160,
    ),
    RudadField(
      id: 'muttalia_quran', label: 'Study of Quran & Hadith — count',
      x: 0.2797, y: 0.5188, w: 0.1650, h: 0.0160,
    ),
    RudadField(
      id: 'ausat_haazri', label: 'Average attendance',
      x: 0.0658, y: 0.5147, w: 0.1400, h: 0.0160,
      type: RudadFieldType.computed,
    ),
    RudadField(
      id: 'raabita_hadaf', label: 'Student contact — target',
      x: 0.5942, y: 0.5391, w: 0.2480, h: 0.0160,
    ),
    RudadField(
      id: 'raabita_tadaad', label: 'Student contact — achieved',
      x: 0.3808, y: 0.5391, w: 0.1750, h: 0.0160,
    ),
    RudadField(
      id: 'raabita_sessions', label: 'Total contact sessions',
      x: 0.0683, y: 0.5373, w: 0.2150, h: 0.0160,
    ),
    RudadField(
      id: 'nizam_khair_tadaad', label: 'Nizam-e-Fajr — count',
      x: 0.7042, y: 0.5605, w: 0.1480, h: 0.0160,
    ),
    RudadField(
      id: 'adakar_karkunan', label: 'Karkunan observing it',
      x: 0.4867, y: 0.5605, w: 0.1000, h: 0.0160,
    ),
    RudadField(
      id: 'nizam_roze_o_shab', label: 'Nizam roze-o-shab — count',
      x: 0.2717, y: 0.5599, w: 0.0810, h: 0.0160,
    ),
    RudadField(
      id: 'nizam_ka_check', label: 'System checked — count',
      x: 0.0683, y: 0.5587, w: 0.1000, h: 0.0160,
    ),
    RudadField(
      id: 'library_kutub', label: 'Library — books held',
      x: 0.5925, y: 0.6073, w: 0.1770, h: 0.0180,
    ),
    RudadField(
      id: 'library_izafa', label: 'Library — added',
      x: 0.4833, y: 0.6079, w: 0.1100, h: 0.0180,
    ),
    RudadField(
      id: 'library_kami', label: 'Library — lost',
      x: 0.3800, y: 0.6062, w: 0.1000, h: 0.0180,
    ),
    RudadField(
      id: 'library_taqseem', label: 'Library — issued',
      x: 0.2742, y: 0.6068, w: 0.1050, h: 0.0180,
    ),
    RudadField(
      id: 'library_qareen', label: 'Library — readers',
      x: 0.1708, y: 0.6068, w: 0.1000, h: 0.0180,
    ),
    RudadField(
      id: 'library_register', label: 'Library register kept',
      x: 0.0200, y: 0.6035, w: 0.0500, h: 0.0230,
      type: RudadFieldType.choice,
      options: ['منتظم', 'غیر منتظم'],
    ),
    RudadField(
      id: 'shirkat_halqa', label: 'Participation — Halqa',
      x: 0.0658, y: 0.6272, w: 0.7000, h: 0.0160,
      type: RudadFieldType.text,
    ),
    RudadField(
      id: 'shirkat_zone_markaz', label: 'Participation — Area / Zone / Markaz',
      x: 0.0667, y: 0.6474, w: 0.6250, h: 0.0160,
      type: RudadFieldType.text,
    ),
    RudadField(
      id: 'ashia_taqseem', label: 'Items distributed',
      x: 0.0525, y: 0.6652, w: 0.7900, h: 0.0250,
      type: RudadFieldType.multiline,
    ),
    RudadField(
      id: 'koi_aur_baat', label: 'Anything else',
      x: 0.0608, y: 0.6902, w: 0.8350, h: 0.0400,
      type: RudadFieldType.multiline,
    ),
    RudadField(
      id: 'tabsira', label: 'Remarks',
      x: 0.0583, y: 0.7317, w: 0.8600, h: 0.0950,
      type: RudadFieldType.multiline,
    ),
    RudadField(
      id: 'incharge_name', label: 'In-charge name',
      x: 0.6383, y: 0.8620, w: 0.1700, h: 0.0160,
      type: RudadFieldType.readonly,
    ),
    RudadField(
      id: 'report_date', label: 'Date',
      x: 0.1208, y: 0.8608, w: 0.2000, h: 0.0160,
      type: RudadFieldType.readonly,
    ),
  ],
);

// ═══════════════════════════════════════════════════════════════════════════
// خاکہ بزم ساتھی — Pocket / Bazm report
//
// Landscape. 44 fields, ONE page.
//
// ⚠️ The original form ran to two pages; the vectorised version supplied on
// 2026-08-26 is a single page, and these are the fields it actually has. The
// spec lists others — risala_*, shirkat_*, koi_aur_baat, tabsira,
// ashia_taqseem, namaz_kard, diger, masjid_astalarz, taqseem_*,
// library_tabsira, ausat_haazri — which were page-2 content and have no box
// here. Deliberately absent rather than invented: a field with nowhere to sit
// on the form is a field nobody can check.
// ═══════════════════════════════════════════════════════════════════════════

const pocketTemplate = RudadTemplate(
  key: 'pocket',
  pages: [
    RudadPage(asset: 'assets/rudad/pocket_rudad.jpeg', aspectRatio: 1484 / 1046),
  ],
  fields: [
    // ── Header ────────────────────────────────────────────────────────────
    RudadField(id: 'rihaishi_ilaqa', label: 'Residential area',
        x: 0.66, y: 0.135, w: 0.13, h: 0.022,
        type: RudadFieldType.readonly),
    RudadField(id: 'area', label: 'Area',
        x: 0.50, y: 0.135, w: 0.13, h: 0.022,
        type: RudadFieldType.readonly),
    RudadField(id: 'zone', label: 'Zone',
        x: 0.34, y: 0.135, w: 0.13, h: 0.022,
        type: RudadFieldType.readonly),
    RudadField(id: 'report_session', label: 'Report session',
        x: 0.17, y: 0.135, w: 0.13, h: 0.022,
        type: RudadFieldType.readonly),

    // ── شعبہ تنظیم ────────────────────────────────────────────────────────
    RudadField(id: 'shaheen_count', label: 'Shaheen — count',
        x: 0.5017, y: 0.2504, w: 0.16, h: 0.030),
    RudadField(id: 'shaheen_izafa', label: 'Shaheen — added',
        x: 0.4060, y: 0.2519, w: 0.08, h: 0.030),
    RudadField(id: 'shaheen_kami', label: 'Shaheen — left',
        x: 0.3121, y: 0.2519, w: 0.09, h: 0.030),
    RudadField(id: 'shaheen_details', label: 'Shaheen — details',
        x: 0.1667, y: 0.2541, w: 0.13, h: 0.030,
        type: RudadFieldType.text),

    RudadField(id: 'member_count', label: 'Member — count',
        x: 0.5041, y: 0.2992, w: 0.16, h: 0.030),
    RudadField(id: 'member_izafa', label: 'Member — added',
        x: 0.4155, y: 0.2992, w: 0.08, h: 0.030),
    RudadField(id: 'member_kami', label: 'Member — left',
        x: 0.3089, y: 0.2947, w: 0.09, h: 0.030),
    RudadField(id: 'member_details', label: 'Member — details',
        x: 0.1699, y: 0.2969, w: 0.13, h: 0.030,
        type: RudadFieldType.text),

    RudadField(id: 'total_count', label: 'Total',
        x: 0.52, y: 0.3375, w: 0.16, h: 0.030,
        type: RudadFieldType.computed),

    // ── احتساعات ──────────────────────────────────────────────────────────
    RudadField(id: 'shaheen_meeting_tay_shuda',
        label: 'Shaheen meeting — planned',
        x: 0.5026, y: 0.4298, w: 0.16, h: 0.030),
    RudadField(id: 'shaheen_meeting_ho_yein', label: 'Shaheen meeting — held',
        x: 0.3486, y: 0.4321, w: 0.16, h: 0.030),
    RudadField(id: 'shaheen_meeting_haazri',
        label: 'Shaheen meeting — attendance',
        x: 0.1787, y: 0.4343, w: 0.16, h: 0.030),

    RudadField(id: 'member_meeting_tay_shuda',
        label: 'Member meeting — planned',
        x: 0.5137, y: 0.4681, w: 0.16, h: 0.030),
    RudadField(id: 'member_meeting_ho_yein', label: 'Member meeting — held',
        x: 0.3517, y: 0.4794, w: 0.16, h: 0.030),
    RudadField(id: 'member_meeting_haazri',
        label: 'Member meeting — attendance',
        x: 0.1771, y: 0.4726, w: 0.16, h: 0.030),

    RudadField(id: 'ihtisab_custom_1_tay_shuda',
        label: 'Other accountability activity — planned',
        x: 0.5057, y: 0.5222, w: 0.16, h: 0.030),
    RudadField(id: 'ihtisab_custom_1_ho_yein',
        label: 'Other accountability activity — held',
        x: 0.3454, y: 0.5199, w: 0.16, h: 0.030),
    RudadField(id: 'ihtisab_custom_1_haazri',
        label: 'Other accountability activity — attendance',
        x: 0.1835, y: 0.5109, w: 0.16, h: 0.030),

    // ── شعبہ دعوت ─────────────────────────────────────────────────────────
    RudadField(id: 'dawat_shaheen_tay_shuda',
        label: 'Dawat, Shaheen meeting — planned',
        x: 0.5073, y: 0.6483, w: 0.16, h: 0.030),
    RudadField(id: 'dawat_shaheen_ho_yein',
        label: 'Dawat, Shaheen meeting — held',
        x: 0.3470, y: 0.6460, w: 0.16, h: 0.030),
    RudadField(id: 'dawat_shaheen_haazri',
        label: 'Dawat, Shaheen meeting — attendance',
        x: 0.1708, y: 0.6415, w: 0.16, h: 0.030),

    RudadField(id: 'dawat_member_tay_shuda',
        label: 'Dawat, Member meeting — planned',
        x: 0.5089, y: 0.6888, w: 0.16, h: 0.030),
    RudadField(id: 'dawat_member_ho_yein',
        label: 'Dawat, Member meeting — held',
        x: 0.3517, y: 0.6888, w: 0.16, h: 0.030),
    RudadField(id: 'dawat_member_haazri',
        label: 'Dawat, Member meeting — attendance',
        x: 0.1692, y: 0.7001, w: 0.16, h: 0.030),

    RudadField(id: 'dawat_custom_1_tay_shuda',
        label: 'Dawat, other activity — planned',
        x: 0.5010, y: 0.7316, w: 0.16, h: 0.030),
    RudadField(id: 'dawat_custom_1_ho_yein',
        label: 'Dawat, other activity — held',
        x: 0.3454, y: 0.7294, w: 0.16, h: 0.030),
    RudadField(id: 'dawat_custom_1_haazri',
        label: 'Dawat, other activity — attendance',
        x: 0.1676, y: 0.7361, w: 0.16, h: 0.030),

    // ── اصلاحی سرگرمیاں ───────────────────────────────────────────────────
    RudadField(id: 'islahi_sargarmiyan', label: 'Reformative activities',
        x: 0.3665, y: 0.7762, w: 0.14, h: 0.022,
        type: RudadFieldType.text),
    RudadField(id: 'library_hadaf',
        label: 'Library work for reform — target',
        x: 0.6659, y: 0.8099, w: 0.10, h: 0.022),
    RudadField(id: 'karkuniyan', label: 'Karkuniyan',
        x: 0.5294, y: 0.8099, w: 0.10, h: 0.022),
    RudadField(id: 'cheque_count', label: 'Cheque — target',
        x: 0.1894, y: 0.8009, w: 0.11, h: 0.022),

    // ── تربیاتی سرگرمیاں ──────────────────────────────────────────────────
    RudadField(id: 'tarbiati_custom_tay_shuda',
        label: 'Training activity — planned',
        x: 0.51, y: 0.878, w: 0.16, h: 0.030),
    RudadField(id: 'tarbiati_custom_ho_yein',
        label: 'Training activity — held',
        x: 0.34, y: 0.878, w: 0.16, h: 0.030),
    RudadField(id: 'tarbiati_custom_raabita',
        label: 'Training activity — total contact',
        x: 0.17, y: 0.878, w: 0.16, h: 0.030),

    RudadField(id: 'samaji_khidmat_tay_shuda',
        label: 'Social service — planned',
        x: 0.51, y: 0.916, w: 0.16, h: 0.030),
    RudadField(id: 'samaji_khidmat_ho_yein', label: 'Social service — held',
        x: 0.34, y: 0.916, w: 0.16, h: 0.030),
    RudadField(id: 'samaji_khidmat_raabita',
        label: 'Social service — total contact',
        x: 0.17, y: 0.916, w: 0.16, h: 0.030),

    RudadField(id: 'taqreeb_taqseem_tay_shuda',
        label: 'Newspaper distribution event — planned',
        x: 0.51, y: 0.954, w: 0.16, h: 0.030),
    RudadField(id: 'taqreeb_taqseem_ho_yein',
        label: 'Newspaper distribution event — held',
        x: 0.34, y: 0.954, w: 0.16, h: 0.030),
    RudadField(id: 'taqreeb_taqseem_raabita',
        label: 'Newspaper distribution event — total contact',
        x: 0.17, y: 0.954, w: 0.16, h: 0.030),
  ],
);

/// Both templates, by key.

// ═══════════════════════════════════════════════════════════════════════════
// نظم کی رپورٹ — Nazim report. TWO PAGES.
//
// The finish line of the whole chain: circles and Bazms file their own yearly
// reports, and this one aggregates THOSE rather than re-adding every monthly
// row. Nothing follows it but a PDF.
//
// ⚠️ THE ONLY TWO-PAGE FORM IN THE APP, AND THE PAGES ARE NOT THE SAME SHAPE.
// 986×1595 and 970×1600 — 0.618 against 0.606. They are separate photographs
// of separate sheets, so each `RudadPage` carries its own aspect ratio. A
// single template-wide ratio would stretch one of them and put every
// coordinate on it slightly out, which reads as bad calibration rather than a
// bug.
//
// SURVEYED 2026-09-05 — every coordinate below was measured against the real
// scan by the Nazim in `/nazim/rudad-calibration` and exported, exactly as
// the circle form was on 2026-08-27. They are not estimates, so a misaligned
// box IS a defect now rather than expected drift.
//
// ⚠️ THE EXPORT CARRIES NO `page:` MARKERS, and the pages are not separable
// from the numbers alone: both sheets run y from ~0.06 to ~0.95, so a
// page-2 field looks exactly like a page-1 field to anything reading
// coordinates. The split was carried over from the previous block by ID and
// then checked against the export order — page 1 ends at
// `trb_bahn_attendance` (y 0.9488) and page 2 begins at `bazm_units_start`
// (y 0.0625), which is where the survey's y resets. If this block is ever
// replaced wholesale again, re-attach the pages the same way: dropping them
// silently files 86 boxes onto the wrong sheet, and every one of them will
// still render.
//
// Page 1 — شعبہ تنظیم, شعبہ دعوت, شعبہ تربیت.
// Page 2 — بزم, بیت المال, distribution, remarks.
// 185 fields.
// ═══════════════════════════════════════════════════════════════════════════

const nazimTemplate = RudadTemplate(
  key: 'nazim',
  pages: [
    RudadPage(asset: 'assets/rudad/nazim_report_page_1.jpeg', aspectRatio: 986 / 1595),
    RudadPage(asset: 'assets/rudad/nazim_report_page_2.jpeg', aspectRatio: 970 / 1600),
  ],
  fields: [
    RudadField(
      id: 'unit_name', label: 'Unit / Muqam name',
      x: 0.7708, y: 0.0602, w: 0.1521, h: 0.0163,
      type: RudadFieldType.readonly,
    ),
    RudadField(
      id: 'area', label: 'Area',
      x: 0.6563, y: 0.0602, w: 0.1116, h: 0.0163,
      type: RudadFieldType.readonly,
    ),
    RudadField(
      id: 'group_name', label: 'Group / Abad',
      x: 0.5185, y: 0.0613, w: 0.1318, h: 0.0163,
      type: RudadFieldType.readonly,
    ),
    RudadField(
      id: 'report_session', label: 'Session',
      x: 0.4057, y: 0.0602, w: 0.0913, h: 0.0163,
      type: RudadFieldType.readonly,
    ),
    RudadField(
      id: 'shuba', label: 'Shuba',
      x: 0.3043, y: 0.0602, w: 0.0913, h: 0.0163,
      type: RudadFieldType.readonly,
    ),
    RudadField(
      id: 'reports_received', label: 'Reports received / expected',
      x: 0.1521, y: 0.0602, w: 0.1420, h: 0.0163,
    ),
    RudadField(
      id: 'report_date', label: 'Date',
      x: 0.0304, y: 0.0602, w: 0.1116, h: 0.0163,
      type: RudadFieldType.readonly,
    ),
    RudadField(
      id: 'org_arkan_start', label: 'Arkan — start',
      x: 0.6492, y: 0.1593, w: 0.1521, h: 0.0263,
    ),
    RudadField(
      id: 'org_arkan_end', label: 'Arkan — end',
      x: 0.4970, y: 0.1593, w: 0.1521, h: 0.0243,
    ),
    RudadField(
      id: 'org_arkan_increase', label: 'Arkan — increase',
      x: 0.3448, y: 0.1593, w: 0.1471, h: 0.0263,
    ),
    RudadField(
      id: 'org_arkan_decrease', label: 'Arkan — decrease',
      x: 0.2027, y: 0.1593, w: 0.1421, h: 0.0263,
    ),
    RudadField(
      id: 'org_arkan_detail', label: 'Arkan — details',
      x: 0.0205, y: 0.1593, w: 0.1821, h: 0.0263,
      type: RudadFieldType.text,
    ),
    RudadField(
      id: 'org_rafqa_start', label: 'Rufaqa — start',
      x: 0.6492, y: 0.1843, w: 0.1521, h: 0.0263,
    ),
    RudadField(
      id: 'org_rafqa_end', label: 'Rufaqa — end',
      x: 0.4920, y: 0.1843, w: 0.1571, h: 0.0263,
    ),
    RudadField(
      id: 'org_rafqa_increase', label: 'Rufaqa — increase',
      x: 0.3448, y: 0.1843, w: 0.1471, h: 0.0263,
    ),
    RudadField(
      id: 'org_rafqa_decrease', label: 'Rufaqa — decrease',
      x: 0.1977, y: 0.1843, w: 0.1471, h: 0.0263,
    ),
    RudadField(
      id: 'org_rafqa_detail', label: 'Rufaqa — details',
      x: 0.0205, y: 0.1843, w: 0.1771, h: 0.0263,
      type: RudadFieldType.text,
    ),
    RudadField(
      id: 'org_karkunan_start', label: 'Karkunan — start',
      x: 0.6492, y: 0.2094, w: 0.1521, h: 0.0313,
    ),
    RudadField(
      id: 'org_karkunan_end', label: 'Karkunan — end',
      x: 0.4920, y: 0.2094, w: 0.1571, h: 0.0313,
    ),
    RudadField(
      id: 'org_karkunan_increase', label: 'Karkunan — increase',
      x: 0.3448, y: 0.2094, w: 0.1471, h: 0.0313,
    ),
    RudadField(
      id: 'org_karkunan_decrease', label: 'Karkunan — decrease',
      x: 0.2027, y: 0.2094, w: 0.1421, h: 0.0313,
    ),
    RudadField(
      id: 'org_karkunan_detail', label: 'Karkunan — details',
      x: 0.0205, y: 0.2094, w: 0.1821, h: 0.0313,
      type: RudadFieldType.text,
    ),
    RudadField(
      id: 'org_kul_start', label: 'Total — start',
      x: 0.6492, y: 0.2395, w: 0.1521, h: 0.0313,
    ),
    RudadField(
      id: 'org_kul_end', label: 'Total — end',
      x: 0.4920, y: 0.2395, w: 0.1571, h: 0.0313,
    ),
    RudadField(
      id: 'org_kul_increase', label: 'Total — increase',
      x: 0.3448, y: 0.2395, w: 0.1471, h: 0.0313,
    ),
    RudadField(
      id: 'org_kul_decrease', label: 'Total — decrease',
      x: 0.2027, y: 0.2395, w: 0.1421, h: 0.0313,
    ),
    RudadField(
      id: 'org_kul_detail', label: 'Total — details',
      x: 0.0205, y: 0.2395, w: 0.1821, h: 0.0313,
      type: RudadFieldType.text,
    ),
    RudadField(
      id: 'circles_total', label: 'Circles — total',
      x: 0.7192, y: 0.2759, w: 0.1017, h: 0.0313,
    ),
    RudadField(
      id: 'circles_asnad', label: 'Circles — asnad',
      x: 0.5398, y: 0.2797, w: 0.0967, h: 0.0263,
    ),
    RudadField(
      id: 'karkunan_total', label: 'Karkunan — total',
      x: 0.3499, y: 0.2803, w: 0.0967, h: 0.0263,
    ),
    RudadField(
      id: 'asnad_total', label: 'Asnad — total',
      x: 0.1778, y: 0.2803, w: 0.1067, h: 0.0263,
    ),
    RudadField(
      id: 'kami_total', label: 'Kami — total',
      x: 0.0206, y: 0.2803, w: 0.1067, h: 0.0263,
    ),
    RudadField(
      id: 'ijt_intikhab_planned', label: 'Intikhab ijtima — planned',
      x: 0.5834, y: 0.3461, w: 0.1773, h: 0.0263,
    ),
    RudadField(
      id: 'ijt_intikhab_held', label: 'Intikhab ijtima — held',
      x: 0.3911, y: 0.3461, w: 0.1921, h: 0.0263,
    ),
    RudadField(
      id: 'ijt_intikhab_attendance', label: 'Intikhab ijtima — attendance',
      x: 0.2084, y: 0.3461, w: 0.1826, h: 0.0263,
    ),
    RudadField(
      id: 'ijt_intikhab_no_report', label: 'Intikhab ijtima — reports missing',
      x: 0.0255, y: 0.3461, w: 0.1828, h: 0.0263,
    ),
    RudadField(
      id: 'ijt_karkunan_planned', label: 'Karkunan ijtima — planned',
      x: 0.5803, y: 0.3744, w: 0.1823, h: 0.0263,
    ),
    RudadField(
      id: 'ijt_karkunan_held', label: 'Karkunan ijtima — held',
      x: 0.3911, y: 0.3712, w: 0.1921, h: 0.0263,
    ),
    RudadField(
      id: 'ijt_karkunan_attendance', label: 'Karkunan ijtima — attendance',
      x: 0.2084, y: 0.3712, w: 0.1826, h: 0.0263,
    ),
    RudadField(
      id: 'ijt_karkunan_no_report', label: 'Karkunan ijtima — reports missing',
      x: 0.0255, y: 0.3712, w: 0.1828, h: 0.0263,
    ),
    RudadField(
      id: 'ijt_circle_meeting_planned', label: 'Circle meeting — planned',
      x: 0.5832, y: 0.4020, w: 0.1773, h: 0.0263,
    ),
    RudadField(
      id: 'ijt_circle_meeting_held', label: 'Circle meeting — held',
      x: 0.3861, y: 0.4012, w: 0.1971, h: 0.0263,
    ),
    RudadField(
      id: 'ijt_circle_meeting_attendance', label: 'Circle meeting — attendance',
      x: 0.2084, y: 0.4012, w: 0.1776, h: 0.0263,
    ),
    RudadField(
      id: 'ijt_circle_meeting_no_report', label: 'Circle meeting — reports missing',
      x: 0.0205, y: 0.4012, w: 0.1828, h: 0.0263,
    ),
    RudadField(
      id: 'dawah_dars_quran_planned', label: 'Dars-e-Quran — planned',
      x: 0.5780, y: 0.5254, w: 0.1421, h: 0.0263,
    ),
    RudadField(
      id: 'dawah_dars_quran_held_circle', label: 'Dars-e-Quran — held (circle)',
      x: 0.4268, y: 0.5238, w: 0.1517, h: 0.0263,
    ),
    RudadField(
      id: 'dawah_dars_quran_att_circle', label: 'Dars-e-Quran — attendance (circle)',
      x: 0.2768, y: 0.5251, w: 0.1520, h: 0.0263,
    ),
    RudadField(
      id: 'dawah_dars_quran_held_area', label: 'Dars-e-Quran — held (area)',
      x: 0.1551, y: 0.5244, w: 0.1216, h: 0.0263,
    ),
    RudadField(
      id: 'dawah_dars_quran_att_area', label: 'Dars-e-Quran — attendance (area)',
      x: 0.0190, y: 0.5251, w: 0.1366, h: 0.0263,
    ),
    RudadField(
      id: 'dawah_rabita_party_planned', label: 'Rabita party — planned',
      x: 0.5752, y: 0.5495, w: 0.1421, h: 0.0313,
    ),
    RudadField(
      id: 'dawah_rabita_party_held_circle', label: 'Rabita party — held (circle)',
      x: 0.4278, y: 0.5502, w: 0.1467, h: 0.0263,
    ),
    RudadField(
      id: 'dawah_rabita_party_att_circle', label: 'Rabita party — attendance (circle)',
      x: 0.2747, y: 0.5508, w: 0.1470, h: 0.0263,
    ),
    RudadField(
      id: 'dawah_rabita_party_held_area', label: 'Rabita party — held (area)',
      x: 0.1551, y: 0.5514, w: 0.1216, h: 0.0263,
    ),
    RudadField(
      id: 'dawah_rabita_party_att_area', label: 'Rabita party — attendance (area)',
      x: 0.0221, y: 0.5514, w: 0.1316, h: 0.0263,
    ),
    RudadField(
      id: 'dawah_extra_1_planned', label: 'Dawah — other 1 — planned',
      x: 0.5780, y: 0.5806, w: 0.1421, h: 0.0263,
    ),
    RudadField(
      id: 'dawah_extra_1_held_circle', label: 'Dawah — other 1 — held (circle)',
      x: 0.4268, y: 0.5797, w: 0.1467, h: 0.0263,
    ),
    RudadField(
      id: 'dawah_extra_1_att_circle', label: 'Dawah — other 1 — attendance (circle)',
      x: 0.2790, y: 0.5806, w: 0.1470, h: 0.0263,
    ),
    RudadField(
      id: 'dawah_extra_1_held_area', label: 'Dawah — other 1 — held (area)',
      x: 0.1523, y: 0.5806, w: 0.1266, h: 0.0263,
    ),
    RudadField(
      id: 'dawah_extra_1_att_area', label: 'Dawah — other 1 — attendance (area)',
      x: 0.0200, y: 0.5753, w: 0.1316, h: 0.0313,
    ),
    RudadField(
      id: 'dawah_extra_2_planned', label: 'Dawah — other 2 — planned',
      x: 0.5721, y: 0.6062, w: 0.1521, h: 0.0163,
    ),
    RudadField(
      id: 'dawah_extra_2_held_circle', label: 'Dawah — other 2 — held (circle)',
      x: 0.4268, y: 0.6049, w: 0.1467, h: 0.0213,
    ),
    RudadField(
      id: 'dawah_extra_2_att_circle', label: 'Dawah — other 2 — attendance (circle)',
      x: 0.2788, y: 0.6068, w: 0.1420, h: 0.0213,
    ),
    RudadField(
      id: 'dawah_extra_2_held_area', label: 'Dawah — other 2 — held (area)',
      x: 0.1530, y: 0.6062, w: 0.1266, h: 0.0213,
    ),
    RudadField(
      id: 'dawah_extra_2_att_area', label: 'Dawah — other 2 — attendance (area)',
      x: 0.0222, y: 0.6055, w: 0.1316, h: 0.0213,
    ),
    RudadField(
      id: 'taqseem_kutub', label: 'Kutub — distributed',
      x: 0.7380, y: 0.6381, w: 0.1217, h: 0.0163,
    ),
    RudadField(
      id: 'taqseem_count', label: 'Kutub — count',
      x: 0.5874, y: 0.6400, w: 0.1067, h: 0.0163,
    ),
    RudadField(
      id: 'taqseem_tarteeb', label: 'Kutub — arranged by',
      x: 0.2721, y: 0.6369, w: 0.1076, h: 0.0163,
      type: RudadFieldType.text,
    ),
    RudadField(
      id: 'mutalia_quran', label: 'Mutalia Quran o Seerat',
      x: 0.5656, y: 0.6620, w: 0.1773, h: 0.0240,
    ),
    RudadField(
      id: 'mutalia_partner', label: 'Mutalia — partner',
      x: 0.2951, y: 0.6570, w: 0.1826, h: 0.0290,
      type: RudadFieldType.text,
    ),
    RudadField(
      id: 'mutalia_attendance', label: 'Mutalia — attendance',
      x: 0.0221, y: 0.6558, w: 0.1931, h: 0.0313,
    ),
    RudadField(
      id: 'rabita_tulaba', label: 'Rabita talaba',
      x: 0.7032, y: 0.6860, w: 0.1320, h: 0.0313,
    ),
    RudadField(
      id: 'rabita_gul', label: 'Gul rabita',
      x: 0.3062, y: 0.6891, w: 0.1174, h: 0.0263,
    ),
    RudadField(
      id: 'rabita_tarteeb', label: 'Rabita — arranged by',
      x: 0.0155, y: 0.6847, w: 0.1337, h: 0.0290,
      type: RudadFieldType.text,
    ),
    RudadField(
      id: 'library_kutub', label: 'Library — books',
      x: 0.6288, y: 0.7185, w: 0.1420, h: 0.0163,
    ),
    RudadField(
      id: 'library_asnad', label: 'Library — asnad',
      x: 0.4767, y: 0.7185, w: 0.1318, h: 0.0163,
    ),
    RudadField(
      id: 'library_taqseem', label: 'Library — distributed',
      x: 0.3347, y: 0.7185, w: 0.1217, h: 0.0163,
    ),
    RudadField(
      id: 'library_naqd', label: 'Library — cash',
      x: 0.1927, y: 0.7185, w: 0.1217, h: 0.0163,
    ),
    RudadField(
      id: 'library_tarteeb', label: 'Library — arranged by',
      x: 0.0355, y: 0.7185, w: 0.1420, h: 0.0163,
      type: RudadFieldType.text,
    ),
    RudadField(
      id: 'qiyam_number', label: 'Qiyam — number',
      x: 0.7690, y: 0.7877, w: 0.1217, h: 0.0263,
    ),
    RudadField(
      id: 'azkar_karkunan', label: 'Azkar — karkunan',
      x: 0.4992, y: 0.7858, w: 0.1277, h: 0.0263,
    ),
    RudadField(
      id: 'azdani_nasihat', label: 'Azdani nasihat',
      x: 0.2899, y: 0.7846, w: 0.1224, h: 0.0263,
    ),
    RudadField(
      id: 'azkar_karkunan_2', label: 'Azkar — karkunan (2)',
      x: 0.0221, y: 0.7890, w: 0.1276, h: 0.0213,
    ),
    RudadField(
      id: 'qiyam_roz_shab', label: 'Qiyam roz o shab',
      x: 0.4382, y: 0.8135, w: 0.2497, h: 0.0263,
      type: RudadFieldType.text,
    ),
    RudadField(
      id: 'tanzeem_tafheem', label: 'Tafheem / taraqqi',
      x: 0.0179, y: 0.8141, w: 0.2403, h: 0.0263,
      type: RudadFieldType.text,
    ),
    RudadField(
      id: 'trb_sair_planned', label: 'Tarbiyati sair — planned',
      x: 0.4111, y: 0.8409, w: 0.1771, h: 0.0263,
    ),
    RudadField(
      id: 'trb_sair_held', label: 'Tarbiyati sair — held',
      x: 0.2235, y: 0.8464, w: 0.1724, h: 0.0163,
    ),
    RudadField(
      id: 'trb_sair_attendance', label: 'Tarbiyati sair — attendance',
      x: 0.0086, y: 0.8458, w: 0.2028, h: 0.0163,
    ),
    RudadField(
      id: 'trb_islami_circle_planned', label: 'Islami circle — planned',
      x: 0.4121, y: 0.8666, w: 0.1771, h: 0.0313,
    ),
    RudadField(
      id: 'trb_islami_circle_held', label: 'Islami circle — held',
      x: 0.2111, y: 0.8702, w: 0.1974, h: 0.0263,
    ),
    RudadField(
      id: 'trb_islami_circle_attendance', label: 'Islami circle — attendance',
      x: 0.0159, y: 0.8702, w: 0.2028, h: 0.0263,
    ),
    RudadField(
      id: 'trb_akhlaqi_planned', label: 'Akhlaqi nizam — planned',
      x: 0.4111, y: 0.8960, w: 0.1771, h: 0.0263,
    ),
    RudadField(
      id: 'trb_akhlaqi_held', label: 'Akhlaqi nizam — held',
      x: 0.2122, y: 0.8978, w: 0.2024, h: 0.0263,
    ),
    RudadField(
      id: 'trb_akhlaqi_attendance', label: 'Akhlaqi nizam — attendance',
      x: 0.0221, y: 0.8966, w: 0.2028, h: 0.0263,
    ),
    RudadField(
      id: 'trb_infiradi_planned', label: 'Infiradi khel — planned',
      x: 0.4071, y: 0.9200, w: 0.1771, h: 0.0313,
    ),
    RudadField(
      id: 'trb_infiradi_held', label: 'Infiradi khel — held',
      x: 0.2111, y: 0.9224, w: 0.1974, h: 0.0263,
    ),
    RudadField(
      id: 'trb_infiradi_attendance', label: 'Infiradi khel — attendance',
      x: 0.0165, y: 0.9231, w: 0.2028, h: 0.0213,
    ),
    RudadField(
      id: 'trb_bahn_planned', label: 'Shuba bahn — mubahisat — planned',
      x: 0.4082, y: 0.9501, w: 0.1771, h: 0.0263,
    ),
    RudadField(
      id: 'trb_bahn_held', label: 'Shuba bahn — mubahisat — held',
      x: 0.2142, y: 0.9494, w: 0.1974, h: 0.0263,
    ),
    RudadField(
      id: 'trb_bahn_attendance', label: 'Shuba bahn — mubahisat — attendance',
      x: 0.0221, y: 0.9488, w: 0.1928, h: 0.0263,
    ),
    RudadField(
      id: 'bazm_units_start', label: 'Bazm units — start',
      x: 0.6672, y: 0.0625, w: 0.1237, h: 0.0163,
      page: 1,
    ),
    RudadField(
      id: 'bazm_units_increase', label: 'Bazm units — increase',
      x: 0.3179, y: 0.0606, w: 0.1856, h: 0.0163,
      page: 1,
    ),
    RudadField(
      id: 'bazm_units_decrease', label: 'Bazm units — decrease',
      x: 0.0243, y: 0.0631, w: 0.1649, h: 0.0163,
      page: 1,
    ),
    RudadField(
      id: 'bazm_shaheen_start', label: 'Shaheen — start',
      x: 0.5946, y: 0.0880, w: 0.0884, h: 0.0163,
      page: 1,
    ),
    RudadField(
      id: 'bazm_shaheen_end', label: 'Shaheen — end',
      x: 0.3930, y: 0.0816, w: 0.1034, h: 0.0263,
      page: 1,
    ),
    RudadField(
      id: 'bazm_shaheen_increase', label: 'Shaheen — increase',
      x: 0.2065, y: 0.0804, w: 0.1040, h: 0.0263,
      page: 1,
    ),
    RudadField(
      id: 'bazm_shaheen_decrease', label: 'Shaheen — decrease',
      x: 0.0359, y: 0.0797, w: 0.0840, h: 0.0263,
      page: 1,
    ),
    RudadField(
      id: 'bazm_members_start', label: 'Members — start',
      x: 0.5996, y: 0.1110, w: 0.0784, h: 0.0213,
      page: 1,
    ),
    RudadField(
      id: 'bazm_members_end', label: 'Members — end',
      x: 0.3985, y: 0.1046, w: 0.1034, h: 0.0313,
      page: 1,
    ),
    RudadField(
      id: 'bazm_members_increase', label: 'Members — increase',
      x: 0.2118, y: 0.1072, w: 0.0990, h: 0.0263,
      page: 1,
    ),
    RudadField(
      id: 'bazm_members_decrease', label: 'Members — decrease',
      x: 0.0348, y: 0.1066, w: 0.0890, h: 0.0263,
      page: 1,
    ),
    RudadField(
      id: 'bza_tafreehi_planned', label: 'Tafreehi — planned',
      x: 0.4033, y: 0.1637, w: 0.1946, h: 0.0313,
      page: 1,
    ),
    RudadField(
      id: 'bza_tafreehi_held', label: 'Tafreehi — held',
      x: 0.2227, y: 0.1637, w: 0.1803, h: 0.0263,
      page: 1,
    ),
    RudadField(
      id: 'bza_tafreehi_attendance', label: 'Tafreehi — attendance',
      x: 0.0361, y: 0.1637, w: 0.1862, h: 0.0263,
      page: 1,
    ),
    RudadField(
      id: 'bza_dawati_planned', label: 'Dawati — planned',
      x: 0.4033, y: 0.1938, w: 0.1946, h: 0.0263,
      page: 1,
    ),
    RudadField(
      id: 'bza_dawati_held', label: 'Dawati — held',
      x: 0.2177, y: 0.1888, w: 0.1853, h: 0.0313,
      page: 1,
    ),
    RudadField(
      id: 'bza_dawati_attendance', label: 'Dawati — attendance',
      x: 0.0361, y: 0.1888, w: 0.1812, h: 0.0313,
      page: 1,
    ),
    RudadField(
      id: 'bza_tarbiyati_planned', label: 'Tarbiyati — planned',
      x: 0.4033, y: 0.2188, w: 0.1946, h: 0.0263,
      page: 1,
    ),
    RudadField(
      id: 'bza_tarbiyati_held', label: 'Tarbiyati — held',
      x: 0.2177, y: 0.2188, w: 0.1853, h: 0.0263,
      page: 1,
    ),
    RudadField(
      id: 'bza_tarbiyati_attendance', label: 'Tarbiyati — attendance',
      x: 0.0361, y: 0.2188, w: 0.1812, h: 0.0263,
      page: 1,
    ),
    RudadField(
      id: 'bza_samaji_planned', label: 'Samaji nashisten — planned',
      x: 0.4033, y: 0.2450, w: 0.1996, h: 0.0313,
      page: 1,
    ),
    RudadField(
      id: 'bza_samaji_held', label: 'Samaji nashisten — held',
      x: 0.2177, y: 0.2450, w: 0.1853, h: 0.0313,
      page: 1,
    ),
    RudadField(
      id: 'bza_samaji_attendance', label: 'Samaji nashisten — attendance',
      x: 0.0361, y: 0.2450, w: 0.1812, h: 0.0313,
      page: 1,
    ),
    RudadField(
      id: 'bza_taqreeb_planned', label: 'Taqreeb taqseem itlaat — planned',
      x: 0.4033, y: 0.2750, w: 0.1946, h: 0.0263,
      page: 1,
    ),
    RudadField(
      id: 'bza_taqreeb_held', label: 'Taqreeb taqseem itlaat — held',
      x: 0.2177, y: 0.2750, w: 0.1853, h: 0.0263,
      page: 1,
    ),
    RudadField(
      id: 'bza_taqreeb_attendance', label: 'Taqreeb taqseem itlaat — attendance',
      x: 0.0361, y: 0.2750, w: 0.1812, h: 0.0313,
      page: 1,
    ),
    RudadField(
      id: 'namaz_guard_taqseem', label: 'Namaz guard — distributed',
      x: 0.6371, y: 0.3329, w: 0.1743, h: 0.0263,
      page: 1,
    ),
    RudadField(
      id: 'namaz_guard_members', label: 'Namaz guard — members',
      x: 0.3218, y: 0.3325, w: 0.2018, h: 0.0263,
      page: 1,
    ),
    RudadField(
      id: 'namaz_guard_nazm', label: 'Namaz guard — nazm',
      x: 0.0346, y: 0.3325, w: 0.2015, h: 0.0263,
      type: RudadFieldType.text,
      page: 1,
    ),
    RudadField(
      id: 'bazm_library_kutub', label: 'Bazm library — books',
      x: 0.5942, y: 0.3588, w: 0.2093, h: 0.0263,
      page: 1,
    ),
    RudadField(
      id: 'bazm_library_taqseem', label: 'Bazm library — distributed',
      x: 0.3224, y: 0.3588, w: 0.2112, h: 0.0263,
      page: 1,
    ),
    RudadField(
      id: 'bazm_library_date', label: 'Bazm library — date',
      x: 0.0346, y: 0.3588, w: 0.2171, h: 0.0263,
      type: RudadFieldType.text,
      page: 1,
    ),
    RudadField(
      id: 'bmal_sarah_qadar', label: 'Amanat — sarah sameen',
      x: 0.4951, y: 0.4343, w: 0.1196, h: 0.0163,
      page: 1,
    ),
    RudadField(
      id: 'bmal_raseed_qadar', label: 'Amanat — receipt amount',
      x: 0.2538, y: 0.4337, w: 0.1312, h: 0.0163,
      page: 1,
    ),
    RudadField(
      id: 'bmal_raseed_numbers', label: 'Amanat — receipt numbers',
      x: 0.0359, y: 0.4337, w: 0.1215, h: 0.0163,
      type: RudadFieldType.text,
      page: 1,
    ),
    RudadField(
      id: 'bmal_karkunan_qarz', label: 'Amanat karkunan — qarz-e-hasana',
      x: 0.6495, y: 0.4950, w: 0.1340, h: 0.0163,
      page: 1,
    ),
    RudadField(
      id: 'bmal_karkunan_wasool', label: 'Amanat karkunan — recovered',
      x: 0.4845, y: 0.4950, w: 0.1546, h: 0.0163,
      page: 1,
    ),
    RudadField(
      id: 'bmal_karkunan_markaz', label: 'Amanat karkunan — sent to markaz',
      x: 0.3402, y: 0.4950, w: 0.1340, h: 0.0163,
      page: 1,
    ),
    RudadField(
      id: 'bmal_karkunan_akhrajat', label: 'Amanat karkunan — expenses',
      x: 0.1856, y: 0.4950, w: 0.1443, h: 0.0163,
      page: 1,
    ),
    RudadField(
      id: 'bmal_karkunan_baqi', label: 'Amanat karkunan — balance',
      x: 0.0361, y: 0.4950, w: 0.1392, h: 0.0163,
      page: 1,
    ),
    RudadField(
      id: 'bmal_muawineen_qarz', label: 'Amanat muawineen — qarz-e-hasana',
      x: 0.6495, y: 0.5200, w: 0.1340, h: 0.0163,
      page: 1,
    ),
    RudadField(
      id: 'bmal_muawineen_wasool', label: 'Amanat muawineen — recovered',
      x: 0.4845, y: 0.5200, w: 0.1546, h: 0.0163,
      page: 1,
    ),
    RudadField(
      id: 'bmal_muawineen_markaz', label: 'Amanat muawineen — sent to markaz',
      x: 0.3402, y: 0.5200, w: 0.1340, h: 0.0163,
      page: 1,
    ),
    RudadField(
      id: 'bmal_muawineen_akhrajat', label: 'Amanat muawineen — expenses',
      x: 0.1856, y: 0.5200, w: 0.1443, h: 0.0163,
      page: 1,
    ),
    RudadField(
      id: 'bmal_muawineen_baqi', label: 'Amanat muawineen — balance',
      x: 0.0361, y: 0.5200, w: 0.1392, h: 0.0163,
      page: 1,
    ),
    RudadField(
      id: 'bmal_salana_qarz', label: 'Salana fund — qarz-e-hasana',
      x: 0.6495, y: 0.5450, w: 0.1340, h: 0.0163,
      page: 1,
    ),
    RudadField(
      id: 'bmal_salana_wasool', label: 'Salana fund — recovered',
      x: 0.4845, y: 0.5450, w: 0.1546, h: 0.0163,
      page: 1,
    ),
    RudadField(
      id: 'bmal_salana_markaz', label: 'Salana fund — sent to markaz',
      x: 0.3402, y: 0.5450, w: 0.1340, h: 0.0163,
      page: 1,
    ),
    RudadField(
      id: 'bmal_salana_akhrajat', label: 'Salana fund — expenses',
      x: 0.1856, y: 0.5450, w: 0.1443, h: 0.0163,
      page: 1,
    ),
    RudadField(
      id: 'bmal_salana_baqi', label: 'Salana fund — balance',
      x: 0.0361, y: 0.5450, w: 0.1392, h: 0.0163,
      page: 1,
    ),
    RudadField(
      id: 'bmal_zakat_qarz', label: 'Zakat fund — qarz-e-hasana',
      x: 0.6495, y: 0.5675, w: 0.1340, h: 0.0163,
      page: 1,
    ),
    RudadField(
      id: 'bmal_zakat_wasool', label: 'Zakat fund — recovered',
      x: 0.4845, y: 0.5675, w: 0.1546, h: 0.0163,
      page: 1,
    ),
    RudadField(
      id: 'bmal_zakat_markaz', label: 'Zakat fund — sent to markaz',
      x: 0.3402, y: 0.5675, w: 0.1340, h: 0.0163,
      page: 1,
    ),
    RudadField(
      id: 'bmal_zakat_akhrajat', label: 'Zakat fund — expenses',
      x: 0.1856, y: 0.5675, w: 0.1443, h: 0.0163,
      page: 1,
    ),
    RudadField(
      id: 'bmal_zakat_baqi', label: 'Zakat fund — balance',
      x: 0.0361, y: 0.5675, w: 0.1392, h: 0.0163,
      page: 1,
    ),
    RudadField(
      id: 'exp_1_detail', label: 'Expense 1 — detail',
      x: 0.6290, y: 0.6146, w: 0.2371, h: 0.0263,
      type: RudadFieldType.text,
      page: 1,
    ),
    RudadField(
      id: 'exp_1_amount', label: 'Expense 1 — amount',
      x: 0.4905, y: 0.6133, w: 0.1384, h: 0.0263,
      page: 1,
    ),
    RudadField(
      id: 'exp_2_detail', label: 'Expense 2 — detail',
      x: 0.6279, y: 0.6401, w: 0.2371, h: 0.0263,
      type: RudadFieldType.text,
      page: 1,
    ),
    RudadField(
      id: 'exp_2_amount', label: 'Expense 2 — amount',
      x: 0.4884, y: 0.6382, w: 0.1384, h: 0.0263,
      page: 1,
    ),
    RudadField(
      id: 'exp_3_detail', label: 'Expense 3 — detail',
      x: 0.6268, y: 0.6645, w: 0.2371, h: 0.0263,
      type: RudadFieldType.text,
      page: 1,
    ),
    RudadField(
      id: 'exp_3_amount', label: 'Expense 3 — amount',
      x: 0.4894, y: 0.6652, w: 0.1384, h: 0.0263,
      page: 1,
    ),
    RudadField(
      id: 'exp_4_detail', label: 'Expense 4 — detail',
      x: 0.6290, y: 0.6901, w: 0.2371, h: 0.0263,
      type: RudadFieldType.text,
      page: 1,
    ),
    RudadField(
      id: 'exp_4_amount', label: 'Expense 4 — amount',
      x: 0.4884, y: 0.6920, w: 0.1434, h: 0.0213,
      page: 1,
    ),
    RudadField(
      id: 'exp_5_detail', label: 'Expense 5 — detail',
      x: 0.1630, y: 0.6152, w: 0.2421, h: 0.0263,
      type: RudadFieldType.text,
      page: 1,
    ),
    RudadField(
      id: 'exp_5_amount', label: 'Expense 5 — amount',
      x: 0.0382, y: 0.6139, w: 0.1234, h: 0.0263,
      page: 1,
    ),
    RudadField(
      id: 'exp_6_detail', label: 'Expense 6 — detail',
      x: 0.1651, y: 0.6401, w: 0.2421, h: 0.0263,
      type: RudadFieldType.text,
      page: 1,
    ),
    RudadField(
      id: 'exp_6_amount', label: 'Expense 6 — amount',
      x: 0.0382, y: 0.6389, w: 0.1284, h: 0.0263,
      page: 1,
    ),
    RudadField(
      id: 'exp_7_detail', label: 'Expense 7 — detail',
      x: 0.1641, y: 0.6664, w: 0.2421, h: 0.0213,
      type: RudadFieldType.text,
      page: 1,
    ),
    RudadField(
      id: 'exp_7_amount', label: 'Expense 7 — amount',
      x: 0.0350, y: 0.6658, w: 0.1284, h: 0.0263,
      page: 1,
    ),
    RudadField(
      id: 'exp_total', label: 'Expenses — total',
      x: 0.0382, y: 0.6901, w: 0.1234, h: 0.0263,
      page: 1,
    ),
    RudadField(
      id: 'risala_hadaf', label: 'Risala — target',
      x: 0.6392, y: 0.7200, w: 0.1140, h: 0.0263,
      page: 1,
    ),
    RudadField(
      id: 'risala_aae', label: 'Risala — received',
      x: 0.4442, y: 0.7223, w: 0.0987, h: 0.0263,
      page: 1,
    ),
    RudadField(
      id: 'risala_taqseem', label: 'Risala — distributed',
      x: 0.2337, y: 0.7250, w: 0.0956, h: 0.0213,
      page: 1,
    ),
    RudadField(
      id: 'risala_taqseem_2', label: 'Risala — distributed (other)',
      x: 0.0319, y: 0.7300, w: 0.0962, h: 0.0163,
      page: 1,
    ),
    RudadField(
      id: 'haftroza_hadaf', label: 'Haft-roza — target',
      x: 0.6392, y: 0.7450, w: 0.1140, h: 0.0313,
      page: 1,
    ),
    RudadField(
      id: 'haftroza_aae', label: 'Haft-roza — received',
      x: 0.4358, y: 0.7537, w: 0.1237, h: 0.0163,
      page: 1,
    ),
    RudadField(
      id: 'haftroza_taqseem', label: 'Haft-roza — distributed',
      x: 0.1443, y: 0.7537, w: 0.1856, h: 0.0163,
      page: 1,
    ),
    RudadField(
      id: 'haftroza_taqseem_2', label: 'Haft-roza — distributed (other)',
      x: 0.0419, y: 0.7550, w: 0.0912, h: 0.0163,
      page: 1,
    ),
    RudadField(
      id: 'shirkat_hadsoi', label: 'Shirkat — halqa',
      x: 0.6060, y: 0.7873, w: 0.1546, h: 0.0163,
      page: 1,
    ),
    RudadField(
      id: 'shirkat_zoni', label: 'Shirkat — zonal',
      x: 0.3323, y: 0.7854, w: 0.1753, h: 0.0163,
      page: 1,
    ),
    RudadField(
      id: 'shirkat_markazi', label: 'Shirkat — markazi',
      x: 0.0464, y: 0.7841, w: 0.1959, h: 0.0163,
      page: 1,
    ),
    RudadField(
      id: 'ashya_taqseem', label: 'Items for distribution',
      x: 0.0430, y: 0.8078, w: 0.7816, h: 0.0250,
      type: RudadFieldType.text,
      page: 1,
    ),
    RudadField(
      id: 'koi_aur_baat', label: 'Anything else',
      x: 0.0357, y: 0.8329, w: 0.8166, h: 0.0500,
      type: RudadFieldType.text,
      page: 1,
    ),
    RudadField(
      id: 'tabsara', label: 'Remarks',
      x: 0.0408, y: 0.8896, w: 0.8557, h: 0.0537,
      type: RudadFieldType.multiline,
      page: 1,
    ),
    RudadField(
      id: 'signature_date', label: 'Date',
      x: 0.1398, y: 0.9527, w: 0.2062, h: 0.0163,
      type: RudadFieldType.readonly,
      page: 1,
    ),
    RudadField(
      id: 'incharge_name', label: 'Nazim name',
      x: 0.5963, y: 0.9527, w: 0.2371, h: 0.0163,
      type: RudadFieldType.readonly,
      page: 1,
    ),
  ],
);

const rudadTemplates = <String, RudadTemplate>{
  'circle': circleTemplate,
  'pocket': pocketTemplate,
  // A Bazm summary is the pocket form, pre-filled by aggregating every pocket
  // report under it. Same boxes, same coordinates, different source of numbers.
  'bazm_summary': pocketTemplate,
  // The two-page yearly report at the top of the chain.
  'nazim': nazimTemplate,
};
