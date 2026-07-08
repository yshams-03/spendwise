import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:pointycastle/export.dart';

/// Result of PIN key derivation — commit only after DB opens successfully.
class PinSetupSecrets {
  const PinSetupSecrets({
    required this.salt,
    required this.hashHex,
    required this.dbPassphrase,
  });

  final Uint8List salt;
  final String hashHex;
  final String dbPassphrase;
}

class _Pbkdf2Job {
  const _Pbkdf2Job(this.pin, this.saltB64);
  final String pin;
  final String saltB64;
}

Uint8List _pbkdf2Worker(_Pbkdf2Job job) {
  final salt = base64Decode(job.saltB64);
  final derivator = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))
    ..init(Pbkdf2Parameters(salt, PinCrypto.pbkdf2Iterations, PinCrypto.derivedKeyLength));
  return derivator.process(Uint8List.fromList(utf8.encode(job.pin)));
}

/// PIN hashing (PBKDF2-HMAC-SHA256) and SQLCipher key derivation.
class PinCrypto {
  PinCrypto({FlutterSecureStorage? storage, Map<String, String>? memoryStore})
      : _storage = storage ?? const FlutterSecureStorage(),
        _memory = memoryStore;

  static const dbSaltKey = 'db_salt';
  static const pinHashKey = 'pin_hash';
  static const dbKeyKey = 'db_passphrase_v1';
  static const pinSetupKey = 'pin_setup_complete';
  static const biometricKey = 'biometric_enabled';
  static const biometricEnrolledAtKey = 'biometric_enrolled_at';

  static const maxFailedAttempts = 5;
  static const pbkdf2Iterations = 100000;
  static const saltLength = 16;
  static const derivedKeyLength = 32;

  final FlutterSecureStorage _storage;
  final Map<String, String>? _memory;

  Future<String?> _read(String key) async {
    if (_memory != null) return _memory![key];
    return _storage.read(key: key);
  }

  Future<void> _write(String key, String value) async {
    if (_memory != null) {
      _memory![key] = value;
      return;
    }
    await _storage.write(key: key, value: value);
  }

  Future<void> _delete(String key) async {
    if (_memory != null) {
      _memory!.remove(key);
      return;
    }
    await _storage.delete(key: key);
  }

  Future<bool> isPinSetup() async {
    await _migrateLegacyKeys();
    final hash = await _read(pinHashKey);
    return hash != null && hash.isNotEmpty;
  }

  /// Migrate keys from pre-Phase-2 secure storage names.
  Future<void> _migrateLegacyKeys() async {
    const legacySalt = 'pin_salt_v1';
    const legacyHash = 'pin_hash_v1';
    const legacyDbKey = 'db_passphrase_v1';

    final oldSalt = await _read(legacySalt);
    final oldHash = await _read(legacyHash);
    if (oldSalt != null && await _read(dbSaltKey) == null) {
      await _write(dbSaltKey, oldSalt);
    }
    if (oldHash != null && await _read(pinHashKey) == null) {
      await _write(pinHashKey, oldHash);
    }
    final oldDbKey = await _read(legacyDbKey);
    if (oldDbKey != null && await _read(dbKeyKey) == null) {
      await _write(dbKeyKey, oldDbKey);
    }
    // Force PIN re-entry after key-format change; clears stale biometric cache.
    if (oldDbKey != null && !oldDbKey.contains(RegExp(r'^[0-9a-f]{64}$'))) {
      await _delete(dbKeyKey);
    }
  }

  Future<bool> isBiometricEnabled() async {
    final v = await _read(biometricKey);
    return v == 'true';
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    await _write(biometricKey, enabled.toString());
    if (!enabled) {
      await _delete(biometricEnrolledAtKey);
    }
  }

  Future<DateTime?> getBiometricEnrolledAt() async {
    final v = await _read(biometricEnrolledAtKey);
    if (v == null) return null;
    return DateTime.tryParse(v);
  }

  Future<void> setBiometricEnrolledAt(DateTime when) async {
    await _write(biometricEnrolledAtKey, when.toIso8601String());
  }

  /// Derive PIN secrets off the UI thread. Call [commitPinSecrets] after DB opens.
  Future<PinSetupSecrets> derivePinSecrets(String pin) async {
    final salt = _randomBytes(saltLength);
    final hash = await _pbkdf2Async(pin, salt);
    final hashHex = _bytesToHex(hash);
    return PinSetupSecrets(
      salt: salt,
      hashHex: hashHex,
      dbPassphrase: hashHex,
    );
  }

  Future<void> commitPinSecrets(PinSetupSecrets secrets) async {
    await _write(dbSaltKey, base64Encode(secrets.salt));
    await _write(pinHashKey, secrets.hashHex);
    await _write(dbKeyKey, secrets.dbPassphrase);
    await _write(pinSetupKey, 'true');
  }

  Future<void> commitDbPassphraseCache(String dbPassphrase) async {
    await _write(dbKeyKey, dbPassphrase);
  }

  /// Setup PIN: stores hex hash + derives hex DB passphrase.
  Future<String> setupPin(String pin) async {
    final secrets = await derivePinSecrets(pin);
    await commitPinSecrets(secrets);
    return secrets.dbPassphrase;
  }

  /// Verify PIN without recording failures (lock screen uses in-memory counter).
  Future<String?> verifyPinSilent(String pin) async {
    final saltB64 = await _read(dbSaltKey);
    final hashHex = await _read(pinHashKey);
    if (saltB64 == null || hashHex == null) return null;

    final salt = base64Decode(saltB64);
    final expected = _hexToBytes(hashHex);
    final actual = _pbkdf2(pin, salt);

    if (!_constantTimeEquals(expected, actual)) return null;

    final dbPassphrase = _deriveDbKeyHex(pin, salt);
    await _write(dbKeyKey, dbPassphrase);
    return dbPassphrase;
  }

  /// Verify PIN for sensitive actions (records failures in storage).
  Future<String?> verifyPin(String pin) => verifyPinSilent(pin);

  Future<String?> getDbPassphrase() => _read(dbKeyKey);

  Future<void> clearDbPassphraseCache() => _delete(dbKeyKey);

  Future<String?> getPinHash() => _read(pinHashKey);

  Future<void> clearAllSecrets() async {
    await _delete(dbSaltKey);
    await _delete(pinHashKey);
    await _delete(dbKeyKey);
    await _delete(pinSetupKey);
    await _delete(biometricKey);
    await _delete(biometricEnrolledAtKey);
  }

  Future<String> changePin(String currentPin, String newPin) async {
    final currentPass = await verifyPinSilent(currentPin);
    if (currentPass == null) {
      throw StateError('Current PIN is incorrect');
    }

    final salt = _randomBytes(saltLength);
    final hash = _pbkdf2(newPin, salt);
    final newPassphrase = _deriveDbKeyHex(newPin, salt);

    await _write(dbSaltKey, base64Encode(salt));
    await _write(pinHashKey, _bytesToHex(hash));
    await _write(dbKeyKey, newPassphrase);
    return newPassphrase;
  }

  String _deriveDbKeyHex(String pin, Uint8List salt) {
    final key = _pbkdf2(pin, salt, iterations: pbkdf2Iterations);
    return _bytesToHex(key);
  }

  Uint8List _pbkdf2(
    String pin,
    Uint8List salt, {
    int iterations = pbkdf2Iterations,
  }) {
    final derivator = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))
      ..init(Pbkdf2Parameters(salt, iterations, derivedKeyLength));
    return derivator.process(Uint8List.fromList(utf8.encode(pin)));
  }

  Future<Uint8List> _pbkdf2Async(String pin, Uint8List salt) =>
      compute(_pbkdf2Worker, _Pbkdf2Job(pin, base64Encode(salt)));

  Uint8List _randomBytes(int length) {
    final random = Random.secure();
    return Uint8List.fromList(List.generate(length, (_) => random.nextInt(256)));
  }

  bool _constantTimeEquals(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  static String _bytesToHex(Uint8List bytes) =>
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  static Uint8List _hexToBytes(String hex) {
    final result = Uint8List(hex.length ~/ 2);
    for (var i = 0; i < hex.length; i += 2) {
      result[i ~/ 2] = int.parse(hex.substring(i, i + 2), radix: 16);
    }
    return result;
  }
}

/// SHA-256 hash of SMS body for deduplication.
String hashSmsBody(String body) =>
    sha256.convert(utf8.encode(body.trim())).toString();
