import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../domain/whatsapp_message.dart';
import 'widgets.dart';

enum WhatsAppOutcome { opened, sharedInstead, failed }

/// Opens WhatsApp with [message] addressed to [rawNumber]. Falls back to the
/// system share sheet when WhatsApp cannot be opened (not installed, or no number configured).
/// Never throws: the caller's registration flow must not depend on this result.
Future<WhatsAppOutcome> sendWhatsAppMessage({
  required String message,
  required String? rawNumber,
}) async {
  final number = rawNumber == null ? null : normalizeWhatsAppNumber(rawNumber);
  if (number != null) {
    try {
      final uri = Uri.parse(
        'https://wa.me/$number?text=${Uri.encodeComponent(message)}',
      );
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (opened) return WhatsAppOutcome.opened;
    } catch (_) {
      // fall through to the share sheet
    }
  }
  try {
    await SharePlus.instance.share(ShareParams(text: message));
    return WhatsAppOutcome.sharedInstead;
  } catch (_) {
    return WhatsAppOutcome.failed;
  }
}

void reportWhatsAppOutcome(BuildContext context, WhatsAppOutcome outcome) {
  switch (outcome) {
    case WhatsAppOutcome.opened:
      showSnack(context, 'تم فتح واتساب لإرسال الرسالة');
    case WhatsAppOutcome.sharedInstead:
      showSnack(context, 'تعذر فتح واتساب المحدد، تم فتح قائمة المشاركة');
    case WhatsAppOutcome.failed:
      showSnack(
        context,
        'تعذرت المشاركة. يمكنك المحاولة مرة أخرى',
        error: true,
      );
  }
}
