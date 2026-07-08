import 'package:bank_sms_analytics/security/auth_service.dart';
import 'package:bank_sms_analytics/security/pin_crypto.dart';
import 'package:bank_sms_analytics/services/biometric_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';

class _FakeBiometricService extends BiometricService {
  _FakeBiometricService({
    this.deviceSupported = true,
    this.enrolled = true,
    this.authResult = BiometricAuthResult.success,
    List<BiometricType>? biometrics,
  }) : _biometrics = biometrics ?? const [BiometricType.fingerprint],
       super(auth: LocalAuthentication());

  bool deviceSupported;
  bool enrolled;
  BiometricAuthResult authResult;
  final List<BiometricType> _biometrics;
  int authenticateCalls = 0;

  @override
  Future<bool> isDeviceSupported() async => deviceSupported;

  @override
  Future<bool> canCheckBiometrics() async =>
      enrolled && _biometrics.isNotEmpty;

  @override
  Future<List<BiometricType>> getAvailableBiometrics() async =>
      enrolled ? _biometrics : const [];

  @override
  Future<BiometricAuthResult> authenticate() async {
    authenticateCalls++;
    return authResult;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Biometric unlock', () {
    test('Biometric toggle requires PIN verification first', () async {
      final store = <String, String>{};
      final crypto = PinCrypto(memoryStore: store);
      await crypto.setupPin('123456');

      final biometric = _FakeBiometricService();
      final auth = AuthService(pinCrypto: crypto, biometricService: biometric);

      expect(
        () => auth.enableBiometric('000000'),
        throwsA(isA<StateError>()),
      );
      expect(await crypto.isBiometricEnabled(), isFalse);

      await auth.enableBiometric('123456');
      expect(await crypto.isBiometricEnabled(), isTrue);
      expect(biometric.authenticateCalls, 1);
    });

    test('Cached passphrase is cleared on app lock', () async {
      final store = <String, String>{};
      final crypto = PinCrypto(memoryStore: store);
      await crypto.setupPin('123456');

      final auth = AuthService(pinCrypto: crypto);
      auth.cacheDbPassphrase('session-key');
      expect(auth.cachedDbPassphrase, 'session-key');

      await auth.lock();
      expect(auth.cachedDbPassphrase, isNull);
    });

    test('Cached passphrase is cleared explicitly', () async {
      final auth = AuthService(pinCrypto: PinCrypto(memoryStore: {}));
      auth.cacheDbPassphrase('temp');
      auth.clearCachedPassphrase();
      expect(auth.cachedDbPassphrase, isNull);
    });

    test('isBiometricUnlockEnabled returns false if hardware not available',
        () async {
      final store = <String, String>{};
      final crypto = PinCrypto(memoryStore: store);
      await crypto.setupPin('123456');
      await crypto.setBiometricEnabled(true);

      final biometric = _FakeBiometricService(
        deviceSupported: false,
        enrolled: false,
      );
      final auth = AuthService(pinCrypto: crypto, biometricService: biometric);

      expect(await auth.isBiometricUnlockEnabled(), isFalse);
    });

    test('Lock screen auto-prompts biometric when enabled', () async {
      final store = <String, String>{};
      final crypto = PinCrypto(memoryStore: store);
      await crypto.setupPin('123456');
      await crypto.setBiometricEnabled(true);

      final pass = await crypto.verifyPinSilent('123456');
      await crypto.commitDbPassphraseCache(pass!);

      final biometric = _FakeBiometricService();
      final auth = AuthService(pinCrypto: crypto, biometricService: biometric);
      await auth.initialize();

      expect(await auth.isBiometricUnlockEnabled(), isTrue);
      expect(auth.state, AuthState.locked);

      // Simulates lock-screen post-frame biometric attempt.
      final wouldUnlock = await auth.isBiometricUnlockEnabled();
      expect(wouldUnlock, isTrue);
      if (wouldUnlock) {
        await auth.unlockWithBiometric();
      }
      expect(biometric.authenticateCalls, 1);
    });

    test('disableBiometric clears secure storage passphrase cache', () async {
      final store = <String, String>{};
      final crypto = PinCrypto(memoryStore: store);
      await crypto.setupPin('123456');
      await crypto.setBiometricEnabled(true);
      await authCache(crypto, '123456');

      final auth = AuthService(pinCrypto: crypto);
      auth.cacheDbPassphrase('cached');
      await auth.disableBiometric();

      expect(auth.cachedDbPassphrase, isNull);
      expect(await crypto.getDbPassphrase(), isNull);
      expect(await crypto.isBiometricEnabled(), isFalse);
    });
  });
}

Future<void> authCache(PinCrypto crypto, String pin) async {
  final pass = await crypto.verifyPinSilent(pin);
  if (pass != null) {
    await crypto.commitDbPassphraseCache(pass);
  }
}
