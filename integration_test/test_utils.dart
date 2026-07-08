import 'package:bank_sms_analytics/main.dart' as app;
import 'package:bank_sms_analytics/test_support/integration_test_hooks.dart';
import 'package:bank_sms_analytics/widgets/pin_numpad.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class TestUtils {
  TestUtils._();

  static const defaultPin = '123456';
  static const altPin = '654321';
  static const journeyPin = '111111';

  static bool _bootstrapped = false;

  /// Bootstrap platform services once, then mount a fresh app instance.
  static Future<void> launchApp(
    WidgetTester tester, {
    bool fresh = true,
  }) async {
    if (!_bootstrapped) {
      await app.bootstrapSpendWise();
      _bootstrapped = true;
    }

    if (fresh) {
      await clearAppData();
    }

    await tester.pumpWidget(const app.SpendWiseApp());
    await pumpUntil(
      tester,
      find.text('Create 6-digit PIN'),
      timeout: const Duration(seconds: 45),
    );
  }

  /// Clear SharedPreferences, secure storage, and database.
  static Future<void> clearAppData() async {
    await IntegrationTestHooks.instance.clearAppData();
  }

  /// Enter PIN on the on-screen numpad (setup, lock, or dialog).
  static Future<void> enterPin(
    WidgetTester tester,
    String pin, {
    bool useTopmostNumpad = false,
  }) async {
    final numpadFinder = useTopmostNumpad
        ? find.byType(PinNumpad).last
        : find.byType(PinNumpad);

    await pumpUntil(tester, numpadFinder);

    for (final digit in pin.split('')) {
      final digitText = find.descendant(
        of: numpadFinder,
        matching: find.text(digit),
      );
      final digitButton = find.ancestor(
        of: digitText,
        matching: find.byType(InkWell),
      );
      await tester.ensureVisible(digitButton);
      await tester.tap(digitButton);
      await tester.pump(const Duration(milliseconds: 120));
    }

    // PBKDF2 + DB open can take several seconds on a physical device.
    await tester.pump(const Duration(seconds: 8));
  }

  /// Tap a widget by key.
  static Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    await tester.pump(const Duration(milliseconds: 400));
  }

  /// Tap the first widget whose text matches [text].
  static Future<void> tapText(WidgetTester tester, String text) async {
    final target = find.text(text).first;
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pump(const Duration(milliseconds: 400));
  }

  /// Wait until [finder] matches at least one widget.
  static Future<void> waitFor(WidgetTester tester, Finder finder) async {
    await pumpUntil(tester, finder);
    expect(finder, findsWidgets);
  }

  /// Scroll a scrollable until [text] is visible.
  static Future<void> scrollToText(WidgetTester tester, String text) async {
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text(text),
      300,
      scrollable: scrollable,
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  /// Complete first-launch PIN setup and reach the home shell.
  static Future<void> setupPinAndReachHome(
    WidgetTester tester, {
    String pin = defaultPin,
  }) async {
    await launchApp(tester, fresh: true);
    await waitFor(tester, find.text('Create 6-digit PIN'));
    await enterPin(tester, pin);
    await waitFor(tester, find.text('Confirm PIN'));
    await enterPin(tester, pin);
    await waitFor(tester, find.text('SpendWise'));
  }

  /// Open a bottom-navigation tab by label.
  static Future<void> openTab(WidgetTester tester, String label) async {
    final nav = find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(label),
    );
    await tester.ensureVisible(nav);
    await tester.tap(nav);
    await tester.pump(const Duration(milliseconds: 500));
  }

  /// Import bundled sample SMS transactions from Settings.
  static Future<void> injectSampleData(WidgetTester tester) async {
    await openTab(tester, 'Settings');
    await scrollToText(tester, 'Use sample data');
    await tapText(tester, 'Use sample data');
    await pumpUntil(
      tester,
      find.textContaining('sample transactions'),
      timeout: const Duration(seconds: 20),
    );
  }

  /// Trigger the in-app lock screen (TEST_MODE hook).
  static Future<void> triggerLock(WidgetTester tester) async {
    await IntegrationTestHooks.instance.lockApp();
    await pumpUntil(tester, find.text('Enter PIN'));
  }

  /// Enter PIN in a modal dialog (change PIN / delete data).
  static Future<void> enterPinDialog(
    WidgetTester tester,
    String pin,
  ) async {
    await enterPin(tester, pin, useTopmostNumpad: true);
  }

  /// Dismiss an open bottom sheet by tapping near the top.
  static Future<void> dismissBottomSheet(WidgetTester tester) async {
    await tester.tapAt(const Offset(20, 40));
    await tester.pump(const Duration(milliseconds: 400));
  }

  static Future<void> pumpUntil(
    WidgetTester tester,
    Finder finder, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 200));
      if (finder.evaluate().isNotEmpty) return;
    }
    fail('Timed out waiting for $finder');
  }
}
