import '../core/money.dart';

/// Builds the Arabic notification text described in the product specification.
String buildExpenseWhatsAppMessage({
  required String expenseName,
  required int amountIqd,
  required String date,
  required String time,
  required String transactionId,
  String? notes,
}) {
  final noteText = (notes == null || notes.trim().isEmpty) ? '—' : notes.trim();
  return [
    'صرفيات الحجي',
    '',
    'تم تسجيل صرفية جديدة:',
    '',
    'نوع الصرف: $expenseName',
    '',
    'المبلغ: ${Money.plain(amountIqd)} دينار عراقي',
    '',
    'التاريخ: $date',
    '',
    'الوقت: $time',
    '',
    'رقم العملية: $transactionId',
    '',
    'الملاحظات: $noteText',
  ].join('\n');
}

/// Normalises an Iraqi mobile number to international digits (e.g. 07701234567 -> 9647701234567).
/// Returns null if the input contains no usable digits.
String? normalizeWhatsAppNumber(String input) {
  var digits = input.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return null;
  if (digits.startsWith('00')) digits = digits.substring(2);
  if (digits.startsWith('0')) digits = '964${digits.substring(1)}';
  return digits;
}

/// Daily summary text used by the dashboard's WhatsApp shortcut.
String buildDailySummaryMessage({
  required String restaurantName,
  required String dateLabel,
  required int expensesIqd,
  required int expenseCount,
  int? salesIqd,
}) {
  final lines = [
    'صرفيات الحجي - $restaurantName',
    'ملخص يوم: $dateLabel',
    '',
    'إجمالي الصرفيات: ${Money.plain(expensesIqd)} دينار عراقي',
    'عدد العمليات: $expenseCount',
  ];
  if (salesIqd != null) {
    lines
      ..add('المبيعات: ${Money.plain(salesIqd)} دينار عراقي')
      ..add(
        'الرصيد المتبقي التقديري: ${Money.plain(salesIqd - expensesIqd)} دينار عراقي',
      );
  }
  return lines.join('\n');
}
