import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';
import 'package:local_auth_darwin/local_auth_darwin.dart';

/// Result of a biometric authentication attempt.
enum BiometricAuthResult {
  success,
  failed,
  notAvailable,
  notEnrolled,
  lockedOut,
  cancelled,
}

/// Wraps [LocalAuthentication] with consistent options and error handling.
class BiometricService {
  BiometricService({LocalAuthentication? auth})
      : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  Future<bool> isDeviceSupported() async {
    try {
      return await _auth.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  Future<bool> canCheckBiometrics() async {
    try {
      final available = await _auth.getAvailableBiometrics();
      return available.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<List<BiometricType>> getAvailableBiometrics() async {
    try {
      return await _auth.getAvailableBiometrics();
    } catch (_) {
      return const [];
    }
  }

  Future<bool> hasFaceBiometric() async {
    final types = await getAvailableBiometrics();
    return types.contains(BiometricType.face);
  }

  /// Primary unlock — biometric only; PIN fallback is handled in-app.
  Future<BiometricAuthResult> authenticate() async {
    try {
      final ok = await _auth.authenticate(
        localizedReason: 'Unlock SpendWise to access your financial data',
        authMessages: const <AuthMessages>[
          IOSAuthMessages(localizedFallbackTitle: 'Use PIN'),
          AndroidAuthMessages(),
        ],
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: true,
          sensitiveTransaction: true,
        ),
      );
      return ok ? BiometricAuthResult.success : BiometricAuthResult.failed;
    } on PlatformException catch (e) {
      switch (e.code) {
        case 'NotAvailable':
          return BiometricAuthResult.notAvailable;
        case 'NotEnrolled':
          return BiometricAuthResult.notEnrolled;
        case 'PasscodeNotSet':
          return BiometricAuthResult.notAvailable;
        case 'LockedOut':
        case 'PermanentlyLockedOut':
          return BiometricAuthResult.lockedOut;
        case 'UserCanceled':
        case 'Canceled':
        case 'AuthenticationCanceled':
          return BiometricAuthResult.cancelled;
        default:
          return BiometricAuthResult.failed;
      }
    } catch (_) {
      return BiometricAuthResult.failed;
    }
  }

  /// Fallback path allowing device credentials (settings / sensitive actions).
  Future<bool> authenticateWithDeviceCredentials() async {
    try {
      return await _auth.authenticate(
        localizedReason: 'Authenticate to continue',
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: false,
        ),
      );
    } on PlatformException catch (_) {
      return false;
    }
  }
}
