import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../models/bank_sender.dart';
import '../models/budget.dart';
import '../models/transaction.dart';

class DatabaseHelper {
  static const int schemaVersion = 9;

  /// DDL for `bank_senders` (v4). Used by onCreate and onUpgrade.
  static const String bankSendersTableSql = '''
    CREATE TABLE IF NOT EXISTS bank_senders (
      id TEXT PRIMARY KEY,
      display_name TEXT NOT NULL,
      sender_address TEXT NOT NULL,
      parser_type TEXT NOT NULL,
      is_active INTEGER NOT NULL DEFAULT 1,
      is_built_in INTEGER NOT NULL DEFAULT 0,
      custom_regex_pattern TEXT,
      added_at INTEGER
    )
  ''';

  @visibleForTesting
  static Future<void> createBankSendersTable(Database db) async {
    await db.execute(bankSendersTableSql);
  }

  @visibleForTesting
  static Future<void> seedDefaultBudgets(Database db) async {
    final rows = await db.query('budgets', limit: 1);
    if (rows.isNotEmpty) return;

    final now = DateTime.now().millisecondsSinceEpoch;
    const uuid = Uuid();
    for (final category in BudgetCategories.all) {
      await db.insert('budgets', {
        'id': uuid.v4(),
        'category': category,
        'monthly_limit': 0,
        'currency': 'EGP',
        'is_active': 0,
        'created_at': now,
      });
    }
  }

  @visibleForTesting
  static Future<void> seedBuiltInBankSenders(Database db) async {
    for (final sender in BankSender.builtInDefaults()) {
      await db.insert(
        'bank_senders',
        sender.toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }

  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();

  /// Opens an in-memory or FFI database for unit tests without SQLCipher.
  @visibleForTesting
  DatabaseHelper.test(Database database)
      : _db = database,
        _passphrase = 'test';

  Database? _db;
  String? _passphrase;

  Future<Database> get database async {
    if (_db != null) return _db!;
    throw StateError('Database not opened. Call openEncrypted first.');
  }

  bool get isOpen => _db != null;

  Future<void> openEncrypted(
    String passphrase, {
    bool recreate = false,
  }) async {
    if (_db != null && _passphrase == passphrase && !recreate) return;
    await close();
    _passphrase = passphrase;
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'spendwise_encrypted.db');
    final file = File(path);

    if (recreate && await file.exists()) {
      await file.delete();
    }

    try {
      _db = await openDatabase(
        path,
        password: passphrase,
        version: schemaVersion,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      );
    } catch (_) {
      if (await file.exists()) {
        await file.delete();
      }
      _db = await openDatabase(
        path,
        password: passphrase,
        version: schemaVersion,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      );
    }
    await _ensureSyncMetadata();
  }

  Future<void> _ensureSyncMetadata() async {
    final db = _db!;
    final rows = await db.query('sync_metadata', where: 'id = 1');
    if (rows.isEmpty) {
      await db.insert('sync_metadata', {
        'id': 1,
        'last_sync_timestamp': null,
        'total_transactions': 0,
        'first_sync_completed': 0,
        'deepest_sync_timestamp': 0,
      });
    }
  }

  Future<void> rekey(String newPassphrase) async {
    final db = await database;
    await db.execute("PRAGMA rekey = '$newPassphrase'");
    _passphrase = newPassphrase;
  }

  Future<void> close() async {
    if (_db != null) {
      await _db!.close();
      _db = null;
    }
  }

  Future<void> wipeDatabaseFile() async {
    await close();
    _passphrase = null;
    try {
      final dbPath = await getDatabasesPath();
      final path = join(dbPath, 'spendwise_encrypted.db');
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
      // Legacy unencrypted DB from MVP.
      final legacy = File(join(dbPath, 'bank_sms_analytics.db'));
      if (await legacy.exists()) {
        await legacy.delete();
      }
    } catch (_) {
      // Platform plugins unavailable (e.g. unit test VM).
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE transactions (
        id TEXT PRIMARY KEY,
        sms_hash TEXT NOT NULL UNIQUE,
        bank TEXT NOT NULL,
        bank_name TEXT NOT NULL,
        type TEXT NOT NULL,
        amount REAL NOT NULL,
        currency TEXT NOT NULL,
        merchant TEXT,
        category TEXT,
        card_last4 TEXT,
        counterparty TEXT,
        reference TEXT,
        timestamp INTEGER,
        balance_after REAL,
        available_balance REAL,
        balance_currency TEXT,
        card_or_account TEXT,
        raw_message TEXT NOT NULL,
        is_expense INTEGER NOT NULL,
        sms_date INTEGER,
        parsed_at INTEGER NOT NULL,
        user_note TEXT
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_transactions_timestamp ON transactions(timestamp)',
    );
    await db.execute(
      'CREATE INDEX idx_transactions_expense ON transactions(is_expense)',
    );
    await db.execute(
      'CREATE INDEX idx_transactions_sms_hash ON transactions(sms_hash)',
    );
    await db.execute(
      'CREATE INDEX idx_transactions_card_date ON transactions(card_or_account, timestamp DESC)',
    );
    await db.execute('''
      CREATE TABLE category_overrides (
        transaction_id TEXT PRIMARY KEY,
        category TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE user_merchant_categories (
        merchant_key TEXT PRIMARY KEY,
        category TEXT NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE budgets (
        id TEXT PRIMARY KEY,
        category TEXT NOT NULL UNIQUE,
        monthly_limit REAL NOT NULL,
        currency TEXT NOT NULL DEFAULT 'EGP',
        is_active INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER,
        rollover_enabled INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE sync_metadata (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        last_sync_timestamp INTEGER,
        total_transactions INTEGER,
        first_sync_completed INTEGER NOT NULL DEFAULT 0,
        deepest_sync_timestamp INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.insert('sync_metadata', {
      'id': 1,
      'last_sync_timestamp': null,
      'total_transactions': 0,
      'first_sync_completed': 0,
      'deepest_sync_timestamp': 0,
    });
    await db.execute(
      'CREATE INDEX idx_transactions_tx_date ON transactions(COALESCE(timestamp, sms_date))',
    );
    await createBankSendersTable(db);
    await seedBuiltInBankSenders(db);
    await seedDefaultBudgets(db);
    await db.execute('''
      CREATE TABLE daily_limits (
        date TEXT PRIMARY KEY,
        base_limit REAL NOT NULL,
        carried_over REAL NOT NULL DEFAULT 0,
        effective_limit REAL NOT NULL,
        spent REAL NOT NULL DEFAULT 0,
        remaining REAL NOT NULL,
        was_notified INTEGER NOT NULL DEFAULT 0
      )
    ''');
  }

  Future<SyncMetadata> getSyncMetadata() async {
    final db = await database;
    await _ensureSyncMetadata();
    final rows = await db.query('sync_metadata', where: 'id = 1');
    if (rows.isEmpty) {
      return const SyncMetadata(
        lastSyncTimestamp: null,
        totalTransactions: 0,
        firstSyncCompleted: false,
        deepestSyncTimestamp: 0,
      );
    }
    final row = rows.first;
    return SyncMetadata(
      lastSyncTimestamp: row['last_sync_timestamp'] as int?,
      totalTransactions: (row['total_transactions'] as int?) ?? 0,
      firstSyncCompleted: (row['first_sync_completed'] as int? ?? 0) == 1,
      deepestSyncTimestamp: (row['deepest_sync_timestamp'] as int?) ?? 0,
    );
  }

  Future<void> updateSyncMetadata({
    int? lastSyncTimestamp,
    int? totalTransactions,
    bool? firstSyncCompleted,
    int? deepestSyncTimestamp,
  }) async {
    final db = await database;
    await _ensureSyncMetadata();
    final values = <String, Object?>{};
    if (lastSyncTimestamp != null) {
      values['last_sync_timestamp'] = lastSyncTimestamp;
    }
    if (totalTransactions != null) {
      values['total_transactions'] = totalTransactions;
    }
    if (firstSyncCompleted != null) {
      values['first_sync_completed'] = firstSyncCompleted ? 1 : 0;
    }
    if (deepestSyncTimestamp != null) {
      values['deepest_sync_timestamp'] = deepestSyncTimestamp;
    }
    if (values.isNotEmpty) {
      await db.update('sync_metadata', values, where: 'id = 1');
    }
  }

  Future<void> resetSyncMetadata() async {
    final db = await database;
    await _ensureSyncMetadata();
    await db.update(
      'sync_metadata',
      {
        'last_sync_timestamp': null,
        'deepest_sync_timestamp': 0,
        'first_sync_completed': 0,
      },
      where: 'id = 1',
    );
  }

  Future<void> markFirstSyncCompleted() async {
    await updateSyncMetadata(firstSyncCompleted: true);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE transactions ADD COLUMN sms_hash TEXT');
      await db.execute('ALTER TABLE transactions ADD COLUMN bank_name TEXT');
      await db.execute('ALTER TABLE transactions ADD COLUMN category TEXT');
      await db.execute('ALTER TABLE transactions ADD COLUMN parsed_at INTEGER');
      await db.execute('''
        CREATE TABLE IF NOT EXISTS category_overrides (
          transaction_id TEXT PRIMARY KEY,
          category TEXT NOT NULL
        )
      ''');
      await db.execute('''
        CREATE TABLE IF NOT EXISTS budgets (
          id TEXT PRIMARY KEY,
          category TEXT NOT NULL UNIQUE,
          monthly_limit REAL NOT NULL
        )
      ''');
    }
    if (oldVersion < 3) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS sync_metadata (
          id INTEGER PRIMARY KEY CHECK (id = 1),
          last_sync_timestamp INTEGER,
          total_transactions INTEGER
        )
      ''');
      await db.insert('sync_metadata', {
        'id': 1,
        'last_sync_timestamp': null,
        'total_transactions': 0,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
    if (oldVersion < 4) {
      await createBankSendersTable(db);
      await seedBuiltInBankSenders(db);
    }
    if (oldVersion < 5) {
      await db.execute(
        'ALTER TABLE transactions ADD COLUMN available_balance REAL',
      );
      await db.execute(
        'ALTER TABLE transactions ADD COLUMN balance_currency TEXT',
      );
      await db.execute(
        'ALTER TABLE transactions ADD COLUMN card_or_account TEXT',
      );
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_transactions_card_date ON transactions(card_or_account, timestamp DESC)',
      );
      await db.execute('''
        UPDATE transactions
        SET available_balance = balance_after
        WHERE available_balance IS NULL AND balance_after IS NOT NULL
      ''');
      await db.execute('''
        UPDATE transactions
        SET card_or_account = card_last4
        WHERE card_or_account IS NULL AND card_last4 IS NOT NULL
      ''');
      await db.execute('''
        UPDATE transactions
        SET balance_currency = 'EGP'
        WHERE balance_currency IS NULL AND available_balance IS NOT NULL
      ''');
    }
    if (oldVersion < 6) {
      await db.execute(
        "ALTER TABLE budgets ADD COLUMN currency TEXT NOT NULL DEFAULT 'EGP'",
      );
      await db.execute(
        'ALTER TABLE budgets ADD COLUMN is_active INTEGER NOT NULL DEFAULT 0',
      );
      await db.execute('ALTER TABLE budgets ADD COLUMN created_at INTEGER');
      await seedDefaultBudgets(db);
    }
    if (oldVersion < 7) {
      await db.execute(
        'ALTER TABLE sync_metadata ADD COLUMN first_sync_completed INTEGER NOT NULL DEFAULT 0',
      );
      await db.execute(
        'ALTER TABLE sync_metadata ADD COLUMN deepest_sync_timestamp INTEGER NOT NULL DEFAULT 0',
      );
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_transactions_tx_date ON transactions(COALESCE(timestamp, sms_date))',
      );
    }
    if (oldVersion < 8) {
      await db.execute(
        'ALTER TABLE transactions ADD COLUMN user_note TEXT',
      );
      await db.execute(
        'ALTER TABLE budgets ADD COLUMN rollover_enabled INTEGER NOT NULL DEFAULT 0',
      );
      await db.execute('''
        CREATE TABLE IF NOT EXISTS user_merchant_categories (
          merchant_key TEXT PRIMARY KEY,
          category TEXT NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''');
    }
    if (oldVersion < 9) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS daily_limits (
          date TEXT PRIMARY KEY,
          base_limit REAL NOT NULL,
          carried_over REAL NOT NULL DEFAULT 0,
          effective_limit REAL NOT NULL,
          spent REAL NOT NULL DEFAULT 0,
          remaining REAL NOT NULL,
          was_notified INTEGER NOT NULL DEFAULT 0
        )
      ''');
    }
  }

  Future<int> upsertAll(List<BankTransaction> items) async {
    final db = await database;
    var inserted = 0;
    await db.transaction((txn) async {
      for (final item in items) {
        if (item.type == TransactionType.systemNotice) continue;
        final result = await txn.insert(
          'transactions',
          item.toMap(),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        if (result != -1) inserted++;
      }
    });
    return inserted;
  }

  Future<List<BankTransaction>> getAll({
    bool expensesOnly = false,
    int? limit,
    int? offset,
    String? search,
    String? bankFilter,
    String? categoryFilter,
    DateTime? from,
    DateTime? to,
  }) async {
    final db = await database;
    final where = <String>[];
    final args = <Object?>[];

    if (expensesOnly) where.add('is_expense = 1');
    if (bankFilter != null && bankFilter.isNotEmpty) {
      where.add('bank_name = ?');
      args.add(bankFilter);
    }
    if (categoryFilter != null && categoryFilter.isNotEmpty) {
      where.add('COALESCE(category, "Other") = ?');
      args.add(categoryFilter);
    }
    if (from != null) {
      where.add('COALESCE(timestamp, sms_date) >= ?');
      args.add(from.millisecondsSinceEpoch);
    }
    if (to != null) {
      where.add('COALESCE(timestamp, sms_date) <= ?');
      args.add(to.millisecondsSinceEpoch);
    }
    if (search != null && search.trim().isNotEmpty) {
      where.add(
        '(merchant LIKE ? OR counterparty LIKE ? OR raw_message LIKE ? OR bank_name LIKE ?)',
      );
      final q = '%${search.trim()}%';
      args.addAll([q, q, q, q]);
    }

    final rows = await db.query(
      'transactions',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'COALESCE(timestamp, sms_date) DESC',
      limit: limit,
      offset: offset,
    );
    return rows.map(BankTransaction.fromMap).toList();
  }

  Future<(DateTime? earliest, DateTime? latest)> getTransactionDateBounds() async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT
        MIN(COALESCE(timestamp, sms_date)) AS min_d,
        MAX(COALESCE(timestamp, sms_date)) AS max_d
      FROM transactions
      WHERE COALESCE(timestamp, sms_date) IS NOT NULL
    ''');
    if (rows.isEmpty) return (null, null);
    final minMs = rows.first['min_d'] as int?;
    final maxMs = rows.first['max_d'] as int?;
    return (
      minMs == null ? null : DateTime.fromMillisecondsSinceEpoch(minMs),
      maxMs == null ? null : DateTime.fromMillisecondsSinceEpoch(maxMs),
    );
  }

  Future<int> countAll({bool expensesOnly = false}) async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as c FROM transactions${expensesOnly ? ' WHERE is_expense = 1' : ''}',
    );
    return (result.first['c'] as int?) ?? 0;
  }

  Future<double> totalExpenses({DateTime? from, DateTime? to}) async {
    final db = await database;
    final where = <String>['is_expense = 1'];
    final args = <Object?>[];

    if (from != null) {
      where.add('COALESCE(timestamp, sms_date) >= ?');
      args.add(from.millisecondsSinceEpoch);
    }
    if (to != null) {
      where.add('COALESCE(timestamp, sms_date) <= ?');
      args.add(to.millisecondsSinceEpoch);
    }

    final result = await db.rawQuery(
      'SELECT COALESCE(SUM(amount), 0) AS total FROM transactions WHERE ${where.join(' AND ')}',
      args,
    );
    return (result.first['total'] as num?)?.toDouble() ?? 0;
  }

  Future<double> totalIncome({DateTime? from, DateTime? to}) async {
    final db = await database;
    final where = <String>['is_expense = 0'];
    final args = <Object?>[];

    if (from != null) {
      where.add('COALESCE(timestamp, sms_date) >= ?');
      args.add(from.millisecondsSinceEpoch);
    }
    if (to != null) {
      where.add('COALESCE(timestamp, sms_date) <= ?');
      args.add(to.millisecondsSinceEpoch);
    }

    final result = await db.rawQuery(
      'SELECT COALESCE(SUM(amount), 0) AS total FROM transactions WHERE ${where.join(' AND ')}',
      args,
    );
    return (result.first['total'] as num?)?.toDouble() ?? 0;
  }

  Future<Map<String, double>> expensesByMerchant({
    DateTime? from,
    DateTime? to,
  }) async {
    final db = await database;
    final where = <String>['is_expense = 1'];
    final args = <Object?>[];
    if (from != null) {
      where.add('COALESCE(timestamp, sms_date) >= ?');
      args.add(from.millisecondsSinceEpoch);
    }
    if (to != null) {
      where.add('COALESCE(timestamp, sms_date) <= ?');
      args.add(to.millisecondsSinceEpoch);
    }
    final rows = await db.rawQuery('''
      SELECT COALESCE(merchant, counterparty, 'Other') AS label, SUM(amount) AS total
      FROM transactions
      WHERE ${where.join(' AND ')}
      GROUP BY label
      ORDER BY total DESC
    ''', args);
    return {
      for (final row in rows)
        row['label'] as String: (row['total'] as num).toDouble(),
    };
  }

  Future<Map<String, double>> expensesByCategory({
    DateTime? from,
    DateTime? to,
  }) async {
    final db = await database;
    final where = <String>['is_expense = 1'];
    final args = <Object?>[];
    if (from != null) {
      where.add('COALESCE(timestamp, sms_date) >= ?');
      args.add(from.millisecondsSinceEpoch);
    }
    if (to != null) {
      where.add('COALESCE(timestamp, sms_date) <= ?');
      args.add(to.millisecondsSinceEpoch);
    }
    final rows = await db.rawQuery('''
      SELECT COALESCE(category, 'Other') AS label, SUM(amount) AS total
      FROM transactions
      WHERE ${where.join(' AND ')}
      GROUP BY label
      ORDER BY total DESC
    ''', args);
    return {
      for (final row in rows)
        row['label'] as String: (row['total'] as num).toDouble(),
    };
  }

  Future<List<(int year, int month)>> distinctTransactionMonths({
    int limit = 12,
    int offset = 0,
  }) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT DISTINCT
        CAST(strftime('%Y', COALESCE(timestamp, sms_date) / 1000.0, 'unixepoch') AS INTEGER) AS y,
        CAST(strftime('%m', COALESCE(timestamp, sms_date) / 1000.0, 'unixepoch') AS INTEGER) AS m
      FROM transactions
      WHERE COALESCE(timestamp, sms_date) IS NOT NULL
      ORDER BY y DESC, m DESC
      LIMIT ? OFFSET ?
    ''', [limit, offset]);
    return rows
        .map((r) => (r['y'] as int, r['m'] as int))
        .toList();
  }

  Future<int> countDistinctTransactionMonths() async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT COUNT(*) AS c FROM (
        SELECT DISTINCT
          strftime('%Y-%m', COALESCE(timestamp, sms_date) / 1000.0, 'unixepoch') AS ym
        FROM transactions
        WHERE COALESCE(timestamp, sms_date) IS NOT NULL
      )
    ''');
    return (rows.first['c'] as int?) ?? 0;
  }

  Future<BankTransaction?> getTransactionById(String id) async {
    final db = await database;
    final rows = await db.query('transactions', where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return null;
    return BankTransaction.fromMap(rows.first);
  }

  Future<void> setCategoryOverride(String transactionId, String category) async {
    final db = await database;
    await db.insert(
      'category_overrides',
      {'transaction_id': transactionId, 'category': category},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await db.update(
      'transactions',
      {'category': category},
      where: 'id = ?',
      whereArgs: [transactionId],
    );
  }

  Future<void> upsertUserMerchantCategory(String merchantKey, String category) async {
    final db = await database;
    await db.insert(
      'user_merchant_categories',
      {
        'merchant_key': merchantKey,
        'category': category,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<String?> getUserMerchantCategory(String merchantKey) async {
    final db = await database;
    final rows = await db.query(
      'user_merchant_categories',
      where: 'merchant_key = ?',
      whereArgs: [merchantKey],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['category'] as String?;
  }

  Future<Map<String, String>> getAllUserMerchantCategories() async {
    final db = await database;
    final rows = await db.query('user_merchant_categories');
    return {
      for (final row in rows)
        row['merchant_key'] as String: row['category'] as String,
    };
  }

  Future<void> setTransactionNote(String transactionId, String? note) async {
    final db = await database;
    await db.update(
      'transactions',
      {'user_note': note?.trim().isEmpty == true ? null : note?.trim()},
      where: 'id = ?',
      whereArgs: [transactionId],
    );
  }

  Future<List<Budget>> getBudgets() async {
    final db = await database;
    final rows = await db.query('budgets', orderBy: 'category ASC');
    return rows.map(Budget.fromMap).toList();
  }

  Future<void> upsertBudget(Budget budget) async {
    final db = await database;
    await db.insert(
      'budgets',
      budget.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteBudget(String id) async {
    final db = await database;
    await db.delete('budgets', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> clearAll() async {
    final db = await database;
    await db.delete('transactions');
    await db.delete('category_overrides');
    await db.delete('user_merchant_categories');
    await db.delete('daily_limits');
    await db.delete('budgets');
    await db.update(
      'sync_metadata',
      {
        'last_sync_timestamp': null,
        'total_transactions': 0,
        'first_sync_completed': 0,
        'deepest_sync_timestamp': 0,
      },
      where: 'id = 1',
    );
  }
}

class SyncMetadata {
  const SyncMetadata({
    required this.lastSyncTimestamp,
    required this.totalTransactions,
    this.firstSyncCompleted = false,
    this.deepestSyncTimestamp = 0,
  });

  final int? lastSyncTimestamp;
  final int totalTransactions;
  final bool firstSyncCompleted;
  final int deepestSyncTimestamp;
}
