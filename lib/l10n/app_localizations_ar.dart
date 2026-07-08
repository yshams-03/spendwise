// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'SpendWise';

  @override
  String get home => 'الرئيسية';

  @override
  String get transactions => 'المعاملات';

  @override
  String get analytics => 'التحليلات';

  @override
  String get settings => 'الإعدادات';

  @override
  String get thisMonth => 'هذا الشهر';

  @override
  String get todaySpending => 'اليوم';

  @override
  String get spentToday => 'مصروف اليوم';

  @override
  String transactionsToday(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count معاملات اليوم',
      one: 'معاملة واحدة اليوم',
    );
    return '$_temp0';
  }

  @override
  String get dayComparison => 'مقارنة بالأمس';

  @override
  String get totalSpent => 'إجمالي المصروف';

  @override
  String get totalIncome => 'إجمالي الدخل';

  @override
  String get netSavings => 'صافي الادخار';

  @override
  String get transactionCount => 'المعاملات';

  @override
  String get syncSms => 'مزامنة الرسائل';

  @override
  String get loadSamples => 'تحميل بيانات تجريبية';

  @override
  String get deleteAllData => 'حذف كل البيانات';

  @override
  String get exportAndDelete => 'تصدير وحذف';

  @override
  String get exportCsv => 'تصدير CSV';

  @override
  String get exportExcel => 'تصدير Excel';

  @override
  String get exportJson => 'تصدير JSON';

  @override
  String get darkMode => 'الوضع الداكن';

  @override
  String get biometricUnlock => 'فتح بالبصمة';

  @override
  String get enterPin => 'أدخل الرمز';

  @override
  String get createPin => 'أنشئ رمزًا من 6 أرقام';

  @override
  String get confirmPin => 'تأكيد الرمز';

  @override
  String get wrongPin => 'رمز خاطئ';

  @override
  String get pinMismatch => 'الرموز غير متطابقة';

  @override
  String get pinWipeWarning => 'محاولات فاشلة كثيرة. تم مسح جميع البيانات.';

  @override
  String get smsRationaleTitle => 'مطلوب الوصول للرسائل';

  @override
  String get smsRationaleBody =>
      'يقرأ SpendWise رسائل البنك على جهازك فقط. لا يتم إرسال أي بيانات لأي خادم.';

  @override
  String get openSettings => 'فتح الإعدادات';

  @override
  String get useSampleData => 'استخدام بيانات تجريبية';

  @override
  String get noTransactions => 'لا توجد معاملات بعد';

  @override
  String get noPermission => 'مطلوب إذن الرسائل';

  @override
  String get noSearchResults => 'لا توجد نتائج';

  @override
  String get search => 'بحث';

  @override
  String get category => 'الفئة';

  @override
  String get budget => 'الميزانية';

  @override
  String get about => 'حول التطبيق';

  @override
  String get privacyNote =>
      'كل المعالجة على هاتفك. لا يتم إرسال بيانات لأي خادم.';

  @override
  String get confirmDelete => 'تأكيد الحذف';

  @override
  String get reenterPin => 'أعد إدخال الرمز للتأكيد';

  @override
  String get cancel => 'إلغاء';

  @override
  String get confirm => 'تأكيد';

  @override
  String get clear => 'مسح';

  @override
  String get monthComparison => 'مقارنة بالشهر الماضي';

  @override
  String get topMerchants => 'أعلى التجار';

  @override
  String get spendingTrend => 'اتجاه الإنفاق';

  @override
  String get byCategory => 'حسب الفئة';

  @override
  String get last30Days => 'آخر 30 يومًا';

  @override
  String get pullToRefresh => 'اسحب للتحديث';

  @override
  String get rawSms => 'الرسالة الأصلية';

  @override
  String get parsedAt => 'وقت التحليل';

  @override
  String get bank => 'البنك';

  @override
  String get merchant => 'التاجر';

  @override
  String get amount => 'المبلغ';

  @override
  String get date => 'التاريخ';

  @override
  String get type => 'النوع';

  @override
  String get debit => 'خصم';

  @override
  String get credit => 'إيداع';

  @override
  String get unlock => 'فتح';

  @override
  String get useBiometric => 'استخدام البصمة';

  @override
  String get usePinInstead => 'فشلت البصمة. أدخل الرمز.';

  @override
  String get useFingerprint => 'استخدام البصمة';

  @override
  String get useFaceId => 'استخدام Face ID';

  @override
  String get biometricNotRecognized =>
      'لم تُتعرف البصمة. حاول مرة أخرى أو استخدم الرمز.';

  @override
  String get biometricLockedOut => 'تم قفل البصمة. استخدم الرمز للفتح.';

  @override
  String get biometricNotAvailable => 'البصمة غير متاحة. استخدم الرمز.';

  @override
  String get biometricNotAvailableOnDevice =>
      'فتح البصمة غير متاح على هذا الجهاز';

  @override
  String get biometricNotEnrolled =>
      'لا توجد بصمات مسجلة. انتقل إلى إعدادات النظام.';

  @override
  String get verifyPinForBiometric => 'أدخل الرمز لتفعيل فتح البصمة';

  @override
  String get biometricUnlockEnabled => 'تم تفعيل فتح البصمة';

  @override
  String get biometricEnableFailed => 'تعذر تفعيل فتح البصمة';

  @override
  String get security => 'الأمان';

  @override
  String get changePin => 'تغيير الرمز';

  @override
  String get autoLockAfter => 'قفل تلقائي بعد';

  @override
  String get autoLockNever => 'أبداً';

  @override
  String get lastSync => 'آخر مزامنة';

  @override
  String get syncNow => 'مزامنة الآن';

  @override
  String get resetSync => 'إعادة تعيين المزامنة';

  @override
  String get exportData => 'تصدير البيانات';

  @override
  String get syncingMessages => 'جاري مزامنة الرسائل...';

  @override
  String parsedTransactions(int count) {
    return 'تم تحليل $count معاملة';
  }

  @override
  String get welcomeSync => 'مرحباً! زامن رسائلك للبدء.';

  @override
  String get dataManagement => 'إدارة البيانات';

  @override
  String minutesAgo(int count) {
    return 'منذ $count دقيقة';
  }

  @override
  String get neverSynced => 'لم تتم المزامنة';

  @override
  String get currentPin => 'الرمز الحالي';

  @override
  String get newPin => 'رمز جديد';

  @override
  String budgetAlert80(String category) {
    return 'استخدمت 80% من ميزانية $category';
  }

  @override
  String budgetAlert100(String category) {
    return 'وصلت لحد ميزانية $category';
  }

  @override
  String get allTime => 'كل الوقت';

  @override
  String get loadMoreMonths => 'تحميل المزيد';

  @override
  String get viewFullReport => 'عرض التقرير الكامل';

  @override
  String get allTimeAnalyticsHint => 'إجماليات كل الوقت من الأشهر المحملة.';

  @override
  String get balanceNotAvailableForPeriod =>
      'بيانات الرصيد غير متاحة لهذه الفترة';

  @override
  String get welcomeSyncTitle => 'مرحباً! زامن رسائلك لعرض التحليلات.';

  @override
  String get welcomeSyncBody =>
      'استورد رسائل البنك من آخر سنة لفتح التحليلات الشهرية.';

  @override
  String get syncFullYear => 'مزامنة السنة كاملة';

  @override
  String get syncLast30Days => 'مزامنة آخر 30 يوماً';

  @override
  String get skipForNow => 'تخطي الآن';

  @override
  String get noBudgetSet => 'لا توجد ميزانية';

  @override
  String get customRange => 'نطاق مخصص';

  @override
  String get addNote => 'إضافة ملاحظة';

  @override
  String get editNote => 'تعديل الملاحظة';

  @override
  String get changeCategory => 'تغيير التصنيف';

  @override
  String get budgetRollover => 'ترحيل المبلغ غير المستخدم';

  @override
  String get budgetRolloverHint =>
      'إضافة المتبقي من الشهر الماضي إلى هذا الشهر';
}
