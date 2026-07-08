import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../db/database_helper.dart';
import '../security/auth_service.dart';
import '../security/pin_crypto.dart';

/// Runtime hooks for integration tests (`--dart-define=TEST_MODE=true`).
class IntegrationTestHooks {
  IntegrationTestHooks._();

  static final IntegrationTestHooks instance = IntegrationTestHooks._();

  static const bool isTestMode =
      bool.fromEnvironment('TEST_MODE', defaultValue: false);

  AuthService? authService;

  void registerAuthService(AuthService service) {
    authService = service;
  }

  Future<void> clearAppData() async {
    if (!isTestMode) return;

    try {
      await DatabaseHelper.instance.close();
    } catch (_) {}

    await DatabaseHelper.instance.wipeDatabaseFile();
    await const FlutterSecureStorage().deleteAll();
    await PinCrypto().clearAllSecrets();

    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();

    authService = null;
  }

  Future<void> lockApp() async {
    assert(isTestMode, 'lockApp is only available in TEST_MODE');
    await authService?.lock();
  }
}
