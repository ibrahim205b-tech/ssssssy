import 'dart:math';

import 'baghdad_time.dart';

/// Human-readable unique transaction identifiers, e.g. "HJ-20261220-7K3Q".
/// Uniqueness is enforced by a UNIQUE index in the database; the repository retries on collision.
class TransactionId {
  TransactionId._();

  // Excludes visually ambiguous characters (0/O, 1/I).
  static const String _alphabet = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';
  static final Random _random = Random.secure();

  static String generate(DateTime nowUtc) {
    final stamp = BaghdadTime.businessDateOf(nowUtc).replaceAll('-', '');
    final suffix = List.generate(
      4,
      (_) => _alphabet[_random.nextInt(_alphabet.length)],
    ).join();
    return 'HJ-$stamp-$suffix';
  }
}
