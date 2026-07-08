# SpendWise — Production Progress

Last updated: 2026-07-08

## Status at a glance

| Area | Status |
|------|--------|
| Tests | **132/132 passing** |
| DB schema | v9 (daily_limits, transactions + notes, user_merchant_categories, budget rollover) |
| Release APK | Signed arm64 **29.6 MB** — sideload-ready (rebuild with `flutter build apk --release --split-per-abi`) |
| Device | Verified on Samsung **SM S938B** (Android 16) |

---

## Module 1 — Security & Privacy ✅

- [x] SQLCipher encrypted SQLite (`sqflite_sqlcipher` + `sqlcipher_flutter_libs`)
- [x] 6-digit PIN setup on first launch (`PinSetupScreen`)
- [x] PBKDF2-HMAC-SHA256 PIN hash via `pointycastle`
- [x] Secrets in `flutter_secure_storage` (salt, hash, DB passphrase)
- [x] DB key derived from PIN + salt
- [x] 5 failed PIN attempts → wipe all data + reset
- [x] Biometric unlock (`local_auth`) with PIN fallback
- [x] **Biometric enable requires PIN verification** (`Settings` → toggle prompts current PIN)
- [x] **Cached DB passphrase cleared on lock** (biometric session safety)
- [x] Lock screen on resume after configurable auto-lock (default 2 min)
- [x] Delete All Data with PIN re-entry
- [x] Export & Delete with PIN confirmation

**Key files:** `lib/security/`, `lib/db/database_helper.dart`

---

## Module 2 — SMS Sync ✅

- [x] `SenderNormalizer` — strips `+20`, `002`, spaces; maps bank aliases (CIB, NBE, QNB, …)
- [x] `SenderAddressNormalizer` — shortcode tail matching (`+2019700` ↔ `19700`)
- [x] **Inbox sender label matching** — matches `CIB`, provider names, not just numeric shortcodes
- [x] **Body fallback** — matches bank SMS when body contains `19700` / `19623`
- [x] **Bank display name from SMS provider** — `bank_name` on transactions uses inbox sender field
- [x] Permission state machine in `SmsService`
- [x] Custom rationale dialog before system permission
- [x] Permanently denied → open settings + sample data fallback (debug only)
- [x] **Three sync modes** — `incremental` (new SMS), `deep` (12-month lookback), `quick` (last 30 days)
- [x] **`recommendedSyncMode()`** — deep until first full-year import completes, then incremental
- [x] Incremental sync via `sync_metadata.last_sync_timestamp`
- [x] **12-month lookback** (365 days) + up to **10,000** bank SMS per sync
- [x] **`first_sync_completed` + `deepest_sync_timestamp`** in `sync_metadata` (schema v7) for deep-sync resume
- [x] `sms_hash` UNIQUE constraint for deduplication
- [x] Background parsing via `compute()` with inline fallback on failure
- [x] Built-in active senders: CIB (`19700`), Arabic Bank (`19623`)
- [x] Manage Banks screen — add custom senders, toggle active, auto-detect parser
- [x] **Welcome sync card on Home** — “Sync full year” + “Sync last 30 days” for first-time users
- [x] **Auto sync on startup** — incremental sync after unlock when SMS permission is granted; also on resume (2 min debounce)

**Key files:** `lib/services/sms_service.dart`, `lib/db/bank_sender_repository.dart`, `lib/utils/sender_normalizer.dart`

---

## Module 3 — Bank Parsers & Balances ✅

| Parser | Bank | Status |
|--------|------|--------|
| `CibParser` | CIB (19700) | ✅ purchase, ATM, online, refund, bill, IPN |
| `Bank2Parser` | Arabic Bank (19623) | ✅ Arabic debit/transfer |
| `NbeParser` | NBE | ✅ purchase, salary, transfer |
| `QnbParser` | QNB | ✅ purchase, cashback |
| `AlexBankParser` | AlexBank | ✅ purchase |
| `BanqueMisrParser` | Banque Misr | ✅ purchase, transfer |
| `FawryParser` | Fawry | ✅ bill payment |
| `VodafoneCashParser` | Vodafone Cash | ✅ debit/credit |
| `InstaPayParser` | InstaPay | ✅ sent/received |

- [x] `MerchantNormalizer` — 100+ merchants, fuzzy match (Levenshtein ≤ 2)
- [x] Arabic → English display names
- [x] **Balance extraction** — `available_balance`, `card_or_account` from SMS
- [x] **Balance cards** on Home — per-card + total net worth
- [x] **Balance trend chart** on Analytics tab (per selected month)

**Key files:** `lib/parsers/`, `lib/services/balance_service.dart`

---

## Module 4 — Analytics, Budgets & Today ✅

### Home dashboard
- [x] Balance cards (horizontal scroll) + total net worth
- [x] **Welcome sync card** — full-year or 30-day import (dismissible)
- [x] **Daily allowance card** — period label, base/spent/remaining, progress bar, reset-day celebration; tap → detail screen
- [x] **Today’s spending** — amount, transaction count, vs yesterday %
- [x] **Month preview card** — spent vs budget total; tap → Analytics for current month
- [x] This month summary — spent, income, net savings, transaction count
- [x] Month-over-month % change with trend arrow
- [x] Budget progress bars (green → amber → red → purple over-budget)
- [x] Quick actions: Sync SMS, Export, Budget
- [x] Recent transactions (last 5) + View All
- [x] Pie chart (category), line chart (30-day trend), bar chart (top merchants)

### Analytics tab (redesigned)
- [x] **Month picker chips** — horizontal scroll of months with transaction data
- [x] **Custom range** — date picker for mid-month periods (e.g. Jul 1–15)
- [x] **All time** chip — aggregated categories + merchants across all loaded months
- [x] **Load more months** — paginated month list (12 at a time)
- [x] Per-month summary grid — spent, income, net savings, transaction count
- [x] **Month-over-month comparison card** (vs previous month)
- [x] Category pie + merchant list for selected month or all time
- [x] **Balance trend** for selected month (empty state when SMS had no balance)
- [x] **View full report** → `MonthDetailScreen`

### Month Detail screen (new)
- [x] Full-month stats — spent, income, category breakdown with %
- [x] **Daily activity** — transactions grouped by day
- [x] **Export month to CSV** via share sheet

### Budgeting
- [x] 8 default categories (Food, Transport, Shopping, Bills, …)
- [x] `BudgetSetupScreen` — limits via numpad, active toggles, last-month hints, **rollover toggle**
- [x] `BudgetService` — monthly spend per category, 80%/100% alert dedup, **optional rollover from prior month**
- [x] Category override — long-press transaction → change category
- [x] **Auto-categorization learning** — merchant → category stored in `user_merchant_categories`; applied on future SMS sync
- [x] `CategoryService` — merchant → category mapping (built-in + learned)

### Daily spending limit (new)
- [x] **Monthly income + configurable reset day** (1–31) in Settings — salary-day periods (e.g. 5th → 4th)
- [x] `SpendingPeriod.forDate()` — variable-length periods, clamps day 31 to last day of short months
- [x] Base daily limit = income ÷ days in period; surplus/deficit carries day-to-day within period
- [x] Carryover resets on user's reset day (fresh period)
- [x] `DailyLimitService` — sequential period computation, overspend notification, recalc after sync
- [x] `daily_limits` table (schema v9) — persisted per-day limits
- [x] **Daily limit detail screen** — period calendar grid, elapsed/remaining days, pace projection
- [x] **Rebalance daily base** — button to recalc base as `(income − period spent) ÷ days remaining` (e.g. 9k spent 2k in 3 days → 7k/27); carryover resets on rebalance day; persists per period

### Notifications
- [x] Budget alerts at 80% and 100% (channel `budget_alerts`)
- [x] **Daily limit overspend alert** (once per day when spent > effective limit)
- [x] Optional daily summary notification (9 PM preference, on app open)
- [x] Post-sync alert trigger + daily limit recalculation

**Key files:** `lib/screens/home_screen.dart`, `lib/screens/analytics_screen.dart`, `lib/screens/month_detail_screen.dart`, `lib/screens/daily_limit_detail_screen.dart`, `lib/services/monthly_analytics_service.dart`, `lib/services/budget_service.dart`, `lib/services/daily_limit_service.dart`, `lib/utils/spending_period.dart`

---

## Module 5 — Data Export ✅

- [x] `ExportScreen` — date range, format, bank chips, preview count
- [x] CSV export (quoted fields, balance column)
- [x] Excel (.xlsx) — Transactions + Summary sheets
- [x] JSON backup (includes `rawSms`)
- [x] Share via Android share sheet (`share_plus`)
- [x] Copy to Downloads when permitted
- [x] Export & Delete flow (PIN-gated wipe)
- [x] **Per-month CSV export** from `MonthDetailScreen`
- [x] Auto-export monthly toggle (preference placeholder)

**Key files:** `lib/services/export_service.dart`, `lib/screens/export_screen.dart`

---

## Module 6 — UI/UX & Branding ✅

- [x] **SpendWise** app label
- [x] **Custom app icon** — teal `#1A5F7A` + amber S-curve (`flutter_launcher_icons`)
- [x] **Native splash screen** (`flutter_native_splash`)
- [x] Theme: light (`#F8F9FA`) + dark (`#121212`) via `AppTheme` + `ThemeService`
- [x] Settings theme control — **System / Light / Dark** segmented button
- [x] Chart colors adapt to `colorScheme` in dark mode
- [x] Teal/amber palette, Google Fonts Inter
- [x] English + Arabic l10n (`lib/l10n/`)
- [x] Redesigned Home, Transactions (search/filter/pagination), Analytics, Settings
- [x] Transaction detail bottom sheet with category picker + raw SMS + **user notes**
- [x] **Long-press transaction** → change category or add/edit note
- [x] Empty states (no transactions, no permission, no search results)
- [x] `debugShowCheckedModeBanner: false`
- [x] Sample data button hidden in release builds (`kDebugMode`)

---

## Module 7 — Testing ✅

- [x] **132 tests passing**
- [x] Parser tests (all banks + real phone SMS fixtures)
- [x] Balance extraction tests
- [x] Security tests (PIN, SQLCipher, dedup, wipe)
- [x] Bank sender matching tests (address + body fallback)
- [x] Export + budget tests (`test/export_budget_test.dart`)
- [x] **Monthly analytics tests** (`test/monthly_analytics_test.dart`) — aggregation, comparison, deep-sync batching
- [x] **Biometric tests** (`test/biometric_test.dart`) — PIN gate, passphrase cache, enable/disable
- [x] Edge cases (sender variants, merchant dictionary)
- [x] **User features tests** (`test/user_features_test.dart`, `test/budget_rollover_test.dart`)
- [x] **Daily limit tests** (`test/daily_limit_period_test.dart`, `test/daily_limit_test.dart`) — period boundaries, carryover, overspend notification, rebalance
- [x] Integration test scaffold (`integration_test/app_test.dart`)

```powershell
flutter test
```

---

## Module 8 — Release Configuration ✅

- [x] Release signing — `android/app/spendwise-release.jks` (alias `spendwise`)
- [x] ProGuard/R8 + SQLCipher, Flutter, biometric, secure storage keep rules
- [x] `compileSdk 36` override for plugin compatibility
- [x] Release APK built and installed on device

| APK | Size | Use |
|-----|------|-----|
| `app-arm64-v8a-release.apk` | 29.6 MB | Samsung SM S938B |
| `app-armeabi-v7a-release.apk` | 25.9 MB | Older 32-bit phones |
| `app-release.apk` (universal) | 75.1 MB | All architectures |

Output path: `build/app/outputs/flutter-apk/`

```powershell
flutter build apk --release --split-per-abi
flutter install --device-id R5CY12J0LQL --use-application-binary build\app\outputs\flutter-apk\app-arm64-v8a-release.apk
```

---

## Bug fixes (device-tested)

| Issue | Fix |
|-------|-----|
| PIN setup failed on fresh install | `onCreate` seeded budgets via repository before DB handle was ready — now seeds inline |
| Sync found 0 transactions | Sender matching extended to inbox labels + body shortcodes |
| Wrong bank names on transactions | `bank_name` now taken from SMS provider sender field |
| Release build R8 crash | ProGuard `-dontwarn` for Play Core |
| `flutter_native_splash` compileSdk | Subproject `compileSdk = 36` in `android/build.gradle.kts` |

---

## Home screen layout (current)

1. Welcome sync card (first launch, dismissible)  
2. Balance cards → total net worth  
3. **Daily allowance** (period, base/spent/remaining → detail screen)  
4. **Today’s spending**  
5. **Month preview** (spent vs budget → Analytics)  
5. This month summary  
6. Budget progress (or “Set your first budget”)  
7. Quick actions — Sync / Export / Budget  
8. Recent transactions  
9. Category pie, 30-day trend, top merchants  

---

## Deploy to device

```powershell
cd "C:\Users\yassi\Downloads\spend app"
C:\Users\yassi\Downloads\flutter\bin\flutter.bat run -d R5CY12J0LQL
```

**First launch:** create 6-digit PIN → optionally enable biometric → use **Welcome sync card** or **Settings → Sync full year** for 12-month import.

**Sideload release APK:** transfer `app-arm64-v8a-release.apk` to phone → install from Files.

---

## Not planned / out of scope

- Google Play Store distribution (`READ_SMS` policy)
- Cloud sync or multi-device backup (local JSON export only)
- iOS SMS reading (Android-only by design)

## Optional next steps

- [ ] Update `SCREENS.md` — welcome sync card, daily allowance, today spending, month preview, redesigned Analytics, `MonthDetailScreen`, notes, custom range, rollover
- [ ] APK size optimization (font subsetting, `--analyze-size`)
- [ ] Move keystore credentials to `key.properties` (not in `build.gradle.kts`)
- [ ] Retroactively apply learned merchant categories to existing uncategorized transactions
