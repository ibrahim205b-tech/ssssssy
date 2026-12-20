import 'package:flutter_test/flutter_test.dart';
import 'package:alhajji_expenses/domain/whatsapp_message.dart';

void main() {
  test('expense message contains every required Arabic field', () {
    final text = buildExpenseWhatsAppMessage(
      expenseName: 'غاز',
      amountIqd: 45000,
      date: '2026/12/20',
      time: '14:05',
      transactionId: 'HJ-20261220-ABCD',
      notes: 'أسطوانتان',
    );
    expect(text, contains('صرفيات الحجي'));
    expect(text, contains('تم تسجيل صرفية جديدة:'));
    expect(text, contains('نوع الصرف: غاز'));
    expect(text, contains('المبلغ: 45,000 دينار عراقي'));
    expect(text, contains('التاريخ: 2026/12/20'));
    expect(text, contains('الوقت: 14:05'));
    expect(text, contains('رقم العملية: HJ-20261220-ABCD'));
    expect(text, contains('الملاحظات: أسطوانتان'));
  });

  test('empty notes are shown as a dash', () {
    final text = buildExpenseWhatsAppMessage(
      expenseName: 'لحم',
      amountIqd: 1000,
      date: 'd',
      time: 't',
      transactionId: 'id',
      notes: '   ',
    );
    expect(text, contains('الملاحظات: —'));
  });

  test('normalises Iraqi mobile numbers to international form', () {
    expect(normalizeWhatsAppNumber('07701234567'), '9647701234567');
    expect(normalizeWhatsAppNumber('+964 770 123 4567'), '9647701234567');
    expect(normalizeWhatsAppNumber('00964770 123 4567'), '9647701234567');
    expect(normalizeWhatsAppNumber('  '), isNull);
  });

  test(
    'daily summary includes sales and estimated balance when sales exist',
    () {
      final text = buildDailySummaryMessage(
        restaurantName: 'مطعم الحجي',
        dateLabel: '2026/12/20',
        expensesIqd: 200000,
        expenseCount: 4,
        salesIqd: 750000,
      );
      expect(text, contains('الرصيد المتبقي التقديري: 550,000 دينار عراقي'));
    },
  );
}
