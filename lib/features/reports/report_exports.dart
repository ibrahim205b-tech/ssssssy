import 'dart:io';

import 'package:csv/csv.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/app_settings.dart';
import '../../core/baghdad_time.dart';
import '../../domain/entities.dart';
import '../../domain/expense_summary.dart';
import '../../shared/widgets.dart';
import '../printing/pdf_documents.dart';

/// Builds a UTF-8 CSV with a byte-order mark so Excel displays Arabic correctly.
String buildExpensesCsv(List<Expense> expenses) {
  final rows = <List<dynamic>>[
    [
      'رقم العملية',
      'تاريخ اليوم',
      'الوقت',
      'الصرف',
      'الفئة',
      'المبلغ (د.ع)',
      'سجّله',
      'ملاحظات',
      'الحالة',
      'سبب الإلغاء',
    ],
    ...expenses.map(
      (e) => [
        e.transactionId,
        e.businessDate,
        BaghdadTime.displayTime(e.createdAt),
        e.title,
        e.categoryName ?? '',
        e.amountIqd,
        e.registeredByName ?? '',
        e.notes ?? '',
        e.isActive ? 'فعالة' : 'ملغاة',
        e.cancelReason ?? '',
      ],
    ),
  ];
  return '\uFEFF${const CsvEncoder().convert(rows)}';
}

Future<void> shareTextFile({
  required String fileName,
  required String content,
  required String mimeType,
}) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/$fileName');
  await file.writeAsString(content);
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: mimeType)],
      subject: fileName,
    ),
  );
}

Future<void> shareBytesFile({
  required String fileName,
  required List<int> bytes,
  required String mimeType,
}) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/$fileName');
  await file.writeAsBytes(bytes);
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: mimeType)],
      subject: fileName,
    ),
  );
}

Future<void> printPeriodReport(
  WidgetRef ref, {
  required String periodLabel,
  required List<Expense> expenses,
  int? salesIqd,
}) async {
  final restaurant = await ref.read(restaurantNameProvider.future);
  final summary = ExpenseSummary.from(expenses);
  await printPdfBytes(
    () => buildPeriodReportPdf(
      restaurantName: restaurant,
      periodLabel: periodLabel,
      summary: summary,
      expenses: expenses,
      salesIqd: salesIqd,
    ),
    name: 'تقرير الصرفيات - $periodLabel',
  );
}

String fileStamp() => DateFormat('yyyyMMdd_HHmm').format(DateTime.now());

/// Shows a generic error snack for any export failure.
void showExportError(BuildContext context, Object error) {
  showSnack(context, 'تعذر إنشاء الملف: $error', error: true);
}
