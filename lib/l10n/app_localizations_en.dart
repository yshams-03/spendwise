// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'SpendWise';

  @override
  String get home => 'Home';

  @override
  String get transactions => 'Transactions';

  @override
  String get analytics => 'Analytics';

  @override
  String get settings => 'Settings';

  @override
  String get thisMonth => 'This month';

  @override
  String get todaySpending => 'Today';

  @override
  String get spentToday => 'Spent today';

  @override
  String transactionsToday(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions today',
      one: '1 transaction today',
    );
    return '$_temp0';
  }

  @override
  String get dayComparison => 'vs yesterday';

  @override
  String get totalSpent => 'Total spent';

  @override
  String get totalIncome => 'Total income';

  @override
  String get netSavings => 'Net savings';

  @override
  String get transactionCount => 'Transactions';

  @override
  String get syncSms => 'Sync SMS inbox';

  @override
  String get loadSamples => 'Load sample messages';

  @override
  String get deleteAllData => 'Delete all data';

  @override
  String get exportAndDelete => 'Export & delete';

  @override
  String get exportCsv => 'Export CSV';

  @override
  String get exportExcel => 'Export Excel';

  @override
  String get exportJson => 'Export JSON';

  @override
  String get darkMode => 'Dark mode';

  @override
  String get biometricUnlock => 'Biometric unlock';

  @override
  String get enterPin => 'Enter PIN';

  @override
  String get createPin => 'Create 6-digit PIN';

  @override
  String get confirmPin => 'Confirm PIN';

  @override
  String get wrongPin => 'Wrong PIN';

  @override
  String get pinMismatch => 'PINs do not match';

  @override
  String get pinWipeWarning =>
      'Too many failed attempts. All data has been wiped.';

  @override
  String get smsRationaleTitle => 'SMS access needed';

  @override
  String get smsRationaleBody =>
      'SpendWise reads bank SMS only on your device to parse transactions. Nothing is sent to any server.';

  @override
  String get openSettings => 'Open settings';

  @override
  String get useSampleData => 'Use sample data';

  @override
  String get noTransactions => 'No transactions yet';

  @override
  String get noPermission => 'SMS permission required';

  @override
  String get noSearchResults => 'No results found';

  @override
  String get search => 'Search';

  @override
  String get category => 'Category';

  @override
  String get budget => 'Budget';

  @override
  String get about => 'About';

  @override
  String get privacyNote =>
      'All parsing happens on your phone. No data is sent to any server.';

  @override
  String get confirmDelete => 'Confirm deletion';

  @override
  String get reenterPin => 'Re-enter PIN to confirm';

  @override
  String get cancel => 'Cancel';

  @override
  String get confirm => 'Confirm';

  @override
  String get clear => 'Clear';

  @override
  String get monthComparison => 'vs last month';

  @override
  String get topMerchants => 'Top merchants';

  @override
  String get spendingTrend => 'Spending trend';

  @override
  String get byCategory => 'By category';

  @override
  String get last30Days => 'Last 30 days';

  @override
  String get pullToRefresh => 'Pull to refresh';

  @override
  String get rawSms => 'Raw SMS';

  @override
  String get parsedAt => 'Parsed at';

  @override
  String get bank => 'Bank';

  @override
  String get merchant => 'Merchant';

  @override
  String get amount => 'Amount';

  @override
  String get date => 'Date';

  @override
  String get type => 'Type';

  @override
  String get debit => 'Debit';

  @override
  String get credit => 'Credit';

  @override
  String get unlock => 'Unlock';

  @override
  String get useBiometric => 'Use biometric';

  @override
  String get usePinInstead => 'Biometric failed. Enter your PIN.';

  @override
  String get useFingerprint => 'Use fingerprint';

  @override
  String get useFaceId => 'Use Face ID';

  @override
  String get biometricNotRecognized =>
      'Fingerprint not recognized. Try again or use PIN.';

  @override
  String get biometricLockedOut => 'Biometric locked out. Use PIN to unlock.';

  @override
  String get biometricNotAvailable => 'Biometrics not available. Use PIN.';

  @override
  String get biometricNotAvailableOnDevice =>
      'Biometric unlock not available on this device';

  @override
  String get biometricNotEnrolled =>
      'No fingerprints enrolled. Go to system Settings.';

  @override
  String get verifyPinForBiometric =>
      'Verify your PIN to enable biometric unlock';

  @override
  String get biometricUnlockEnabled => 'Biometric unlock enabled';

  @override
  String get biometricEnableFailed => 'Could not enable biometric unlock';

  @override
  String get security => 'Security';

  @override
  String get changePin => 'Change PIN';

  @override
  String get autoLockAfter => 'Auto-lock after';

  @override
  String get autoLockNever => 'Never';

  @override
  String get lastSync => 'Last sync';

  @override
  String get syncNow => 'Sync now';

  @override
  String get resetSync => 'Reset sync';

  @override
  String get exportData => 'Export data';

  @override
  String get syncingMessages => 'Syncing messages...';

  @override
  String parsedTransactions(int count) {
    return 'Parsed $count transactions';
  }

  @override
  String get welcomeSync => 'Welcome! Sync your SMS to get started.';

  @override
  String get dataManagement => 'Data management';

  @override
  String minutesAgo(int count) {
    return '$count minutes ago';
  }

  @override
  String get neverSynced => 'Never synced';

  @override
  String get currentPin => 'Current PIN';

  @override
  String get newPin => 'New PIN';

  @override
  String budgetAlert80(String category) {
    return 'You\'ve used 80% of your $category budget';
  }

  @override
  String budgetAlert100(String category) {
    return 'You\'ve reached your $category budget limit';
  }

  @override
  String get allTime => 'All time';

  @override
  String get loadMoreMonths => 'Load more';

  @override
  String get viewFullReport => 'View full report';

  @override
  String get allTimeAnalyticsHint => 'All-time totals from loaded months.';

  @override
  String get balanceNotAvailableForPeriod =>
      'Balance data not available for this period';

  @override
  String get welcomeSyncTitle =>
      'Welcome! Sync your SMS history to see analytics.';

  @override
  String get welcomeSyncBody =>
      'Import bank SMS from the last year to unlock monthly insights.';

  @override
  String get syncFullYear => 'Sync full year';

  @override
  String get syncLast30Days => 'Sync last 30 days';

  @override
  String get skipForNow => 'Skip for now';

  @override
  String get noBudgetSet => 'no budget set';

  @override
  String get customRange => 'Custom range';

  @override
  String get addNote => 'Add note';

  @override
  String get editNote => 'Edit note';

  @override
  String get changeCategory => 'Change category';

  @override
  String get budgetRollover => 'Roll over unused amount';

  @override
  String get budgetRolloverHint =>
      'Add last month\'s leftover budget to this month';
}
