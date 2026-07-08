import 'dart:async';
import 'dart:io';

import 'package:animations/animations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlcipher_flutter_libs/sqlcipher_flutter_libs.dart';

import 'l10n/app_localizations.dart';
import 'db/bank_sender_repository.dart';
import 'db/database_helper.dart';
import 'screens/analytics_screen.dart';
import 'screens/home_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/transactions_screen.dart';
import 'security/auth_service.dart';
import '../screens/pin_setup_screen.dart';
import '../screens/lock_screen.dart';
import 'services/balance_service.dart';
import 'services/budget_service.dart';
import 'services/error_logger.dart';
import 'services/daily_limit_service.dart';
import 'services/export_service.dart';
import 'services/monthly_analytics_service.dart';
import 'services/notification_service.dart';
import 'services/sms_service.dart';
import 'services/startup_sync.dart';
import 'services/sync_preferences.dart';
import 'services/theme_service.dart';
import 'services/transaction_repository.dart';
import 'test_support/integration_test_hooks.dart';
import 'theme/app_theme.dart';
import 'utils/haptics.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

Future<void> _wipeForIntegrationTests() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.clear();
  await const FlutterSecureStorage().deleteAll();
  try {
    await DatabaseHelper.instance.close();
  } catch (_) {}
  await DatabaseHelper.instance.wipeDatabaseFile();
}

Future<void> bootstrapSpendWise() async {
  WidgetsFlutterBinding.ensureInitialized();
  await applyWorkaroundToOpenSqlCipherOnOldAndroidVersions();
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    ErrorLogger.instance.log(details.exception, details.stack);
  };
  await NotificationService.instance.initialize();
}

void main() {
  runZonedGuarded(() async {
    if (IntegrationTestHooks.isTestMode) {
      await _wipeForIntegrationTests();
    }
    await bootstrapSpendWise();
    runApp(const SpendWiseApp());
  }, (error, stack) {
    ErrorLogger.instance.log(error, stack);
  });
}

class SpendWiseApp extends StatefulWidget {
  const SpendWiseApp({super.key});

  @override
  State<SpendWiseApp> createState() => _SpendWiseAppState();
}

class _SpendWiseAppState extends State<SpendWiseApp> with WidgetsBindingObserver {
  final _authService = AuthService();
  final _repository = TransactionRepository();
  final _bankSenderRepository = BankSenderRepository();
  final _balanceService = BalanceService();
  final _budgetService = BudgetService();
  late final _smsService = SmsService(bankSenderRepository: _bankSenderRepository);
  final _syncPrefs = SyncPreferences();
  final _monthlyAnalytics = MonthlyAnalyticsService();
  final _dailyLimitService = DailyLimitService();
  final _exportService = ExportService();
  final _themeService = ThemeService();
  final ValueNotifier<ThemeMode> _themeModeNotifier =
      ValueNotifier(ThemeMode.system);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (IntegrationTestHooks.isTestMode) {
      IntegrationTestHooks.instance.registerAuthService(_authService);
    }
    _authService.initialize();
    _loadTheme();
    _loadAutoLock();
  }

  Future<void> _loadAutoLock() async {
    final minutes = await _syncPrefs.autoLockMinutes();
    _authService.autoLockDuration =
        minutes == 0 ? Duration.zero : Duration(minutes: minutes);
  }

  Future<void> _loadTheme() async {
    final mode = await _themeService.getThemeMode();
    if (!mounted) return;
    _themeModeNotifier.value = mode;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _authService.dispose();
    _themeModeNotifier.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _authService.onAppPaused();
    } else if (state == AppLifecycleState.resumed) {
      _authService.onAppResumed();
    } else if (state == AppLifecycleState.detached) {
      _authService.clearCachedPassphrase();
    }
  }

  void _onAutoLockChanged(Duration duration) {
    _authService.autoLockDuration = duration;
  }

  void _onThemeChanged(ThemeMode mode) {
    _themeService.setThemeMode(mode);
    _themeModeNotifier.value = mode;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _authService,
      builder: (context, _) {
        return ValueListenableBuilder<ThemeMode>(
          valueListenable: _themeModeNotifier,
          builder: (context, mode, _) {
            return MaterialApp(
              navigatorKey: navigatorKey,
              title: 'SpendWise',
              debugShowCheckedModeBanner: false,
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: mode,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              home: _buildHome(mode),
            );
          },
        );
      },
    );
  }

  Widget _buildHome(ThemeMode themeMode) {
    switch (_authService.state) {
      case AuthState.checking:
        return Scaffold(
          backgroundColor: AppColors.background,
          body: const Center(child: CircularProgressIndicator()),
        );
      case AuthState.needsSetup:
        return PinSetupScreen(authService: _authService);
      case AuthState.locked:
        return LockScreen(authService: _authService);
      case AuthState.unlocked:
        return AppShell(
          repository: _repository,
          smsService: _smsService,
          bankSenderRepository: _bankSenderRepository,
          balanceService: _balanceService,
          budgetService: _budgetService,
          authService: _authService,
          monthlyAnalytics: _monthlyAnalytics,
          dailyLimitService: _dailyLimitService,
          exportService: _exportService,
          syncPrefs: _syncPrefs,
          themeMode: themeMode,
          onThemeModeChanged: _onThemeChanged,
          onAutoLockChanged: _onAutoLockChanged,
        );
    }
  }
}

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.repository,
    required this.smsService,
    required this.bankSenderRepository,
    required this.balanceService,
    required this.budgetService,
    required this.authService,
    required this.monthlyAnalytics,
    required this.dailyLimitService,
    required this.exportService,
    required this.syncPrefs,
    required this.themeMode,
    required this.onThemeModeChanged,
    required this.onAutoLockChanged,
  });

  final TransactionRepository repository;
  final SmsService smsService;
  final BankSenderRepository bankSenderRepository;
  final BalanceService balanceService;
  final BudgetService budgetService;
  final AuthService authService;
  final MonthlyAnalyticsService monthlyAnalytics;
  final DailyLimitService dailyLimitService;
  final ExportService exportService;
  final SyncPreferences syncPrefs;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final ValueChanged<Duration> onAutoLockChanged;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  int _tab = 0;
  int _refreshToken = 0;
  int? _analyticsYear;
  int? _analyticsMonth;
  bool _autoSyncRunning = false;
  DateTime? _lastAutoSyncAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _runAutoSync());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _runAutoSync(isResume: true);
    }
  }

  Future<void> _runAutoSync({bool isResume = false}) async {
    if (_autoSyncRunning || !Platform.isAndroid) return;

    if (isResume && _lastAutoSyncAt != null) {
      final since = DateTime.now().difference(_lastAutoSyncAt!);
      if (since.inMinutes < 2) return;
    }

    _autoSyncRunning = true;
    final result = await StartupSync.runIfPermitted(
      smsService: widget.smsService,
      budgetService: widget.budgetService,
      dailyLimitService: widget.dailyLimitService,
      repository: widget.repository,
      monthlyAnalytics: widget.monthlyAnalytics,
      syncPrefs: widget.syncPrefs,
    );
    _autoSyncRunning = false;
    if (!mounted) return;

    if (result != null) {
      _lastAutoSyncAt = DateTime.now();
      if (result.ok) {
        _refreshAll();
        if (result.saved > 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Synced ${result.saved} new transaction${result.saved == 1 ? '' : 's'}',
              ),
            ),
          );
        }
      }
    }
  }

  void _refreshAll() {
    widget.authService.touchActivity();
    widget.monthlyAnalytics.invalidateCache();
    widget.repository.invalidateCache();
    setState(() => _refreshToken++);
  }

  void _openAnalytics({int? year, int? month}) {
    setState(() {
      _analyticsYear = year;
      _analyticsMonth = month;
      _tab = 2;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    final pages = [
      HomeScreen(
        key: ValueKey('home-$_refreshToken'),
        repository: widget.repository,
        bankSenderRepository: widget.bankSenderRepository,
        balanceService: widget.balanceService,
        budgetService: widget.budgetService,
        smsService: widget.smsService,
        authService: widget.authService,
        syncPrefs: widget.syncPrefs,
        monthlyAnalytics: widget.monthlyAnalytics,
        dailyLimitService: widget.dailyLimitService,
        onOpenTransactions: () => setState(() => _tab = 1),
        onOpenAnalytics: () => _openAnalytics(),
        onOpenAnalyticsMonth: (year, month) =>
            _openAnalytics(year: year, month: month),
        onOpenSettings: () => setState(() => _tab = 3),
        onDataChanged: _refreshAll,
      ),
      TransactionsScreen(
        key: ValueKey('tx-$_refreshToken'),
        repository: widget.repository,
        bankSenderRepository: widget.bankSenderRepository,
      ),
      AnalyticsScreen(
        key: ValueKey('analytics-$_refreshToken-$_analyticsYear-$_analyticsMonth'),
        analyticsService: widget.monthlyAnalytics,
        exportService: widget.exportService,
        initialYear: _analyticsYear,
        initialMonth: _analyticsMonth,
      ),
      SettingsScreen(
        smsService: widget.smsService,
        repository: widget.repository,
        bankSenderRepository: widget.bankSenderRepository,
        authService: widget.authService,
        onDataChanged: _refreshAll,
        themeMode: widget.themeMode,
        onThemeModeChanged: widget.onThemeModeChanged,
        onAutoLockChanged: widget.onAutoLockChanged,
        budgetService: widget.budgetService,
        dailyLimitService: widget.dailyLimitService,
      ),
    ];

    return GestureDetector(
      onTap: widget.authService.touchActivity,
      onPanDown: (_) => widget.authService.touchActivity(),
      child: Scaffold(
        body: PageTransitionSwitcher(
          duration: const Duration(milliseconds: 150),
          transitionBuilder: (child, animation, secondaryAnimation) {
            return FadeThroughTransition(
              animation: animation,
              secondaryAnimation: secondaryAnimation,
              child: child,
            );
          },
          child: KeyedSubtree(
            key: ValueKey<int>(_tab),
            child: pages[_tab],
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (index) {
            AppHaptics.selection();
            widget.authService.touchActivity();
            setState(() => _tab = index);
          },
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.dashboard_outlined),
              selectedIcon: const Icon(Icons.dashboard),
              label: l10n.home,
            ),
            NavigationDestination(
              icon: const Icon(Icons.receipt_long_outlined),
              selectedIcon: const Icon(Icons.receipt_long),
              label: l10n.transactions,
            ),
            NavigationDestination(
              icon: const Icon(Icons.pie_chart_outline),
              selectedIcon: const Icon(Icons.pie_chart),
              label: l10n.analytics,
            ),
            NavigationDestination(
              icon: const Icon(Icons.settings_outlined),
              selectedIcon: const Icon(Icons.settings),
              label: l10n.settings,
            ),
          ],
        ),
      ),
    );
  }
}
