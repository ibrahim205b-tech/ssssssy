import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// PBKDF2-HMAC-SHA256 (single 32-byte block) for PIN storage.
/// PINs are never stored in plain text.
class PinHash {
  const PinHash({required this.hash, required this.salt});
  final String hash;
  final String salt;
}

class PinHasher {
  PinHasher._();

  static const int iterations = 10000;
  static final Random _random = Random.secure();
  static final RegExp _validPin = RegExp(r'^[0-9]{4,6}$');

  static bool isValidPin(String pin) => _validPin.hasMatch(pin);

  static PinHash create(String pin) {
    final salt = base64Url.encode(
      List<int>.generate(16, (_) => _random.nextInt(256)),
    );
    return PinHash(hash: _derive(pin, salt), salt: salt);
  }

  static bool verify(String pin, PinHash stored) {
    return _constantTimeEquals(_derive(pin, stored.salt), stored.hash);
  }

  static String _derive(String pin, String salt) {
    final hmac = Hmac(sha256, utf8.encode(pin));
    final saltBytes = base64Url.decode(salt);
    var u = hmac.convert([...saltBytes, 0, 0, 0, 1]).bytes;
    final t = List<int>.from(u);
    for (var i = 1; i < iterations; i++) {
      u = hmac.convert(u).bytes;
      for (var j = 0; j < t.length; j++) {
        t[j] ^= u[j];
      }
    }
    return base64Url.encode(t);
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}
