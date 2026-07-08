import 'package:bank_sms_analytics/main.dart' as app;
import 'package:bank_sms_analytics/widgets/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'test_utils.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await app.bootstrapSpendWise();
  });

  group('SpendWise E2E', () {
    testWidgets('First launch: PIN setup and reach home', (tester) async {
      await TestUtils.launchApp(tester, fresh: true);

      await TestUtils.waitFor(tester, find.text('Create 6-digit PIN'));
      await TestUtils.enterPin(tester, TestUtils.defaultPin);
      await TestUtils.waitFor(tester, find.text('Confirm PIN'));
      await TestUtils.enterPin(tester, TestUtils.defaultPin);

      await TestUtils.waitFor(tester, find.text('SpendWise'));
      await TestUtils.waitFor(tester, find.text('No transactions yet'));
    });

    testWidgets('Lock screen: requires PIN after lock', (tester) async {
      await TestUtils.setupPinAndReachHome(tester);

      await TestUtils.triggerLock(tester);
      await TestUtils.waitFor(tester, find.text('Enter PIN'));

      await TestUtils.enterPin(tester, TestUtils.defaultPin);
      await TestUtils.waitFor(tester, find.text('SpendWise'));
    });

    testWidgets('Sync sample data and view transactions list', (tester) async {
      await TestUtils.setupPinAndReachHome(tester);
      await TestUtils.injectSampleData(tester);

      await TestUtils.openTab(tester, 'Transactions');
      await TestUtils.waitFor(tester, find.text('Talabat'));
      await TestUtils.waitFor(tester, find.text('Spinneys'));
      expect(find.byType(TransactionTile), findsAtLeast(1));
    });

    testWidgets('Tap transaction and view detail with balance', (tester) async {
      await TestUtils.setupPinAndReachHome(tester);
      await TestUtils.injectSampleData(tester);

      await TestUtils.openTab(tester, 'Transactions');
      await TestUtils.waitFor(tester, find.text('Talabat'));

      await tester.tap(find.text('Talabat').first);
      await tester.pump(const Duration(milliseconds: 500));

      await TestUtils.waitFor(tester, find.text('Talabat'));
      await TestUtils.waitFor(tester, find.text('Balance after'));

      await TestUtils.dismissBottomSheet(tester);
    });

    testWidgets('View analytics with sample data', (tester) async {
      await TestUtils.setupPinAndReachHome(tester);
      await TestUtils.injectSampleData(tester);

      await TestUtils.openTab(tester, 'Analytics');
      await TestUtils.waitFor(tester, find.text('By category'));
      await TestUtils.waitFor(tester, find.text('Top merchants'));
      expect(find.byType(ChoiceChip), findsWidgets);
    });

    testWidgets('Manage banks: toggle sender off and on', (tester) async {
      await TestUtils.setupPinAndReachHome(tester);

      await TestUtils.openTab(tester, 'Settings');
      await TestUtils.tapText(tester, 'Bank Senders');
      await TestUtils.waitFor(tester, find.text('Manage Banks'));
      await TestUtils.waitFor(tester, find.text('CIB Bank'));

      final listTile = find.ancestor(
        of: find.text('CIB Bank'),
        matching: find.byType(ListTile),
      );
      final cibSwitch = find.descendant(
        of: listTile,
        matching: find.byType(Switch),
      );

      await tester.tap(cibSwitch);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(cibSwitch);
      await tester.pump(const Duration(milliseconds: 400));

      await tester.pageBack();
      await tester.pump(const Duration(milliseconds: 400));
      await TestUtils.waitFor(tester, find.text('Settings'));
    });

    testWidgets('Change PIN flow', (tester) async {
      await TestUtils.setupPinAndReachHome(tester);

      await TestUtils.openTab(tester, 'Settings');
      await TestUtils.scrollToText(tester, 'Change PIN');
      await TestUtils.tapText(tester, 'Change PIN');

      await TestUtils.waitFor(tester, find.text('Current PIN'));
      await TestUtils.enterPinDialog(tester, TestUtils.defaultPin);

      await TestUtils.waitFor(tester, find.text('New PIN'));
      await TestUtils.enterPinDialog(tester, TestUtils.altPin);

      await TestUtils.waitFor(tester, find.text('Confirm PIN'));
      await TestUtils.enterPinDialog(tester, TestUtils.altPin);

      await TestUtils.waitFor(tester, find.text('Settings'));

      await TestUtils.triggerLock(tester);
      await TestUtils.waitFor(tester, find.text('Enter PIN'));
      await TestUtils.enterPin(tester, TestUtils.altPin);
      await TestUtils.waitFor(tester, find.text('SpendWise'));
    });

    testWidgets('Delete all data flow', (tester) async {
      await TestUtils.setupPinAndReachHome(tester);
      await TestUtils.injectSampleData(tester);

      await TestUtils.openTab(tester, 'Settings');
      await TestUtils.scrollToText(tester, 'Delete all data');
      await TestUtils.tapText(tester, 'Delete all data');

      await TestUtils.waitFor(tester, find.text('Delete all data'));
      await TestUtils.tapText(tester, 'Confirm');

      await TestUtils.waitFor(tester, find.text('Re-enter PIN to confirm'));
      await TestUtils.enterPinDialog(tester, TestUtils.defaultPin);

      await tester.pump(const Duration(seconds: 2));
      await TestUtils.waitFor(tester, find.text('Create 6-digit PIN'));
    });

    testWidgets('Toggle dark mode', (tester) async {
      await TestUtils.setupPinAndReachHome(tester);
      await TestUtils.openTab(tester, 'Settings');
      await TestUtils.scrollToText(tester, 'Dark mode');

      await TestUtils.tapText(tester, 'Dark');
      await tester.pump(const Duration(milliseconds: 500));

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.backgroundColor, isNotNull);
      expect(Theme.of(tester.element(find.byType(Scaffold).first)).brightness,
          Brightness.dark);
    });

    testWidgets(
      'Complete user journey: setup → sync → analyze → export → delete',
      (tester) async {
        await TestUtils.launchApp(tester, fresh: true);
        await TestUtils.waitFor(tester, find.text('Create 6-digit PIN'));
        await TestUtils.enterPin(tester, TestUtils.journeyPin);
        await TestUtils.waitFor(tester, find.text('Confirm PIN'));
        await TestUtils.enterPin(tester, TestUtils.journeyPin);

        await TestUtils.injectSampleData(tester);

        await TestUtils.openTab(tester, 'Home');
        await TestUtils.waitFor(tester, find.text('SpendWise'));
        await TestUtils.scrollToText(tester, 'Total Available Balance');
        await TestUtils.waitFor(tester, find.text('Total Available Balance'));

        await TestUtils.openTab(tester, 'Transactions');
        expect(find.byType(TransactionTile), findsAtLeast(1));

        await TestUtils.openTab(tester, 'Analytics');
        await TestUtils.waitFor(tester, find.text('By category'));

        await TestUtils.openTab(tester, 'Settings');
        await TestUtils.scrollToText(tester, 'Delete all data');
        await TestUtils.tapText(tester, 'Delete all data');
        await TestUtils.tapText(tester, 'Confirm');
        await TestUtils.waitFor(tester, find.text('Re-enter PIN to confirm'));
        await TestUtils.enterPinDialog(tester, TestUtils.journeyPin);

        await tester.pump(const Duration(seconds: 2));
        await TestUtils.waitFor(tester, find.text('Create 6-digit PIN'));
      },
    );
  });
}
