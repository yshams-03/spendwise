import 'dart:async';



import 'package:flutter/foundation.dart';

import 'package:local_auth/local_auth.dart';



import '../db/database_helper.dart';

import '../services/biometric_service.dart';

import 'pin_crypto.dart';



enum AuthState { checking, needsSetup, locked, unlocked }



/// Last biometric failure reason for lock-screen messaging.

enum BiometricUnlockError {

  none,

  notRecognized,

  lockedOut,

  notAvailable,

  noPassphrase,

}



/// Manages PIN/biometric auth, lock timeout, and DB passphrase lifecycle.

class AuthService extends ChangeNotifier {

  AuthService({

    PinCrypto? pinCrypto,

    BiometricService? biometricService,

    DatabaseHelper? databaseHelper,

  })  : _pinCrypto = pinCrypto ?? PinCrypto(),

        _biometric = biometricService ?? BiometricService(),

        _db = databaseHelper ?? DatabaseHelper.instance;



  final PinCrypto _pinCrypto;

  final BiometricService _biometric;

  final DatabaseHelper _db;



  AuthState _state = AuthState.checking;

  String? _dbPassphrase;

  String? _cachedDbPassphrase;

  DateTime? _lastActive;

  DateTime? _pausedAt;



  /// In-memory lock-screen attempt counter (not persisted).

  int _lockAttempts = 0;

  int _biometricFails = 0;

  BiometricUnlockError _lastBiometricError = BiometricUnlockError.none;

  static const maxBiometricFails = 3;



  Duration autoLockDuration = const Duration(minutes: 2);

  bool wipeRequested = false;



  AuthState get state => _state;

  String? get dbPassphrase => _dbPassphrase;

  bool get isUnlocked => _state == AuthState.unlocked;

  int get lockAttemptsRemaining => PinCrypto.maxFailedAttempts - _lockAttempts;

  int get biometricFailsRemaining => maxBiometricFails - _biometricFails;

  BiometricUnlockError get lastBiometricError => _lastBiometricError;



  /// RAM-only session cache for biometric unlock after PIN has been entered.

  String? get cachedDbPassphrase => _cachedDbPassphrase;



  Future<void> initialize() async {

    final setup = await _pinCrypto.isPinSetup();

    _state = setup ? AuthState.locked : AuthState.needsSetup;

    notifyListeners();

  }



  Future<bool> deviceSupportsBiometric() =>

      _biometric.isDeviceSupported();



  Future<bool> biometricsEnrolled() => _biometric.canCheckBiometrics();



  Future<List<BiometricType>> getAvailableBiometrics() =>

      _biometric.getAvailableBiometrics();



  Future<bool> hasFaceBiometric() => _biometric.hasFaceBiometric();



  /// Biometric unlock is available AND user has enabled it in settings.

  Future<bool> isBiometricUnlockEnabled() async {

    final enabled = await _pinCrypto.isBiometricEnabled();

    if (!enabled) return false;

    final canCheck = await _biometric.canCheckBiometrics();

    final supported = await _biometric.isDeviceSupported();

    return canCheck && supported;

  }



  /// Legacy alias used by lock screen during migration.

  Future<bool> canUseBiometric() => isBiometricUnlockEnabled();



  void cacheDbPassphrase(String passphrase) {

    _cachedDbPassphrase = passphrase;

  }



  void clearCachedPassphrase() {

    _cachedDbPassphrase = null;

  }



  Future<void> enableBiometric(String currentPin) async {

    final passphrase = await _pinCrypto.verifyPinSilent(currentPin);

    if (passphrase == null) {

      throw StateError('Invalid PIN');

    }



    final result = await _biometric.authenticate();

    if (result != BiometricAuthResult.success) {

      throw StateError('Biometric authentication failed');

    }



    await _pinCrypto.setBiometricEnabled(true);

    await _pinCrypto.setBiometricEnrolledAt(DateTime.now());

    cacheDbPassphrase(passphrase);

    await _pinCrypto.commitDbPassphraseCache(passphrase);

    notifyListeners();

  }



  Future<void> disableBiometric() async {

    await _pinCrypto.setBiometricEnabled(false);

    clearCachedPassphrase();

    await _pinCrypto.clearDbPassphraseCache();

    notifyListeners();

  }



  Future<bool> isBiometricEnabled() => _pinCrypto.isBiometricEnabled();



  Future<void> setBiometricEnabled(bool enabled) async {

    if (enabled) {

      throw StateError('Use enableBiometric(pin) to turn on biometric unlock');

    }

    await disableBiometric();

  }



  Future<bool> unlockWithBiometric() async {

    _lastBiometricError = BiometricUnlockError.none;

    if (_biometricFails >= maxBiometricFails) {

      _lastBiometricError = BiometricUnlockError.lockedOut;

      notifyListeners();

      return false;

    }



    if (!await isBiometricUnlockEnabled()) {

      _lastBiometricError = BiometricUnlockError.notAvailable;

      return false;

    }



    final result = await _biometric.authenticate();

    switch (result) {

      case BiometricAuthResult.success:

        break;

      case BiometricAuthResult.lockedOut:

        _biometricFails = maxBiometricFails;

        _lastBiometricError = BiometricUnlockError.lockedOut;

        notifyListeners();

        return false;

      case BiometricAuthResult.notAvailable:

      case BiometricAuthResult.notEnrolled:

        _lastBiometricError = BiometricUnlockError.notAvailable;

        return false;

      case BiometricAuthResult.cancelled:

        return false;

      case BiometricAuthResult.failed:

        _biometricFails++;

        _lastBiometricError = BiometricUnlockError.notRecognized;

        notifyListeners();

        return false;

    }



    try {

      await _openDatabaseWithCachedPassphrase();

    } catch (_) {

      _lastBiometricError = BiometricUnlockError.noPassphrase;

      return false;

    }



    _biometricFails = 0;

    _lastBiometricError = BiometricUnlockError.none;

    return true;

  }



  /// Legacy alias.

  Future<bool> authenticateWithBiometric() => unlockWithBiometric();



  Future<void> _openDatabaseWithCachedPassphrase() async {

    var passphrase = _cachedDbPassphrase;

    passphrase ??= await _pinCrypto.getDbPassphrase();

    if (passphrase == null) {

      throw StateError('No cached passphrase. PIN unlock required.');

    }

    await _unlockWithPassphrase(passphrase);

    cacheDbPassphrase(passphrase);

  }



  Future<void> setupPin(String pin) async {

    final secrets = await _pinCrypto.derivePinSecrets(pin);

    try {

      await _db.openEncrypted(secrets.dbPassphrase, recreate: true);

      await _pinCrypto.commitPinSecrets(secrets);

      cacheDbPassphrase(secrets.dbPassphrase);

      _lastActive = DateTime.now();

      _state = AuthState.unlocked;

      notifyListeners();

    } catch (e) {

      await _db.wipeDatabaseFile();

      rethrow;

    }

  }



  Future<bool> verifyPin(String pin) async {

    if (_lockAttempts >= PinCrypto.maxFailedAttempts) {

      await _wipeWithNotice();

      return false;

    }



    final passphrase = await _pinCrypto.verifyPinSilent(pin);

    if (passphrase == null) {

      _lockAttempts++;

      if (_lockAttempts >= PinCrypto.maxFailedAttempts) {

        await _wipeWithNotice();

      } else {

        notifyListeners();

      }

      return false;

    }



    _lockAttempts = 0;

    _biometricFails = 0;

    cacheDbPassphrase(passphrase);

    if (await _pinCrypto.isBiometricEnabled()) {

      await _pinCrypto.commitDbPassphraseCache(passphrase);

    } else {

      await _pinCrypto.clearDbPassphraseCache();

    }

    await _unlockWithPassphrase(passphrase);

    return true;

  }



  Future<bool> changePin(String currentPin, String newPin) async {

    final newPassphrase = await _pinCrypto.changePin(currentPin, newPin);

    await _db.rekey(newPassphrase);

    cacheDbPassphrase(newPassphrase);

    if (await _pinCrypto.isBiometricEnabled()) {

      await _pinCrypto.commitDbPassphraseCache(newPassphrase);

    }

    notifyListeners();

    return true;

  }



  Future<void> _unlockWithPassphrase(String passphrase) async {

    _dbPassphrase = passphrase;

    await _db.openEncrypted(passphrase);

    _lastActive = DateTime.now();

    _state = AuthState.unlocked;

    notifyListeners();

  }



  void touchActivity() {

    _lastActive = DateTime.now();

  }



  void onAppPaused() {

    _pausedAt = DateTime.now();

  }



  Future<void> onAppResumed() async {

    if (_state != AuthState.unlocked) return;

    final paused = _pausedAt ?? _lastActive;

    if (paused == null) return;

    if (autoLockDuration == Duration.zero) return;

    if (DateTime.now().difference(paused) >= autoLockDuration) {

      clearCachedPassphrase();

      await lock();

    }

  }



  Future<void> lock() async {

    clearCachedPassphrase();

    _dbPassphrase = null;

    await _db.close();

    if (await _pinCrypto.isPinSetup()) {

      _state = AuthState.locked;

      _lockAttempts = 0;

      _biometricFails = 0;

      _lastBiometricError = BiometricUnlockError.none;

    }

    notifyListeners();

  }



  Future<void> wipeAllData() async {

    await _db.wipeDatabaseFile();

    await _pinCrypto.clearAllSecrets();

    clearCachedPassphrase();

    _dbPassphrase = null;

    _lockAttempts = 0;

    _biometricFails = 0;

    _state = AuthState.needsSetup;

    notifyListeners();

  }



  Future<void> _wipeWithNotice() async {

    wipeRequested = true;

    await wipeAllData();

  }



  Future<bool> verifyPinForSensitiveAction(String pin) async {

    final passphrase = await _pinCrypto.verifyPinSilent(pin);

    return passphrase != null;

  }



  /// Resets in-memory auth state after integration-test data wipe.

  void resetForIntegrationTest() {

    clearCachedPassphrase();

    _dbPassphrase = null;

    _lockAttempts = 0;

    _biometricFails = 0;

    _lastBiometricError = BiometricUnlockError.none;

    wipeRequested = false;

    _state = AuthState.needsSetup;

    notifyListeners();

  }

}


