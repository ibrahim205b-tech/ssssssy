import 'package:intl/intl.dart';

/// Iraqi Dinar (IQD) amounts are stored and handled as whole-dinar integers.
class Money {
  Money._();

  static const String currencyLabel = 'د.ع';
  static const int maxAmountIqd = 1000000000; // sanity ceiling: 1 billion IQD

  static final NumberFormat _grouped = NumberFormat('#,##0', 'en_US');

  /// "12,500 د.ع"
  static String iqd(int amount) => '${_grouped.format(amount)} $currencyLabel';

  /// "12,500" (no currency suffix)
  static String plain(int amount) => _grouped.format(amount);

  /// Parses user input. Accepts Western and Arabic-Indic digits and ignores separators.
  /// Returns null when no digits are present.
  static int? parse(String input) {
    final buffer = StringBuffer();
    for (final rune in input.runes) {
      final ch = String.fromCharCode(rune);
      final arabicIndex = '٠١٢٣٤٥٦٧٨٩'.indexOf(ch);
      if (arabicIndex >= 0) {
        buffer.write(arabicIndex);
      } else if (rune >= 0x30 && rune <= 0x39) {
        buffer.write(ch);
      }
    }
    if (buffer.isEmpty) return null;
    return int.tryParse(buffer.toString());
  }

  /// Ratio (0..n) to a percentage string such as "34.5%".
  static String percent(double ratio) => '${(ratio * 100).toStringAsFixed(1)}%';
}
