# SpendWise — Screen Guide

This document describes every screen in the app: what it shows, when you see it, and what you can do on it.

**SpendWise** is an Android-only personal finance app that reads bank SMS messages on-device, parses transactions, stores them in an encrypted database, and shows spending analytics and available balances.

---

## How navigation works

The app has three layers of navigation:

1. **Auth gate** — Before anything else, the app checks whether a PIN exists and whether the session is locked.
2. **Main shell** — After unlock, a bottom tab bar with four tabs: **Home**, **Transactions**, **Analytics**, **Settings**.
3. **Overlays & sub-screens** — Bottom sheets, dialogs, and pushed screens (transaction detail, manage bank senders, PIN prompts).

```
App launch
    │
    ├─ Checking…          (spinner)
    ├─ PIN Setup          (first launch / after data wipe)
    ├─ Lock Screen        (returning user / auto-lock)
    └─ App Shell
           ├─ Home
           ├─ Transactions  ──tap──► Transaction Detail (bottom sheet)
           ├─ Analytics
           └─ Settings      ──tap──► Manage Banks (full screen)
```

Touching anywhere in the main shell resets the auto-lock timer.

---

## 1. Checking (loading)

| | |
|---|---|
| **File** | `lib/main.dart` (`AuthState.checking`) |
| **When shown** | Briefly on every cold start while `AuthService` reads secure storage and decides the next screen. |
| **What you see** | Full-screen `CircularProgressIndicator` on a blank scaffold. |
| **Actions** | None — automatic transition to PIN Setup, Lock, or the main app. |

---

## 2. PIN Setup Screen

| | |
|---|---|
| **File** | `lib/screens/pin_setup_screen.dart` |
| **When shown** | First install, after a full data wipe (5 wrong PINs), or whenever no PIN is configured (`AuthState.needsSetup`). |
| **Purpose** | Create the 6-digit PIN that encrypts the database and protects the app. |

### What you see

- Lock icon and title: **"Create PIN"** then **"Confirm PIN"**
- Privacy note explaining that data stays on-device
- Six dot indicators showing how many digits are entered
- Custom numeric keypad (`PinNumpad`): digits 0–9, backspace, clear
- Error text if PINs do not match (shake animation on dots)
- Spinner and **"Securing your data…"** while the PIN is being applied

### Flow

1. Enter a 6-digit PIN → screen switches to confirm step.
2. Re-enter the same PIN → `AuthService.setupPin()` runs:
   - Derives encryption passphrase from PIN (PBKDF2)
   - Opens/creates the SQLCipher database
   - Stores PIN hash in `flutter_secure_storage` (never plaintext)
3. On success → main app unlocks automatically.
4. On mismatch → both entries cleared, back to step 1.
5. On setup failure → error shown, user can retry.

### Actions

| Action | Result |
|--------|--------|
| Tap digit | Fills next PIN dot |
| Backspace | Removes last digit |
| Clear | Empties current entry |
| Complete 6 digits | Advances to confirm or submits |

---

## 3. Lock Screen

| | |
|---|---|
| **File** | `lib/screens/lock_screen.dart` |
| **When shown** | Every return to the app after auto-lock, manual lock, or when `AuthState.locked`. Biometric prompt may appear immediately if enabled. |
| **Purpose** | Re-authenticate before showing financial data. |

### What you see

- Shield icon and **"Enter PIN"**
- Six dot indicators
- Fingerprint button (if device supports biometrics and biometrics are enabled)
- Custom numeric keypad
- Error text with remaining attempts (e.g. "Wrong PIN (3 left)")
- Spinner while verifying

### Flow

1. **Biometric path** (if available): fingerprint/face scan → unlock on success. After 3 failed biometric attempts, biometrics are disabled until PIN unlock.
2. **PIN path**: enter 6 digits → `AuthService.verifyPin()` → opens encrypted DB on success.
3. **5 wrong PINs** → all data wiped, wipe notice dialog shown, redirected to PIN Setup.

### Actions

| Action | Result |
|--------|--------|
| Fingerprint icon | Triggers biometric unlock |
| Enter correct PIN | Unlocks app |
| Enter wrong PIN | Shake + error; counts down attempts |
| 5 failures | Wipe database + secure storage → PIN Setup |

---

## 4. Home Screen

| | |
|---|---|
| **File** | `lib/screens/home_screen.dart` |
| **Tab** | Bottom nav → **Home** (dashboard icon) |
| **Purpose** | At-a-glance dashboard: balances, monthly summary, budgets, charts, and quick links. |

### Empty state

If there are no transactions yet, shows **NoTransactionsEmpty**: receipt icon, "No transactions", and a button that opens **Settings** to sync SMS.

### Sections (top to bottom)

#### 4.1 No banks warning (conditional)

Shown when **zero** bank senders are active.

- Amber warning card: **"No banks selected"**
- Tap → opens **Settings** tab

#### 4.2 Available Balance

Horizontal balance cards sourced from `BalanceService`.

**When balance data exists:**

- **Total Available Balance** summary card (only if 2+ accounts) — sum across all cards, e.g. "Across 2 accounts"
- Scrollable row of per-account cards, each showing:
  - Label: `Bank Name ••1234` (e.g. `CIB Bank ••2155`)
  - Current balance in EGP (large bold)
  - Trend arrow: green ↑ (increased), red ↓ (decreased), gray — (unchanged/unknown)
  - Last updated relative time (e.g. "2 min ago")

Balances come from the most recent SMS that included an available balance for each card/account. Null balances are never shown as 0.00.

**When no balance data yet:**

- Placeholder card: **"Sync SMS to see your balance"**
- Tap → runs SMS inbox sync directly from Home

#### 4.3 This Month summary

Four stat cards in a 2×2 grid:

| Card | Meaning |
|------|---------|
| **Total Spent** | Sum of expenses this calendar month (red up-arrow) |
| **Total Income** | Sum of credits this month (green down-arrow) |
| **Net Savings** | Income minus expenses |
| **Transaction Count** | Number of transactions this month |

If spending changed vs. last month, a trend line shows the percentage (up = more spending = red).

#### 4.4 Budget progress (conditional)

Shown only if you set category budgets in Settings.

- One progress bar per budget category
- Shows spent / limit and color: blue (under 80%), amber (80–99%), red (at or over 100%)

#### 4.5 By Category

- Donut pie chart of expense totals by category (Food, Transport, etc.)
- Each slice labeled with percentage

#### 4.6 Spending Trend

- Line chart of daily spending over the **last 30 days**
- Curved line with shaded area below

#### 4.7 Top Merchants

- Horizontal bar chart of top 10 merchants by spend
- **Analytics** link → switches to Analytics tab

#### 4.8 Quick action

- **Transactions** button → switches to Transactions tab

### App bar

- Title: **SpendWise**
- Settings gear icon → Settings tab

### Gestures

- **Pull to refresh** — reloads all dashboard data

---

## 5. Transactions Screen

| | |
|---|---|
| **File** | `lib/screens/transactions_screen.dart` |
| **Tab** | Bottom nav → **Transactions** |
| **Purpose** | Searchable, filterable, paginated list of every parsed transaction. |

### App bar

- Title: **Transactions**
- **Debit** filter chip (app bar action) — when selected, shows expenses only

### Filters & search

| Control | Behavior |
|---------|----------|
| **Bank chips** | Horizontal scroll: All, CIB Bank, Arabic Bank, etc. Filters by `bank_name`. |
| **Search field** | Searches merchant, counterparty, raw SMS text, and bank name. Submit to search; X clears. |

### Transaction list

Each row (`TransactionTile`) shows:

- Colored circle icon (↑ expense, ↓ income)
- **Title** — merchant name, counterparty, or transaction type label
- **Subtitle** — bank name · card last 4 (if known) · date/time
- **Amount** — red `-EGP X` for debits, green `+EGP X` for credits
- **?** marker if bank is not in your configured senders list

**Pagination:** loads 50 transactions at a time; scrolling to the bottom loads more.

### Interactions

| Gesture | Result |
|---------|--------|
| **Tap** row | Opens **Transaction Detail** bottom sheet |
| **Long-press** row | Opens category picker bottom sheet to recategorize |
| **Pull to refresh** | Reloads senders + transaction list |

### Empty states

- No transactions at all → `NoTransactionsEmpty`
- Search with no matches → `NoSearchResultsEmpty`

---

## 6. Transaction Detail (bottom sheet)

| | |
|---|---|
| **File** | `lib/screens/transaction_detail_sheet.dart` |
| **When shown** | Tap any transaction on the Transactions screen |
| **Type** | Modal bottom sheet with drag handle |

### What you see

| Field | Content |
|-------|---------|
| **Title** | Merchant / counterparty / transaction type |
| **Amount** | Large colored debit (−) or credit (+) in EGP |
| **Bank** | Bank display name |
| **Merchant** | If parsed |
| **Category** | If assigned |
| **Type** | Debit or Credit |
| **Date** | Transaction timestamp from SMS |
| **Parsed at** | When the app parsed this message |
| **Balance after** | Available balance from SMS (e.g. `EGP 4,997.46`), or muted *"Balance not provided in SMS"* |
| **Reference** | Transfer reference number, if present |
| **Raw SMS** | Expandable section showing the original message text |

### Actions

- Drag down or tap outside to dismiss
- Expand **Raw SMS** to inspect the original message

---

## 7. Analytics Screen

| | |
|---|---|
| **File** | `lib/screens/analytics_screen.dart` |
| **Tab** | Bottom nav → **Analytics** |
| **Purpose** | Deeper spending breakdown plus balance history over time. |

### Sections (top to bottom)

#### 7.1 Balance Over Time

- Multi-line chart (`fl_chart`) — one colored line per card/account (e.g. `CIB Bank ••2155`, `Arabic Bank ••6956`)
- X-axis: dates; Y-axis: balance amount
- Legend dots for each account
- Tap a point → tooltip: `EGP X,XXX.XX on Jul 3`
- Empty state message if no SMS included balance data

#### 7.2 By Category

- Larger donut pie chart than Home
- List of every category with exact EGP total

#### 7.3 Top Merchants

- Full ranked list of merchants by total spend (not truncated to 10)

### Gestures

- **Pull to refresh** — reloads categories, merchants, and balance history

---

## 8. Settings Screen

| | |
|---|---|
| **File** | `lib/screens/settings_screen.dart` |
| **Tab** | Bottom nav → **Settings** |
| **Purpose** | Security, SMS sync, appearance, budgets, data export/delete. |

### 8.1 Security

| Item | What it does |
|------|--------------|
| **Change PIN** | Dialog flow: current PIN → new PIN → confirm. Requires correct current PIN. Re-keys encrypted database. |
| **Biometric unlock** | Toggle (only if device supports it). Enables fingerprint/face on Lock Screen. |
| **Auto-lock after** | Dropdown: 1 / 2 / 5 / 10 min, or Never. Locks app when backgrounded past this duration. Default: 2 min. |

### 8.2 SMS sync (Android)

| Item | What it does |
|------|--------------|
| **Bank Senders** | Card showing active bank count and names. Tap → **Manage Banks** screen. |
| **Last sync** | Relative time since last successful sync (or "Never synced"). |
| **Privacy note** | Explains SMS is read on-device only. |
| **Sync now** | Requests SMS permission (with rationale dialog if needed), then scans inbox. Shows progress bottom sheet with parsed count and cancel button. |
| **Reset sync** | Clears last-sync timestamp so next sync re-reads all SMS. |
| **Use sample data** | Imports built-in sample bank messages (useful on emulator or without SMS permission). |

Status text below buttons shows results (e.g. "Scanned 120 · parsed 45 · saved 12").

### 8.3 Appearance & budgets

| Item | What it does |
|------|--------------|
| **Dark mode** | Toggle light / dark theme. |
| **Budget** (+) | Pick a spending category, enter monthly EGP limit. Shown on Home screen. |

### 8.4 Data management

| Item | What it does |
|------|--------------|
| **Export data** | Exports transactions to CSV (share sheet). Also supports Excel/JSON via `ExportService`. |
| **Delete all data** | Confirmation dialog → PIN re-entry → wipes encrypted DB + secure storage → PIN Setup. |

### 8.5 About

- Privacy note (on-device processing, no cloud)
- App version: **SpendWise v1.0.0**

### Sub-dialogs on this screen

- **SMS rationale dialog** — explains why SMS permission is needed; Confirm to proceed, or Use sample data
- **Permission denied dialog** — Open system settings, cancel, or use sample data
- **Sync progress bottom sheet** — spinner, message count, cancel
- **PIN entry dialog** — used for change PIN, delete data, sensitive exports

---

## 9. Manage Banks Screen

| | |
|---|---|
| **File** | `lib/screens/manage_senders_screen.dart` |
| **When shown** | Settings → **Bank Senders** |
| **Purpose** | Choose which SMS senders the app parses and how each is parsed. |

### What you see

List of bank senders, each row showing:

- Icon (bank building = built-in, wallet = custom)
- **Display name** (e.g. CIB Bank, Arabic Bank)
- **Built-in** chip for pre-seeded senders
- Subtitle: sender address · parser type (CIB, Arabic Bank, Auto-detect, Custom)
- **Active toggle** — include/exclude from SMS sync
- **Delete** button (custom senders only)

**Built-in defaults (seeded on first DB create):**

| Address | Bank | Parser |
|---------|------|--------|
| `19700` | CIB Bank | CIB |
| `19623` | Arabic Bank | Arabic Bank |

### Actions

| Action | Result |
|--------|--------|
| Toggle switch | Enable/disable parsing for that sender |
| Tap custom sender row | Opens **Sender Editor** bottom sheet |
| FAB (+) | Add new custom sender |
| Delete (custom only) | Confirm dialog → removes sender |

Inactive senders' SMS messages are ignored during sync.

---

## 10. Sender Editor (bottom sheet)

| | |
|---|---|
| **File** | `lib/screens/manage_senders_screen.dart` (`_SenderEditorSheet`) |
| **When shown** | Add (+) or tap a custom sender on Manage Banks |
| **Purpose** | Configure a bank SMS sender and its parser. |

### Fields

| Field | Description |
|-------|-------------|
| **Bank Name** | Display label (e.g. "NBE") |
| **Sender Address** | SMS sender ID or name (e.g. `NBE`, `+2012345`) — normalized for matching |
| **Parser Type** | CIB, Arabic Bank, Auto-detect, or Custom |
| **Custom Regex** | Required when Parser Type = Custom; Dart regex to extract amount |

### Actions

- **Save** — inserts or updates sender; rejects duplicate addresses
- Built-in senders cannot be edited or deleted from this screen

---

## Shared UI components

These are not full screens but appear across the app:

| Component | File | Used for |
|-----------|------|----------|
| `PinNumpad` | `lib/widgets/pin_numpad.dart` | PIN Setup, Lock Screen, PIN dialogs |
| `PinDots` | `lib/widgets/pin_numpad.dart` | Visual PIN entry progress |
| `StatCard` | `lib/widgets/common_widgets.dart` | Home monthly summary cards |
| `TransactionTile` | `lib/widgets/common_widgets.dart` | Transaction list rows |
| `EmptyState` | `lib/widgets/empty_states.dart` | Generic empty placeholder |
| `NoTransactionsEmpty` | `lib/widgets/empty_states.dart` | Home + Transactions when empty |
| `NoSearchResultsEmpty` | `lib/widgets/empty_states.dart` | Transactions search no results |

---

## Data flow summary

```
SMS inbox (Android)
       │
       ▼
SmsService.syncInbox()
  • filters by active BankSenders
  • routes to correct parser (CIB, Arabic, etc.)
  • extracts amount, merchant, balance, card
       │
       ▼
Encrypted SQLite (SQLCipher)
  • transactions table
  • bank_senders table
  • sync_metadata table
       │
       ├─► HomeScreen      (summary + balances + charts)
       ├─► TransactionsScreen (list + detail)
       ├─► AnalyticsScreen (balance history + breakdowns)
       └─► BalanceService  (current balance per card)
```

All parsing and storage happen on-device. The encrypted database is only accessible after PIN or biometric unlock.

---

## Screen count reference

| # | Screen | Type |
|---|--------|------|
| 1 | Checking | Full screen (transient) |
| 2 | PIN Setup | Full screen |
| 3 | Lock Screen | Full screen |
| 4 | Home | Tab |
| 5 | Transactions | Tab |
| 6 | Transaction Detail | Bottom sheet |
| 7 | Analytics | Tab |
| 8 | Settings | Tab |
| 9 | Manage Banks | Pushed screen |
| 10 | Sender Editor | Bottom sheet |
| 11 | PIN Entry Dialog | Dialog (from Settings) |
| 12 | SMS Rationale / Permission dialogs | Dialog (from Settings) |
| 13 | Sync Progress | Bottom sheet (from Settings) |
