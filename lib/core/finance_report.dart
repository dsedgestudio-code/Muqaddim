import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:csv/csv.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import 'csv_export.dart';
import 'money.dart';

/// The monthly financial report, in both formats.
///
/// PDF for the permanent record that goes to the Nazim, CSV for anyone who
/// wants to check the arithmetic in a spreadsheet. Both are built from ONE
/// [MonthlyReport] so the two can never disagree about a figure — which is the
/// whole reason they are not two separate builders.
///
/// ⚠️ FILED AS WELL AS SHARED, SINCE `106`. Closing a month uploads both
/// formats to the private `finance-reports` bucket and records their paths on
/// `month_closes`, so the Nazim reads the statement in the app instead of
/// waiting for somebody to forward it. The share sheet stays — it is still how
/// a copy leaves the organisation.

/// Everything one month's report says, gathered before either format is built.
class MonthlyReport {
  final String areaName;
  final int year;
  final int month;
  final String monthName;
  final String financeName;

  final double openingBalance;

  final double aanat;
  final Map<String, double> aanatByCircle;
  final double fund;
  final double zaatiRufaqa;
  final double zaatiKarkunan;
  final double zakatReceived;
  final Map<String, double> specialCauses;

  final Map<String, double> expensesByCategory;
  final double zakatSubmitted;
  final double markaz;

  const MonthlyReport({
    required this.areaName,
    required this.year,
    required this.month,
    required this.monthName,
    required this.financeName,
    required this.openingBalance,
    required this.aanat,
    this.aanatByCircle = const {},
    required this.fund,
    required this.zaatiRufaqa,
    required this.zaatiKarkunan,
    required this.zakatReceived,
    this.specialCauses = const {},
    this.expensesByCategory = const {},
    required this.zakatSubmitted,
    required this.markaz,
    this.zakatReceivedAllTime = 0,
    this.zakatSubmittedAllTime = 0,
  });

  /// Zakat received and sent on since records began, for the outstanding line.
  ///
  /// Cumulative rather than this month's, because the obligation does not reset
  /// at a month or a year boundary: Zakat taken in December and passed on in
  /// January is one debt settled, not a debt in one period and a payment in
  /// another.
  final double zakatReceivedAllTime;
  final double zakatSubmittedAllTime;

  double get zaatiAanat => zaatiRufaqa + zaatiKarkunan;

  /// ⚠️ THREE THINGS ARE OUTSIDE THESE TOTALS, AND ALL FOR ONE REASON:
  /// **money that passes through the branch's hands was never the branch's.**
  ///
  ///  * **Special causes** — raised for a named cause and held for it.
  ///  * **Zakat** — held on trust until it reaches Markaz.
  ///  * **Markaz** — owed onward to the centre rather than spent here.
  ///
  /// Each gets its own section below, with its own figures. Counting any of
  /// them made the closing balance read as money the branch could actually
  /// spend, which it is not — and for Zakat held across a month boundary the
  /// overstatement was exactly the amount being held for somebody else.
  ///
  /// ⚠️ THE DATABASE STILL COUNTS ZAKAT AND MARKAZ. `finance_monthly_summary`
  /// puts both inside `total_inflow`/`total_outflow` (`99e` §342-344) and is
  /// deliberately left that way, so the netting lives in Dart — here, and in
  /// `finance_provider.dart`. The two must agree; `finance_report_test.dart`
  /// is what holds them together.
  double get totalInflow => aanat + fund + zaatiAanat;

  double get generalExpenses =>
      expensesByCategory.values.fold<double>(0, (t, v) => t + v);

  double get totalOutflow => generalExpenses;

  double get closingBalance => openingBalance + totalInflow - totalOutflow;

  double get causesTotal =>
      specialCauses.values.fold<double>(0, (t, v) => t + v);

  /// Still held on trust, across every year on record. Never negative for
  /// display: sending on more than was received means branch money went to
  /// Markaz as Zakat, which [zakatOverSent] reports instead of showing a debt
  /// that does not exist.
  double get zakatOutstanding {
    final held = zakatReceivedAllTime - zakatSubmittedAllTime;
    return held < 0 ? 0 : held;
  }

  double get zakatOverSent {
    final over = zakatSubmittedAllTime - zakatReceivedAllTime;
    return over < 0 ? 0 : over;
  }

  /// Whether every rupee of Zakat ever received has reached Markaz.
  bool get zakatFullyPassedOn => zakatOutstanding == 0;
}

/// Rows for the CSV form of the report. Header-and-data in one literal so the
/// labels cannot drift from the figures.
List<List<Object?>> reportCsvRows(MonthlyReport r) => [
      ['MONTHLY FINANCIAL REPORT', ''],
      ['${r.areaName} — ${r.monthName} ${r.year}', ''],
      ['', ''],
      ['OPENING BALANCE', r.openingBalance],
      ['', ''],
      ['INFLOW', ''],
      ['  Aanat', r.aanat],
      for (final e in r.aanatByCircle.entries) ['    ${e.key}', e.value],
      ['  Fund', r.fund],
      ['  Zaati Aanat', r.zaatiAanat],
      ['    Rufaqa', r.zaatiRufaqa],
      ['    Karkunan', r.zaatiKarkunan],
      ['  Zakat Received', r.zakatReceived],
      ['TOTAL INFLOW', r.totalInflow],
      ['', ''],
      ['OUTFLOW', ''],
      for (final e in r.expensesByCategory.entries) ['  ${e.key}', e.value],
      ['TOTAL OUTFLOW', r.totalOutflow],
      ['', ''],
      ['CLOSING BALANCE', r.closingBalance],

      // ── Held, not owned ──────────────────────────────────────────────────
      // Three sections, all outside the balance above, each stating its own
      // arithmetic so a reader can check it without doing subtraction in their
      // head.
      ['', ''],
      ['ZAKAT (held on trust — not part of the balance above)', ''],
      ['  Received this month', r.zakatReceived],
      ['  Sent to Markaz this month', r.zakatSubmitted],
      ['  Received to date', r.zakatReceivedAllTime],
      ['  Sent to Markaz to date', r.zakatSubmittedAllTime],
      if (r.zakatOverSent > 0)
        ['  Sent beyond what was received', r.zakatOverSent]
      else
        ['  STILL TO SEND', r.zakatOutstanding],
      [
        r.zakatFullyPassedOn
            ? '  All Zakat received has reached Markaz.'
            : '  Zakat is still being held and has not all reached Markaz.',
        ''
      ],
      ['', ''],
      ['MARKAZ (owed onward — not part of the balance above)', ''],
      ['  Submitted this month', r.markaz],
      if (r.specialCauses.isNotEmpty) ...[
        ['', ''],
        ['SPECIAL CAUSES (held separately, not in the balance)', ''],
        for (final e in r.specialCauses.entries) ['  ${e.key}', e.value],
        ['Total held', r.causesTotal],
      ],
      ['', ''],
      ['Generated', csvDate(DateTime.now())],
      ['Finance', r.financeName],
    ];

/// Build both files and hand them to the share sheet together.
///
/// One share, two attachments — the Nazim gets the readable document and the
/// checkable one in the same message, rather than two notifications a minute
/// apart with no obvious link between them.
/// ⚠️ NO `dart:io`, AND THAT IS THE POINT.
///
/// This wrote both files to `getTemporaryDirectory()` and shared their paths.
/// `dart:io`'s `File` is a STUB on web: it compiles, so nothing warns, and it
/// throws the moment somebody taps the button — which is the same trap that
/// broke every upload in the app once already.
///
/// `XFile.fromData` carries the bytes instead of a path. On mobile share_plus
/// spools them to a temp file itself, so Android and iOS behave exactly as
/// before; on web the bytes go to the browser rather than to a filesystem
/// that is not there.
///
/// `buildReportPdf` already returned bytes. Only the writing needed removing.
Future<void> shareMonthlyReport(MonthlyReport r) async {
  final stem = 'muqaddim-${r.year}-${r.month.toString().padLeft(2, '0')}';

  // BOM so Excel reads UTF-8 as UTF-8 — the same reason the other exports use
  // it, and this one carries circle and cause names.
  final csvBytes =
      Uint8List.fromList(utf8.encode('\u{FEFF}${_toCsv(reportCsvRows(r))}'));
  // `doc.save()` already returns a `Uint8List`, so the old
  // `Uint8List.fromList(...)` wrapper copied the whole PDF in memory for
  // nothing — on the phones least able to spare it.
  final pdfBytes = await buildReportPdf(r);

  await Share.shareXFiles(
    [
      XFile.fromData(pdfBytes,
          name: '$stem.pdf', mimeType: 'application/pdf'),
      XFile.fromData(csvBytes, name: '$stem.csv', mimeType: 'text/csv'),
    ],
    text: '${r.areaName} — financial report for ${r.monthName} ${r.year}',
  );
}

/// The report's CSV body, shared by the share sheet and the filed statement.
///
/// Public because `106` uploads the same text it shares — two builders for one
/// document is how the filed copy and the sent copy start disagreeing.
String reportCsvText(MonthlyReport r) => _toCsv(reportCsvRows(r));

/// ⚠️ NUMBERS GO IN AS NUMBERS. THIS FILE USED TO STRINGIFY THEM.
///
/// The old writer ran every value through `amountOnly()` first and quoted the
/// result, so a figure reached the spreadsheet as the TEXT `"61,985"`. Nothing
/// could sum a column, sort by amount, or chart it — which is the entire stated
/// purpose of the CSV half of this report (see the header).
///
/// `package:csv` is already a dependency and `csv_export.dart` already uses it
/// correctly. Two writers for one format is how one of them ends up wrong.
String _toCsv(List<List<Object?>> rows) =>
    const ListToCsvConverter(eol: '\r\n').convert(rows);

/// The four embedded fonts, parsed once per app run.
///
/// ⚠️ THESE WERE RE-READ AND RE-PARSED ON EVERY REPORT BUILD — roughly 1–2 MB
/// of TTF through `rootBundle.load` plus `Font.ttf` each time somebody pressed
/// Generate, on the cheapest Android this app targets. They never change, so
/// holding them costs one copy and saves the whole parse.
(pw.Font, pw.Font, pw.Font, pw.Font)? _cachedFonts;

Future<(pw.Font, pw.Font, pw.Font, pw.Font)> _fonts() async {
  final cached = _cachedFonts;
  if (cached != null) return cached;

  final loaded = (
    pw.Font.ttf(await rootBundle.load('assets/fonts/Poppins-Regular.ttf')),
    pw.Font.ttf(await rootBundle.load('assets/fonts/Poppins-SemiBold.ttf')),
    pw.Font.ttf(
        await rootBundle.load('assets/fonts/NotoNaskhArabic-Regular.ttf')),
    pw.Font.ttf(await rootBundle.load('assets/fonts/NotoNaskhArabic-Bold.ttf')),
  );
  return _cachedFonts = loaded;
}

/// Parse the report fonts now, so the first Generate does not — S1.1.
///
/// Called from the splash, inside a window the user is already waiting through.
/// ⚠️ SWALLOWS ITS OWN FAILURE ON PURPOSE. This is an optimisation, not a
/// dependency: if the bundle is not ready or a file is missing, `_fonts()` will
/// try again on demand exactly as it did before. Letting it throw here would
/// take down the splash — and with it the app — over a warm-up.
Future<void> warmReportFonts() async {
  try {
    await _fonts();
  } catch (_) {
    // Deliberately silent. The report path handles this itself.
  }
}

/// The PDF, laid out to match the template the org already reads.
Future<Uint8List> buildReportPdf(MonthlyReport r) async {
  final doc = pw.Document();

  // Poppins is already bundled for the app; using it here keeps the document
  // recognisably Muqaddim's rather than defaulting to Helvetica.
  //
  // NotoNaskhArabic is loaded as a fallback: Poppins lacks Urdu glyphs, so
  // without this any Urdu circle name, cause name, or label would render as
  // missing-glyph boxes. The `fontFallback` list is tried left-to-right per
  // glyph, so Latin text still comes from Poppins and only Arabic/Urdu code
  // points fall through to Noto.
  final (regular, bold, urduRegular, urduBold) = await _fonts();

  final theme = pw.ThemeData.withFont(
    base: regular,
    bold: bold,
    fontFallback: [urduRegular, urduBold],
  );

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      theme: theme,
      margin: const pw.EdgeInsets.all(36),
      build: (context) => [
        pw.Text('MONTHLY FINANCIAL REPORT',
            style: pw.TextStyle(font: bold, fontSize: 16)),
        pw.SizedBox(height: 4),
        pw.Text('${r.areaName} — ${r.monthName} ${r.year}',
            style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700)),
        pw.Divider(height: 24),

        _pdfLine('OPENING BALANCE', r.openingBalance, bold: bold, strong: true),
        pw.SizedBox(height: 16),

        _pdfHeading('INFLOW', bold),
        _pdfLine('Aanat', r.aanat),
        for (final e in r.aanatByCircle.entries)
          _pdfLine(e.key, e.value, indent: 2, muted: true),
        _pdfLine('Fund', r.fund),
        _pdfLine('Zaati Aanat', r.zaatiAanat),
        _pdfLine('Rufaqa', r.zaatiRufaqa, indent: 2, muted: true),
        _pdfLine('Karkunan', r.zaatiKarkunan, indent: 2, muted: true),
        _pdfLine('Zakat Received', r.zakatReceived),
        pw.Divider(height: 12),
        _pdfLine('TOTAL INFLOW', r.totalInflow, bold: bold, strong: true),
        pw.SizedBox(height: 16),

        _pdfHeading('OUTFLOW', bold),
        if (r.expensesByCategory.isEmpty)
          _pdfLine('No expenses recorded', 0, muted: true)
        else
          for (final e in r.expensesByCategory.entries)
            _pdfLine(e.key, e.value),
        pw.Divider(height: 12),
        _pdfLine('TOTAL OUTFLOW', r.totalOutflow, bold: bold, strong: true),
        pw.SizedBox(height: 20),

        pw.Container(
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(
            color: PdfColors.grey100,
            borderRadius: pw.BorderRadius.circular(4),
          ),
          child: _pdfLine('CLOSING BALANCE', r.closingBalance,
              bold: bold, strong: true),
        ),

        // ── ZAKAT ────────────────────────────────────────────────────────
        // Its own block, below the closing balance and visibly outside it. The
        // month's movement first, then the running obligation, then the one
        // sentence that answers the question the section exists for.
        pw.SizedBox(height: 20),
        _pdfHeading('ZAKAT', bold),
        pw.Text(
          'Held on trust until it reaches Markaz. Not part of the balance '
          'above.',
          style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
        ),
        pw.SizedBox(height: 6),
        _pdfLine('Received this month', r.zakatReceived),
        _pdfLine('Sent to Markaz this month', r.zakatSubmitted),
        _pdfLine('Received to date', r.zakatReceivedAllTime,
            indent: 1, muted: true),
        _pdfLine('Sent to Markaz to date', r.zakatSubmittedAllTime,
            indent: 1, muted: true),
        pw.Divider(height: 12),
        if (r.zakatOverSent > 0)
          _pdfLine('Sent beyond what was received', r.zakatOverSent,
              bold: bold, strong: true)
        else
          _pdfLine('STILL TO SEND', r.zakatOutstanding,
              bold: bold, strong: true),
        pw.SizedBox(height: 4),
        pw.Text(
          r.zakatFullyPassedOn
              ? 'All Zakat received has reached Markaz.'
              : 'Zakat is still being held and has not all reached Markaz.',
          style: pw.TextStyle(
            fontSize: 9,
            color: r.zakatFullyPassedOn ? PdfColors.grey700 : PdfColors.red800,
          ),
        ),

        // ── MARKAZ ───────────────────────────────────────────────────────
        pw.SizedBox(height: 20),
        _pdfHeading('MARKAZ', bold),
        pw.Text(
          'Owed onward to the centre. Not part of the balance above.',
          style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
        ),
        pw.SizedBox(height: 6),
        _pdfLine('Submitted this month', r.markaz),

        if (r.specialCauses.isNotEmpty) ...[
          pw.SizedBox(height: 20),
          _pdfHeading('SPECIAL CAUSES', bold),
          pw.Text(
            'Held on behalf of their cause. Not part of the balance above.',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 6),
          for (final e in r.specialCauses.entries) _pdfLine(e.key, e.value),
          _pdfLine('Total held', r.causesTotal, bold: bold, strong: true),
        ],

        pw.SizedBox(height: 28),
        pw.Text(
          'Generated ${DateTime.now().day}/${DateTime.now().month}/'
          '${DateTime.now().year}   ·   Finance: ${r.financeName}',
          style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
        ),
      ],
    ),
  );

  return doc.save();
}

pw.Widget _pdfHeading(String text, pw.Font bold) => pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 6),
      child: pw.Text(text, style: pw.TextStyle(font: bold, fontSize: 11)),
    );

pw.Widget _pdfLine(
  String label,
  double amount, {
  int indent = 0,
  bool muted = false,
  bool strong = false,
  pw.Font? bold,
}) {
  final style = pw.TextStyle(
    font: strong ? bold : null,
    fontSize: muted ? 9 : 10,
    color: muted ? PdfColors.grey700 : PdfColors.black,
  );

  return pw.Padding(
    padding: pw.EdgeInsets.only(left: indent * 12.0, bottom: 3),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(label, style: style),
        pw.Text(pkr(amount), style: style),
      ],
    ),
  );
}
