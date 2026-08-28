import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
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
/// ⚠️ NOT UPLOADED ANYWHERE. `month_closes.report_pdf_url` and
/// `report_csv_url` stay null: there is no Supabase Storage bucket configured
/// for this project, and inventing one during a month-close flow is not the
/// place to decide retention policy. The files go to the share sheet, which is
/// how the org already moves documents. Wire the URLs when a bucket exists.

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
  });

  double get zaatiAanat => zaatiRufaqa + zaatiKarkunan;

  /// Special causes are NOT in the total. They are held for their cause and are
  /// not the branch's money — the same rule the dashboard and the carry-forward
  /// follow. They appear on the report for visibility only.
  double get totalInflow => aanat + fund + zaatiAanat + zakatReceived;

  double get generalExpenses =>
      expensesByCategory.values.fold<double>(0, (t, v) => t + v);

  double get totalOutflow => generalExpenses + zakatSubmitted + markaz;

  double get closingBalance => openingBalance + totalInflow - totalOutflow;

  double get causesTotal =>
      specialCauses.values.fold<double>(0, (t, v) => t + v);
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
      ['TOTAL GENERAL EXPENSES', r.generalExpenses],
      ['  Zakat Submitted to Markaz', r.zakatSubmitted],
      ['  Markaz Submission', r.markaz],
      ['TOTAL OUTFLOW', r.totalOutflow],
      ['', ''],
      ['CLOSING BALANCE', r.closingBalance],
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
Future<void> shareMonthlyReport(MonthlyReport r) async {
  final dir = await getTemporaryDirectory();
  final stem = 'muqaddim-${r.year}-${r.month.toString().padLeft(2, '0')}';

  final csvFile = File('${dir.path}/$stem.csv');
  // BOM so Excel reads UTF-8 as UTF-8 — the same reason the other exports use
  // it, and this one carries circle and cause names.
  await csvFile.writeAsString('﻿${_toCsv(reportCsvRows(r))}');

  final pdfFile = File('${dir.path}/$stem.pdf');
  await pdfFile.writeAsBytes(await buildReportPdf(r));

  await Share.shareXFiles(
    [
      XFile(pdfFile.path, mimeType: 'application/pdf'),
      XFile(csvFile.path, mimeType: 'text/csv'),
    ],
    text: '${r.areaName} — financial report for ${r.monthName} ${r.year}',
  );
}

String _toCsv(List<List<Object?>> rows) => rows
    .map((r) => r.map(_cell).join(','))
    .join('\r\n');

String _cell(Object? v) {
  final s = v is num ? amountOnly(v) : (v?.toString() ?? '');
  // Amounts are grouped with commas, so every cell needs quoting.
  return '"${s.replaceAll('"', '""')}"';
}

/// The PDF, laid out to match the template the org already reads.
Future<List<int>> buildReportPdf(MonthlyReport r) async {
  final doc = pw.Document();

  // Poppins is already bundled for the app; using it here keeps the document
  // recognisably Muqaddim's rather than defaulting to Helvetica.
  //
  // NotoNaskhArabic is loaded as a fallback: Poppins lacks Urdu glyphs, so
  // without this any Urdu circle name, cause name, or label would render as
  // missing-glyph boxes. The `fontFallback` list is tried left-to-right per
  // glyph, so Latin text still comes from Poppins and only Arabic/Urdu code
  // points fall through to Noto.
  final regular = pw.Font.ttf(
      await rootBundle.load('assets/fonts/Poppins-Regular.ttf'));
  final bold = pw.Font.ttf(
      await rootBundle.load('assets/fonts/Poppins-SemiBold.ttf'));
  final urduRegular = pw.Font.ttf(
      await rootBundle.load('assets/fonts/NotoNaskhArabic-Regular.ttf'));
  final urduBold = pw.Font.ttf(
      await rootBundle.load('assets/fonts/NotoNaskhArabic-Bold.ttf'));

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
        _pdfLine('TOTAL GENERAL EXPENSES', r.generalExpenses,
            bold: bold, strong: true),
        _pdfLine('Zakat Submitted to Markaz', r.zakatSubmitted),
        _pdfLine('Markaz Submission', r.markaz),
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
