import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

/// Pure-Dart cryptographic helpers (zero third-party packages) for APP-10:
/// - Standards-compliant SHA-256 hex64 (`deviceBindingHash`)
/// - CSPRNG opaque tokens, nonces, and OpenAPI-compliant `requestId` values.
class MochiAuthCrypto {
  MochiAuthCrypto._();

  static final math.Random _secureRandom = math.Random.secure();
  static const String _idChars =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';

  static final List<int> _primes = _firstPrimes(64);
  static final Uint32List _initHash = _buildInitHash();
  static final Uint32List _roundKeys = _buildRoundKeys();

  static List<int> _firstPrimes(int count) {
    final result = <int>[];
    var candidate = 2;
    while (result.length < count) {
      var prime = true;
      for (var d = 2; d * d <= candidate; d++) {
        if (candidate % d == 0) {
          prime = false;
          break;
        }
      }
      if (prime) {
        result.add(candidate);
      }
      candidate++;
    }
    return result;
  }

  static int _fracBits32(double value) {
    final frac = value - value.floorToDouble();
    return (frac * 4294967296.0).floor() & 0xFFFFFFFF;
  }

  static Uint32List _buildInitHash() {
    final out = Uint32List(8);
    for (var i = 0; i < 8; i++) {
      out[i] = _fracBits32(math.sqrt(_primes[i]));
    }
    return out;
  }

  static Uint32List _buildRoundKeys() {
    final out = Uint32List(64);
    for (var i = 0; i < 64; i++) {
      out[i] = _fracBits32(math.pow(_primes[i], 1.0 / 3.0).toDouble());
    }
    return out;
  }

  static int _rotr(int value, int shift) =>
      ((value >>> shift) | (value << (32 - shift))) & 0xFFFFFFFF;

  /// Computes lowercase 64-character SHA-256 hex digest of UTF-8 [input].
  static String sha256Hex(String input) {
    return sha256BytesHex(Uint8List.fromList(utf8.encode(input)));
  }

  /// Computes lowercase 64-character SHA-256 hex digest of raw [bytes].
  static String sha256BytesHex(Uint8List bytes) {
    final bitLength = bytes.length * 8;
    final padLen = ((56 - ((bytes.length + 1) % 64)) + 64) % 64;
    final totalLen = bytes.length + 1 + padLen + 8;
    final padded = Uint8List(totalLen);
    padded.setRange(0, bytes.length, bytes);
    padded[bytes.length] = 0x80;
    final view = ByteData.sublistView(padded);
    final highBits = (bitLength / 4294967296.0).floor();
    final lowBits = bitLength & 0xFFFFFFFF;
    view.setUint32(totalLen - 8, highBits, Endian.big);
    view.setUint32(totalLen - 4, lowBits, Endian.big);

    var h0 = _initHash[0];
    var h1 = _initHash[1];
    var h2 = _initHash[2];
    var h3 = _initHash[3];
    var h4 = _initHash[4];
    var h5 = _initHash[5];
    var h6 = _initHash[6];
    var h7 = _initHash[7];

    final w = Uint32List(64);
    for (var offset = 0; offset < totalLen; offset += 64) {
      for (var i = 0; i < 16; i++) {
        w[i] = view.getUint32(offset + i * 4, Endian.big);
      }
      for (var i = 16; i < 64; i++) {
        final s0 = _rotr(w[i - 15], 7) ^ _rotr(w[i - 15], 18) ^ (w[i - 15] >>> 3);
        final s1 = _rotr(w[i - 2], 17) ^ _rotr(w[i - 2], 19) ^ (w[i - 2] >>> 10);
        w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xFFFFFFFF;
      }

      var a = h0;
      var b = h1;
      var c = h2;
      var d = h3;
      var e = h4;
      var f = h5;
      var g = h6;
      var h = h7;

      for (var i = 0; i < 64; i++) {
        final s1 = _rotr(e, 6) ^ _rotr(e, 11) ^ _rotr(e, 25);
        final ch = (e & f) ^ ((~e & 0xFFFFFFFF) & g);
        final temp1 = (h + s1 + ch + _roundKeys[i] + w[i]) & 0xFFFFFFFF;
        final s0 = _rotr(a, 2) ^ _rotr(a, 13) ^ _rotr(a, 22);
        final maj = (a & b) ^ (a & c) ^ (b & c);
        final temp2 = (s0 + maj) & 0xFFFFFFFF;

        h = g;
        g = f;
        f = e;
        e = (d + temp1) & 0xFFFFFFFF;
        d = c;
        c = b;
        b = a;
        a = (temp1 + temp2) & 0xFFFFFFFF;
      }

      h0 = (h0 + a) & 0xFFFFFFFF;
      h1 = (h1 + b) & 0xFFFFFFFF;
      h2 = (h2 + c) & 0xFFFFFFFF;
      h3 = (h3 + d) & 0xFFFFFFFF;
      h4 = (h4 + e) & 0xFFFFFFFF;
      h5 = (h5 + f) & 0xFFFFFFFF;
      h6 = (h6 + g) & 0xFFFFFFFF;
      h7 = (h7 + h) & 0xFFFFFFFF;
    }

    final words = <int>[h0, h1, h2, h3, h4, h5, h6, h7];
    final buf = StringBuffer();
    for (final word in words) {
      buf.write(word.toRadixString(16).padLeft(8, '0'));
    }
    return buf.toString();
  }

  /// Generates a random ASCII token of length [length] (default 32).
  static String generateOpaqueSecret({int length = 32}) {
    final buf = StringBuffer();
    for (var i = 0; i < length; i++) {
      buf.write(_idChars[_secureRandom.nextInt(_idChars.length)]);
    }
    return buf.toString();
  }

  /// Generates an OpenAPI-compliant `RequestId` (`^[A-Za-z0-9._:-]{16,64}$`).
  static String generateRequestId(String prefix, {int? timestampMs}) {
    final safePrefix = prefix.replaceAll(RegExp(r'[^A-Za-z0-9._:-]'), '');
    final ts = (timestampMs ?? DateTime.now().toUtc().millisecondsSinceEpoch)
        .toRadixString(36);
    final rand = generateOpaqueSecret(length: 14);
    final raw = '${safePrefix.isEmpty ? 'req' : safePrefix}:$ts:$rand';
    return raw.length > 64 ? raw.substring(0, 64) : raw;
  }
}
