import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Turns a PIN or recovery code into a salted, slow hash so the secret itself
/// is never stored, even in the phone's secure storage.
///
/// Format: `pbkdf2-sha256$<iterations>$<salt base64>$<hash base64>`.
class PinHasher {
  const PinHasher({this.iterations = 20000});

  /// Higher is slower to guess. Tests pass a small number to stay fast.
  final int iterations;

  static const _prefix = 'pbkdf2-sha256';

  String hash(String secret, {List<int>? salt}) {
    final s = salt ?? _randomBytes(16);
    final digest = pbkdf2Sha256(utf8.encode(secret), s, iterations);
    return [_prefix, '$iterations', base64Encode(s), base64Encode(digest)]
        .join(r'$');
  }

  /// Checks [secret] against a value made by [hash]. The iteration count is
  /// read from the stored value, so older hashes keep working.
  bool verify(String secret, String stored) {
    final parts = stored.split(r'$');
    if (parts.length != 4 || parts[0] != _prefix) return false;
    final rounds = int.tryParse(parts[1]);
    if (rounds == null || rounds < 1) return false;
    try {
      final salt = base64Decode(parts[2]);
      final expected = base64Decode(parts[3]);
      final actual = pbkdf2Sha256(utf8.encode(secret), salt, rounds,
          length: expected.length);
      return _constantTimeEquals(actual, expected);
    } on FormatException {
      return false;
    }
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  static Uint8List _randomBytes(int n) {
    final r = Random.secure();
    return Uint8List.fromList(List.generate(n, (_) => r.nextInt(256)));
  }
}

/// PBKDF2 with HMAC-SHA256 (RFC 8018).
Uint8List pbkdf2Sha256(List<int> password, List<int> salt, int iterations,
    {int length = 32}) {
  final hmac = Hmac(sha256, password);
  final out = BytesBuilder();
  var block = 1;
  while (out.length < length) {
    final first = [
      ...salt,
      (block >> 24) & 0xff,
      (block >> 16) & 0xff,
      (block >> 8) & 0xff,
      block & 0xff,
    ];
    var u = hmac.convert(first).bytes;
    final t = Uint8List.fromList(u);
    for (var i = 1; i < iterations; i++) {
      u = hmac.convert(u).bytes;
      for (var j = 0; j < t.length; j++) {
        t[j] ^= u[j];
      }
    }
    out.add(t);
    block++;
  }
  return Uint8List.sublistView(out.takeBytes(), 0, length);
}

/// Cozy words for recovery codes like `maple-cocoa-lantern-27`.
const recoveryWords = [
  'acorn',
  'amber',
  'aster',
  'autumn',
  'basil',
  'birch',
  'blanket',
  'bloom',
  'breeze',
  'candle',
  'cedar',
  'chai',
  'clover',
  'cocoa',
  'comet',
  'cotton',
  'cozy',
  'daisy',
  'dew',
  'ember',
  'fern',
  'fig',
  'firefly',
  'flannel',
  'fox',
  'garden',
  'ginger',
  'harbor',
  'hazel',
  'honey',
  'ivy',
  'juniper',
  'kettle',
  'lantern',
  'lavender',
  'lemon',
  'linen',
  'maple',
  'meadow',
  'mint',
  'moss',
  'nutmeg',
  'oat',
  'olive',
  'otter',
  'pebble',
  'pine',
  'plum',
  'quilt',
  'rain',
  'robin',
  'rose',
  'saffron',
  'sage',
  'scone',
  'sparrow',
  'starlight',
  'sunrise',
  'teacup',
  'thyme',
  'velvet',
  'willow',
  'wool',
  'wren',
];

/// Three cozy words and a two-digit number, for example `maple-cocoa-fern-27`.
String generateRecoveryCode([Random? random]) {
  final r = random ?? Random.secure();
  final words =
      List.generate(3, (_) => recoveryWords[r.nextInt(recoveryWords.length)]);
  final number = r.nextInt(90) + 10;
  return [...words, '$number'].join('-');
}

/// Lets her type the code with spaces, capitals or no dashes at all.
String normalizeRecoveryCode(String code) =>
    code.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
