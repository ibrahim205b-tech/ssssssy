import 'package:intl/intl.dart';

/// Iraq does not observe daylight saving time, so UTC+03:00 is a fixed offset.
///
/// Timestamps are stored as UTC milliseconds. Business dates ("YYYY-MM-DD")
/// are derived from the Baghdad wall clock so a late-night expense belongs to
/// the correct trading day.
class BaghdadTime {
  BaghdadTime._();

  static const Duration offset = Duration(hours: 3);

  /// Returns a DateTime whose *fields* are the Baghdad wall-clock values.
  /// (The returned object is flagged UTC purely to avoid host-zone shifts.)
  static DateTime wall(DateTime utc) => utc.toUtc().add(offset);

  static String businessDateOf(DateTime utc) => keyOf(wall(utc));

  static String keyOf(DateTime wallClock) {
    final y = wallClock.year.toString().padLeft(4, '0');
    final m = wallClock.month.toString().padLeft(2, '0');
    final d = wallClock.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static DateTime fromKey(String key) {
    final parts = key.split('-');
    return DateTime.utc(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
  }

  static String shiftKey(String key, int days) {
    final base = fromKey(key);
    return keyOf(DateTime.utc(base.year, base.month, base.day + days));
  }

  static String todayKey([DateTime? nowUtc]) =>
      businessDateOf(nowUtc ?? DateTime.now().toUtc());

  static String displayDate(String key) =>
      DateFormat('yyyy/MM/dd').format(fromKey(key));

  static String displayTime(DateTime utc) =>
      DateFormat('HH:mm').format(wall(utc));

  static String displayDateTime(DateTime utc) =>
      '${DateFormat('yyyy/MM/dd').format(wall(utc))}  ${displayTime(utc)}';

  /// Inclusive list of keys from [from] to [to].
  static List<String> rangeKeys(String from, String to) {
    final keys = <String>[];
    var current = from;
    while (current.compareTo(to) <= 0) {
      keys.add(current);
      current = shiftKey(current, 1);
    }
    return keys;
  }
}
