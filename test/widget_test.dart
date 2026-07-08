import 'package:bank_sms_analytics/security/auth_service.dart';
import 'package:bank_sms_analytics/security/pin_setup_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bank_sms_analytics/l10n/app_localizations.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PinSetupScreen', () {
    testWidgets('shows create PIN UI', (tester) async {
      final auth = AuthService();
      await tester.pumpWidget(_wrap(PinSetupScreen(authService: auth)));
      await tester.pumpAndSettle();
      expect(find.textContaining('PIN'), findsWidgets);
    });
  });
}
