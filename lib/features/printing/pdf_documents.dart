import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/baghdad_time.dart';
import '../../core/money.dart';
import '../../domain/entities.dart';
import '../../domain/expense_summary.dart';

/// Arabic-capable fonts for PDF output (the default PDF fonts cannot render Arabic).
class PdfFonts {
  PdfFonts._();
  static pw.ThemeData? _theme;

  static Future<pw.ThemeData> theme() async {
    if (_theme != null) return _theme!;
    final regular = pw.Font.ttf(
      await rootBundle.load('assets/fonts/Tajawal-Regular.ttf'),
    );
    final bold = pw.Font.ttf(
      await rootBundle.load('assets/fonts/Tajawal-Bold.ttf'),
    );
    _theme = pw.ThemeData.withFont(base: regular, bold: bold);
    return _theme!;
  }
}

final PdfColor _navy = PdfColor.fromHex('#0B1F3A');
final PdfColor _gold = PdfColor.fromHex('#C9A227');
final PdfColor _muted = PdfColor.fromHex('#6B7385');

/// Thermal-printer receipt (58 mm or 80 mm roll paper, selected in settings).
Future<Uint8List> buildReceiptPdf({
  required String restaurantName,
  required Expense expense,
  required int paperWidthMm,
}) async {
  final format = paperWidthMm == 58
      ? PdfPageFormat.roll57
      : PdfPageFormat.roll80;
  final doc = pw.Document(theme: await PdfFonts.theme());
  final created = expense.createdAt;

  pw.Widget row(String label, String value) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 3),
    child: pw.Row(
      children: [
        pw.Expanded(
          child: pw.Text(value, style: const pw.TextStyle(fontSize: 11)),
        ),
        pw.Text(label, style: pw.TextStyle(fontSize: 10, color: _muted)),
      ],
    ),
  );

  doc.addPage(
    pw.Page(
      pageFormat: format,
      build: (context) => pw.Directionality(
        textDirection: pw.TextDirection.rtl,
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Text(
              restaurantName,
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                fontSize: 16,
                fontWeight: pw.FontWeight.bold,
                color: _navy,
              ),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              'إيصال صرف',
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(fontSize: 11, color: _gold),
            ),
            pw.Divider(color: _gold),
            row('رقم الإيصال', expense.transactionId),
            row('الصرف', expense.title),
            row(
              'المبلغ',
              '${Money.plain(expense.amountIqd)} ${Money.currencyLabel}',
            ),
            row('التاريخ', BaghdadTime.displayDate(expense.businessDate)),
            row('الوقت', BaghdadTime.displayTime(created)),
            row('سجّله', expense.registeredByName ?? '—'),
            if (expense.notes != null) row('ملاحظات', expense.notes!),
            pw.Divider(color: _gold),
            pw.Text(
              'شكراً لكم',
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(fontSize: 10, color: _muted),
            ),
          ],
        ),
      ),
    ),
  );
  return doc.save();
}

/// A4 report for one period: summary cards, category breakdown and the transactions table.
Future<Uint8List> buildPeriodReportPdf({
  required String restaurantName,
  required String periodLabel,
  required ExpenseSummary summary,
  required List<Expense> expenses,
  int? salesIqd,
}) async {
  final doc = pw.Document(theme: await PdfFonts.theme());
  final active = expenses.where((e) => e.isActive).toList();
  final numberFormat = NumberFormat('#,##0', 'en_US');

  pw.Widget kpi(String label, String value) => pw.Expanded(
    child: pw.Container(
      padding: const pw.EdgeInsets.all(10),
      margin: const pw.EdgeInsets.symmetric(horizontal: 4),
      decoration: pw.BoxDecoration(
        borderRadius: pw.BorderRadius.circular(8),
        border: pw.Border.all(color: _gold, width: 0.8),
      ),
      child: pw.Column(
        children: [
          pw.Text(label, style: pw.TextStyle(fontSize: 10, color: _muted)),
          pw.SizedBox(height: 4),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 13,
              fontWeight: pw.FontWeight.bold,
              color: _navy,
            ),
          ),
        ],
      ),
    ),
  );

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      header: (context) => pw.Directionality(
        textDirection: pw.TextDirection.rtl,
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              restaurantName,
              style: pw.TextStyle(
                fontSize: 20,
                fontWeight: pw.FontWeight.bold,
                color: _navy,
              ),
            ),
            pw.Text(
              'تقرير الصرفيات - $periodLabel',
              style: pw.TextStyle(fontSize: 13, color: _gold),
            ),
            pw.Divider(color: _gold),
          ],
        ),
      ),
      footer: (context) => pw.Text(
        'صفحة ${context.pageNumber} من ${context.pagesCount}',
        style: pw.TextStyle(fontSize: 9, color: _muted),
      ),
      build: (context) => [
        pw.Directionality(
          textDirection: pw.TextDirection.rtl,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                children: [
                  kpi('إجمالي الصرفيات', Money.iqd(summary.totalIqd)),
                  kpi('عدد العمليات', '${summary.count}'),
                  kpi('المتوسط', Money.iqd(summary.averageIqd)),
                ],
              ),
              pw.SizedBox(height: 6),
              pw.Row(
                children: [
                  kpi(
                    'الأعلى',
                    summary.highest == null
                        ? '—'
                        : Money.iqd(summary.highest!.amountIqd),
                  ),
                  kpi(
                    'الأدنى',
                    summary.lowest == null
                        ? '—'
                        : Money.iqd(summary.lowest!.amountIqd),
                  ),
                  if (salesIqd != null)
                    kpi('المبيعات (تقديري)', Money.iqd(salesIqd))
                  else
                    kpi('المبيعات', 'غير مسجلة'),
                ],
              ),
              pw.SizedBox(height: 16),
              pw.Text(
                'توزيع الفئات',
                style: pw.TextStyle(
                  fontSize: 14,
                  fontWeight: pw.FontWeight.bold,
                  color: _navy,
                ),
              ),
              pw.SizedBox(height: 6),
              pw.TableHelper.fromTextArray(
                headers: const ['الفئة', 'العدد', 'المبلغ', 'النسبة'],
                data: summary.breakdown
                    .map(
                      (b) => [
                        b.name,
                        '${b.count}',
                        Money.plain(b.totalIqd),
                        Money.percent(b.ratio),
                      ],
                    )
                    .toList(),
                headerStyle: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white,
                  fontSize: 10,
                ),
                headerDecoration: pw.BoxDecoration(color: _navy),
                cellStyle: const pw.TextStyle(fontSize: 10),
                cellAlignment: pw.Alignment.centerRight,
                headerAlignment: pw.Alignment.centerRight,
              ),
              pw.SizedBox(height: 18),
              pw.Text(
                'تفاصيل العمليات',
                style: pw.TextStyle(
                  fontSize: 14,
                  fontWeight: pw.FontWeight.bold,
                  color: _navy,
                ),
              ),
              pw.SizedBox(height: 6),
              pw.TableHelper.fromTextArray(
                headers: const [
                  'رقم العملية',
                  'التاريخ',
                  'الوقت',
                  'الصرف',
                  'المبلغ',
                  'سجّله',
                ],
                data: active
                    .map(
                      (e) => [
                        e.transactionId,
                        BaghdadTime.displayDate(e.businessDate),
                        BaghdadTime.displayTime(e.createdAt),
                        e.title,
                        numberFormat.format(e.amountIqd),
                        e.registeredByName ?? '—',
                      ],
                    )
                    .toList(),
                headerStyle: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white,
                  fontSize: 9,
                ),
                headerDecoration: pw.BoxDecoration(color: _navy),
                cellStyle: const pw.TextStyle(fontSize: 9),
                cellAlignment: pw.Alignment.centerRight,
                headerAlignment: pw.Alignment.centerRight,
              ),
            ],
          ),
        ),
      ],
    ),
  );
  return doc.save();
}

Future<void> printPdfBytes(
  Future<Uint8List> Function() build, {
  required String name,
}) async {
  await Printing.layoutPdf(onLayout: (_) => build(), name: name);
}
