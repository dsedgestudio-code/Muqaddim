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
/// Nazim → More → Rudad calibration. Pinch to zoom, tap a box, nudge it, then
/// "Copy Dart" and paste over the `fields:` list below.
///
/// ⚠️ This note used to say the tool "has since been removed" and pointed at
/// git history to find it. There is no git repository here, so it was simply
/// gone — and a survey instrument you cannot re-run is a survey you cannot
/// correct. It is now a permanent screen:
/// `lib/features/rudad/rudad_calibration_screen.dart`.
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

  const RudadField({
    required this.id,
    required this.label,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    this.type = RudadFieldType.number,
    this.options = const [],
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
      );

  bool get isEditable =>
      type != RudadFieldType.readonly && type != RudadFieldType.computed;

  /// Counts towards the completeness percentage. Readonly and computed fields
  /// are excluded — the app fills those, so including them would inflate the
  /// figure with work nobody did.
  bool get countsForProgress => type == RudadFieldType.number;
}

/// A form scan and the fields laid over it.
class RudadTemplate {
  final String key; // 'circle' | 'pocket'
  final String asset;

  /// Width / height of the scan. Fixes the canvas aspect so fractional
  /// coordinates land in the right place regardless of the widget's box.
  final double aspectRatio;

  final List<RudadField> fields;

  const RudadTemplate({
    required this.key,
    required this.asset,
    required this.aspectRatio,
    required this.fields,
  });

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
  asset: 'assets/rudad/circle_rudad.jpeg',
  aspectRatio: 1050 / 1500,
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
  // To re-survey: Nazim → More → Rudad calibration → Copy Dart, then paste
  // over this list.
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
  asset: 'assets/rudad/pocket_rudad.jpeg',
  aspectRatio: 1484 / 1046,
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
const rudadTemplates = <String, RudadTemplate>{
  'circle': circleTemplate,
  'pocket': pocketTemplate,
  // A Bazm summary is the pocket form, pre-filled by aggregating every pocket
  // report under it. Same boxes, same coordinates, different source of numbers.
  'bazm_summary': pocketTemplate,
};
