@echo off
REM Bootstrap Flutter platform folders for bank-sms-analytics
where flutter >nul 2>&1
if %ERRORLEVEL% NEQ 0 (
  echo Flutter not found. Install from https://docs.flutter.dev/get-started/install/windows
  exit /b 1
)
cd /d "%~dp0"
flutter create --project-name bank_sms_analytics --org com.banksms .
flutter pub get
flutter test
echo.
echo Done. Run: flutter run
