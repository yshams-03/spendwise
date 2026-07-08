import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en')
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'SpendWise'**
  String get appTitle;

  /// No description provided for @home.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get home;

  /// No description provided for @transactions.
  ///
  /// In en, this message translates to:
  /// **'Transactions'**
  String get transactions;

  /// No description provided for @analytics.
  ///
  /// In en, this message translates to:
  /// **'Analytics'**
  String get analytics;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @thisMonth.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get thisMonth;

  /// No description provided for @todaySpending.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get todaySpending;

  /// No description provided for @spentToday.
  ///
  /// In en, this message translates to:
  /// **'Spent today'**
  String get spentToday;

  /// No description provided for @transactionsToday.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transaction today} other{{count} transactions today}}'**
  String transactionsToday(int count);

  /// No description provided for @dayComparison.
  ///
  /// In en, this message translates to:
  /// **'vs yesterday'**
  String get dayComparison;

  /// No description provided for @totalSpent.
  ///
  /// In en, this message translates to:
  /// **'Total spent'**
  String get totalSpent;

  /// No description provided for @totalIncome.
  ///
  /// In en, this message translates to:
  /// **'Total income'**
  String get totalIncome;

  /// No description provided for @netSavings.
  ///
  /// In en, this message translates to:
  /// **'Net savings'**
  String get netSavings;

  /// No description provided for @transactionCount.
  ///
  /// In en, this message translates to:
  /// **'Transactions'**
  String get transactionCount;

  /// No description provided for @syncSms.
  ///
  /// In en, this message translates to:
  /// **'Sync SMS inbox'**
  String get syncSms;

  /// No description provided for @loadSamples.
  ///
  /// In en, this message translates to:
  /// **'Load sample messages'**
  String get loadSamples;

  /// No description provided for @deleteAllData.
  ///
  /// In en, this message translates to:
  /// **'Delete all data'**
  String get deleteAllData;

  /// No description provided for @exportAndDelete.
  ///
  /// In en, this message translates to:
  /// **'Export & delete'**
  String get exportAndDelete;

  /// No description provided for @exportCsv.
  ///
  /// In en, this message translates to:
  /// **'Export CSV'**
  String get exportCsv;

  /// No description provided for @exportExcel.
  ///
  /// In en, this message translates to:
  /// **'Export Excel'**
  String get exportExcel;

  /// No description provided for @exportJson.
  ///
  /// In en, this message translates to:
  /// **'Export JSON'**
  String get exportJson;

  /// No description provided for @darkMode.
  ///
  /// In en, this message translates to:
  /// **'Dark mode'**
  String get darkMode;

  /// No description provided for @biometricUnlock.
  ///
  /// In en, this message translates to:
  /// **'Biometric unlock'**
  String get biometricUnlock;

  /// No description provided for @enterPin.
  ///
  /// In en, this message translates to:
  /// **'Enter PIN'**
  String get enterPin;

  /// No description provided for @createPin.
  ///
  /// In en, this message translates to:
  /// **'Create 6-digit PIN'**
  String get createPin;

  /// No description provided for @confirmPin.
  ///
  /// In en, this message translates to:
  /// **'Confirm PIN'**
  String get confirmPin;

  /// No description provided for @wrongPin.
  ///
  /// In en, this message translates to:
  /// **'Wrong PIN'**
  String get wrongPin;

  /// No description provided for @pinMismatch.
  ///
  /// In en, this message translates to:
  /// **'PINs do not match'**
  String get pinMismatch;

  /// No description provided for @pinWipeWarning.
  ///
  /// In en, this message translates to:
  /// **'Too many failed attempts. All data has been wiped.'**
  String get pinWipeWarning;

  /// No description provided for @smsRationaleTitle.
  ///
  /// In en, this message translates to:
  /// **'SMS access needed'**
  String get smsRationaleTitle;

  /// No description provided for @smsRationaleBody.
  ///
  /// In en, this message translates to:
  /// **'SpendWise reads bank SMS only on your device to parse transactions. Nothing is sent to any server.'**
  String get smsRationaleBody;

  /// No description provided for @openSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get openSettings;

  /// No description provided for @useSampleData.
  ///
  /// In en, this message translates to:
  /// **'Use sample data'**
  String get useSampleData;

  /// No description provided for @noTransactions.
  ///
  /// In en, this message translates to:
  /// **'No transactions yet'**
  String get noTransactions;

  /// No description provided for @noPermission.
  ///
  /// In en, this message translates to:
  /// **'SMS permission required'**
  String get noPermission;

  /// No description provided for @noSearchResults.
  ///
  /// In en, this message translates to:
  /// **'No results found'**
  String get noSearchResults;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @category.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get category;

  /// No description provided for @budget.
  ///
  /// In en, this message translates to:
  /// **'Budget'**
  String get budget;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @privacyNote.
  ///
  /// In en, this message translates to:
  /// **'All parsing happens on your phone. No data is sent to any server.'**
  String get privacyNote;

  /// No description provided for @confirmDelete.
  ///
  /// In en, this message translates to:
  /// **'Confirm deletion'**
  String get confirmDelete;

  /// No description provided for @reenterPin.
  ///
  /// In en, this message translates to:
  /// **'Re-enter PIN to confirm'**
  String get reenterPin;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @monthComparison.
  ///
  /// In en, this message translates to:
  /// **'vs last month'**
  String get monthComparison;

  /// No description provided for @topMerchants.
  ///
  /// In en, this message translates to:
  /// **'Top merchants'**
  String get topMerchants;

  /// No description provided for @spendingTrend.
  ///
  /// In en, this message translates to:
  /// **'Spending trend'**
  String get spendingTrend;

  /// No description provided for @byCategory.
  ///
  /// In en, this message translates to:
  /// **'By category'**
  String get byCategory;

  /// No description provided for @last30Days.
  ///
  /// In en, this message translates to:
  /// **'Last 30 days'**
  String get last30Days;

  /// No description provided for @pullToRefresh.
  ///
  /// In en, this message translates to:
  /// **'Pull to refresh'**
  String get pullToRefresh;

  /// No description provided for @rawSms.
  ///
  /// In en, this message translates to:
  /// **'Raw SMS'**
  String get rawSms;

  /// No description provided for @parsedAt.
  ///
  /// In en, this message translates to:
  /// **'Parsed at'**
  String get parsedAt;

  /// No description provided for @bank.
  ///
  /// In en, this message translates to:
  /// **'Bank'**
  String get bank;

  /// No description provided for @merchant.
  ///
  /// In en, this message translates to:
  /// **'Merchant'**
  String get merchant;

  /// No description provided for @amount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get amount;

  /// No description provided for @date.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get date;

  /// No description provided for @type.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get type;

  /// No description provided for @debit.
  ///
  /// In en, this message translates to:
  /// **'Debit'**
  String get debit;

  /// No description provided for @credit.
  ///
  /// In en, this message translates to:
  /// **'Credit'**
  String get credit;

  /// No description provided for @unlock.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get unlock;

  /// No description provided for @useBiometric.
  ///
  /// In en, this message translates to:
  /// **'Use biometric'**
  String get useBiometric;

  /// No description provided for @usePinInstead.
  ///
  /// In en, this message translates to:
  /// **'Biometric failed. Enter your PIN.'**
  String get usePinInstead;

  /// No description provided for @useFingerprint.
  ///
  /// In en, this message translates to:
  /// **'Use fingerprint'**
  String get useFingerprint;

  /// No description provided for @useFaceId.
  ///
  /// In en, this message translates to:
  /// **'Use Face ID'**
  String get useFaceId;

  /// No description provided for @biometricNotRecognized.
  ///
  /// In en, this message translates to:
  /// **'Fingerprint not recognized. Try again or use PIN.'**
  String get biometricNotRecognized;

  /// No description provided for @biometricLockedOut.
  ///
  /// In en, this message translates to:
  /// **'Biometric locked out. Use PIN to unlock.'**
  String get biometricLockedOut;

  /// No description provided for @biometricNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'Biometrics not available. Use PIN.'**
  String get biometricNotAvailable;

  /// No description provided for @biometricNotAvailableOnDevice.
  ///
  /// In en, this message translates to:
  /// **'Biometric unlock not available on this device'**
  String get biometricNotAvailableOnDevice;

  /// No description provided for @biometricNotEnrolled.
  ///
  /// In en, this message translates to:
  /// **'No fingerprints enrolled. Go to system Settings.'**
  String get biometricNotEnrolled;

  /// No description provided for @verifyPinForBiometric.
  ///
  /// In en, this message translates to:
  /// **'Verify your PIN to enable biometric unlock'**
  String get verifyPinForBiometric;

  /// No description provided for @biometricUnlockEnabled.
  ///
  /// In en, this message translates to:
  /// **'Biometric unlock enabled'**
  String get biometricUnlockEnabled;

  /// No description provided for @biometricEnableFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not enable biometric unlock'**
  String get biometricEnableFailed;

  /// No description provided for @security.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get security;

  /// No description provided for @changePin.
  ///
  /// In en, this message translates to:
  /// **'Change PIN'**
  String get changePin;

  /// No description provided for @autoLockAfter.
  ///
  /// In en, this message translates to:
  /// **'Auto-lock after'**
  String get autoLockAfter;

  /// No description provided for @autoLockNever.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get autoLockNever;

  /// No description provided for @lastSync.
  ///
  /// In en, this message translates to:
  /// **'Last sync'**
  String get lastSync;

  /// No description provided for @syncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get syncNow;

  /// No description provided for @resetSync.
  ///
  /// In en, this message translates to:
  /// **'Reset sync'**
  String get resetSync;

  /// No description provided for @exportData.
  ///
  /// In en, this message translates to:
  /// **'Export data'**
  String get exportData;

  /// No description provided for @syncingMessages.
  ///
  /// In en, this message translates to:
  /// **'Syncing messages...'**
  String get syncingMessages;

  /// No description provided for @parsedTransactions.
  ///
  /// In en, this message translates to:
  /// **'Parsed {count} transactions'**
  String parsedTransactions(int count);

  /// No description provided for @welcomeSync.
  ///
  /// In en, this message translates to:
  /// **'Welcome! Sync your SMS to get started.'**
  String get welcomeSync;

  /// No description provided for @dataManagement.
  ///
  /// In en, this message translates to:
  /// **'Data management'**
  String get dataManagement;

  /// No description provided for @minutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{count} minutes ago'**
  String minutesAgo(int count);

  /// No description provided for @neverSynced.
  ///
  /// In en, this message translates to:
  /// **'Never synced'**
  String get neverSynced;

  /// No description provided for @currentPin.
  ///
  /// In en, this message translates to:
  /// **'Current PIN'**
  String get currentPin;

  /// No description provided for @newPin.
  ///
  /// In en, this message translates to:
  /// **'New PIN'**
  String get newPin;

  /// No description provided for @budgetAlert80.
  ///
  /// In en, this message translates to:
  /// **'You\'ve used 80% of your {category} budget'**
  String budgetAlert80(String category);

  /// No description provided for @budgetAlert100.
  ///
  /// In en, this message translates to:
  /// **'You\'ve reached your {category} budget limit'**
  String budgetAlert100(String category);

  /// No description provided for @allTime.
  ///
  /// In en, this message translates to:
  /// **'All time'**
  String get allTime;

  /// No description provided for @loadMoreMonths.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get loadMoreMonths;

  /// No description provided for @viewFullReport.
  ///
  /// In en, this message translates to:
  /// **'View full report'**
  String get viewFullReport;

  /// No description provided for @allTimeAnalyticsHint.
  ///
  /// In en, this message translates to:
  /// **'All-time totals from loaded months.'**
  String get allTimeAnalyticsHint;

  /// No description provided for @balanceNotAvailableForPeriod.
  ///
  /// In en, this message translates to:
  /// **'Balance data not available for this period'**
  String get balanceNotAvailableForPeriod;

  /// No description provided for @welcomeSyncTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome! Sync your SMS history to see analytics.'**
  String get welcomeSyncTitle;

  /// No description provided for @welcomeSyncBody.
  ///
  /// In en, this message translates to:
  /// **'Import bank SMS from the last year to unlock monthly insights.'**
  String get welcomeSyncBody;

  /// No description provided for @syncFullYear.
  ///
  /// In en, this message translates to:
  /// **'Sync full year'**
  String get syncFullYear;

  /// No description provided for @syncLast30Days.
  ///
  /// In en, this message translates to:
  /// **'Sync last 30 days'**
  String get syncLast30Days;

  /// No description provided for @skipForNow.
  ///
  /// In en, this message translates to:
  /// **'Skip for now'**
  String get skipForNow;

  /// No description provided for @noBudgetSet.
  ///
  /// In en, this message translates to:
  /// **'no budget set'**
  String get noBudgetSet;

  /// No description provided for @customRange.
  ///
  /// In en, this message translates to:
  /// **'Custom range'**
  String get customRange;

  /// No description provided for @addNote.
  ///
  /// In en, this message translates to:
  /// **'Add note'**
  String get addNote;

  /// No description provided for @editNote.
  ///
  /// In en, this message translates to:
  /// **'Edit note'**
  String get editNote;

  /// No description provided for @changeCategory.
  ///
  /// In en, this message translates to:
  /// **'Change category'**
  String get changeCategory;

  /// No description provided for @budgetRollover.
  ///
  /// In en, this message translates to:
  /// **'Roll over unused amount'**
  String get budgetRollover;

  /// No description provided for @budgetRolloverHint.
  ///
  /// In en, this message translates to:
  /// **'Add last month\'s leftover budget to this month'**
  String get budgetRolloverHint;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
