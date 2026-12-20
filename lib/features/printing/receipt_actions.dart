import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_settings.dart';
import '../../core/baghdad_time.dart';
import '../../domain/entities.dart';
import '../../domain/whatsapp_message.dart';
import '../../shared/share_helpers.dart';
import 'pdf_documents.dart';

/// Opens the Android print dialog with the receipt. Printing is optional:
/// the caller never treats a print failure as a failed registration.
Future<void> printExpenseReceipt(WidgetRef ref, Expense expense) async {
  final restaurant = await ref.read(restaurantNameProvider.future);
  final paperMm = ref.read(receiptPaperProvider);
  await printPdfBytes(
    () => buildReceiptPdf(
      restaurantName: restaurant,
      expense: expense,
      paperWidthMm: paperMm,
    ),
    name: expense.transactionId,
  );
}

Future<WhatsAppOutcome> shareExpenseWhatsApp(
  WidgetRef ref,
  Expense expense,
) async {
  final number = await ref.read(whatsappNumberProvider.future);
  final message = buildExpenseWhatsAppMessage(
    expenseName: expense.title,
    amountIqd: expense.amountIqd,
    date: BaghdadTime.displayDate(expense.businessDate),
    time: BaghdadTime.displayTime(expense.createdAt),
    transactionId: expense.transactionId,
    notes: expense.notes,
  );
  return sendWhatsAppMessage(message: message, rawNumber: number);
}
