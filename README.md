# Bank SMS Analytics

Android app that reads bank SMS messages on-device and shows spending analytics.

Supports two message formats:
- **English bank** (hotline 19700): debit card purchases and IPN transfers
- **Arabic bank** (hotline 19623): card debits and instant transfers

## Features

- Parse bank SMS automatically (Android)
- Monthly spending total
- 7-day spending chart
- Top merchants and category breakdown
- All data stays on your phone

## Setup

### 1. Install Flutter

https://docs.flutter.dev/get-started/install/windows

Verify:

```powershell
flutter doctor
```

### 2. Generate platform files (first time only)

From this folder:

```powershell
cd "C:\Users\yassi\Downloads\spend app"
flutter create --project-name bank_sms_analytics --org com.banksms .
```

This fills in Gradle wrapper and launcher icons. Your custom `AndroidManifest.xml` already includes SMS permissions — re-merge if `flutter create` overwrites it.

### 3. Install dependencies

```powershell
flutter pub get
```

### 4. Run tests

```powershell
flutter test
```

### 5. Run on Android device

Connect a phone with USB debugging enabled:

```powershell
flutter run
```

Grant **SMS** permission when prompted, then go to **Settings → Sync SMS inbox**.

### Demo without SMS

**Settings → Load sample messages** imports the example messages you provided.

## Project structure

```
lib/
  parsers/          # Bank1 (EN) and Bank2 (AR) regex parsers
  services/         # SMS sync + repository
  db/               # SQLite storage
  screens/          # Home, transactions, analytics, settings
test/
  parsers_test.dart # Parser unit tests
```

## Privacy

- Parsing runs entirely on-device
- No network calls for transaction data
- Optional sender filters in Settings

## Play Store note

Google restricts `READ_SMS` for Play Store apps. This build is intended for personal/sideloaded use. For Play Store distribution you would need a different approach (e.g. manual CSV import).

## Customization

- Add bank sender numbers in **Settings → Sender filters** (e.g. `CIB,19623`)
- Extend parsers in `lib/parsers/bank1_parser.dart` and `bank2_parser.dart`
- Add merchant rules in `lib/parsers/merchant_normalizer.dart`
