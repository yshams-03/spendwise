import 'package:flutter/foundation.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

import '../db/database_helper.dart';
import '../models/balance_point.dart';

class BalanceService {
  BalanceService({DatabaseHelper? db}) : _db = db ?? DatabaseHelper.instance;

  final DatabaseHelper _db;

  /// Latest non-null balance per card/account, keyed as `"Bank ••1234"`.
  Future<Map<String, double>> getCurrentBalances() async {
    final summaries = await getBalanceSummaries();
    return {
      for (final s in summaries) s.label: s.balance,
    };
  }

  Future<List<BalanceSummary>> getBalanceSummaries() async {
    final database = await _db.database;
    final rows = await database.rawQuery('''
      SELECT
        t.bank_name,
        t.card_or_account,
        t.available_balance,
        t.balance_currency,
        COALESCE(t.timestamp, t.sms_date) AS event_ts,
        t.id AS transaction_id
      FROM transactions t
      INNER JOIN (
        SELECT
          bank_name,
          card_or_account,
          MAX(COALESCE(timestamp, sms_date)) AS max_ts
        FROM transactions
        WHERE available_balance IS NOT NULL
          AND card_or_account IS NOT NULL
          AND TRIM(card_or_account) != ''
        GROUP BY bank_name, card_or_account
      ) latest
        ON t.bank_name = latest.bank_name
       AND t.card_or_account = latest.card_or_account
       AND COALESCE(t.timestamp, t.sms_date) = latest.max_ts
      WHERE t.available_balance IS NOT NULL
      ORDER BY t.bank_name, t.card_or_account
    ''');

    final summaries = <BalanceSummary>[];
    for (final row in rows) {
      final bankName = row['bank_name'] as String;
      final card = row['card_or_account'] as String;
      final balance = (row['available_balance'] as num).toDouble();
      final currency = (row['balance_currency'] as String?) ?? 'EGP';
      final eventTs = row['event_ts'] as int?;
      final previous = await _previousBalance(
        database,
        bankName: bankName,
        cardOrAccount: card,
        beforeTs: eventTs,
      );

      summaries.add(
        BalanceSummary(
          label: BalanceSummary.labelFor(bankName, card),
          bankName: bankName,
          cardOrAccount: card,
          balance: balance,
          currency: currency,
          lastUpdated: eventTs == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(eventTs),
          previousBalance: previous,
          trend: _trend(balance, previous),
        ),
      );
    }
    return summaries;
  }

  Future<List<BalancePoint>> getBalanceHistory({
    String? cardOrAccount,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final database = await _db.database;
    final where = <String>[
      'available_balance IS NOT NULL',
      'card_or_account IS NOT NULL',
      "TRIM(card_or_account) != ''",
    ];
    final args = <Object?>[];

    if (cardOrAccount != null && cardOrAccount.isNotEmpty) {
      where.add('card_or_account = ?');
      args.add(cardOrAccount);
    }
    if (startDate != null) {
      where.add('COALESCE(timestamp, sms_date) >= ?');
      args.add(startDate.millisecondsSinceEpoch);
    }
    if (endDate != null) {
      where.add('COALESCE(timestamp, sms_date) <= ?');
      args.add(endDate.millisecondsSinceEpoch);
    }

    final rows = await database.query(
      'transactions',
      columns: [
        'id',
        'available_balance',
        'card_or_account',
        'bank_name',
        'balance_currency',
        'timestamp',
        'sms_date',
      ],
      where: where.join(' AND '),
      whereArgs: args,
      orderBy: 'COALESCE(timestamp, sms_date) ASC',
    );

    return rows.map((row) {
      final ts = row['timestamp'] as int? ?? row['sms_date'] as int?;
      return BalancePoint(
        transactionId: row['id'] as String?,
        balance: (row['available_balance'] as num).toDouble(),
        cardOrAccount: row['card_or_account'] as String?,
        bankName: row['bank_name'] as String?,
        currency: (row['balance_currency'] as String?) ?? 'EGP',
        timestamp: ts == null
            ? DateTime.fromMillisecondsSinceEpoch(0)
            : DateTime.fromMillisecondsSinceEpoch(ts),
      );
    }).toList();
  }

  /// Net change in total available balance since the last SMS sync.
  Future<double?> getBalanceChangeSinceLastSync() async {
    final database = await _db.database;
    final meta = await _db.getSyncMetadata();
    final lastSync = meta.lastSyncTimestamp;
    if (lastSync == null) return null;

    final before = await _totalBalanceAtOrBefore(database, lastSync);
    final current = await _totalCurrentBalance(database);
    if (before == null || current == null) return null;
    return current - before;
  }

  Future<double?> _previousBalance(
    Database database, {
    required String bankName,
    required String cardOrAccount,
    required int? beforeTs,
  }) async {
    if (beforeTs == null) return null;
    final rows = await database.rawQuery(
      '''
      SELECT available_balance
      FROM transactions
      WHERE bank_name = ?
        AND card_or_account = ?
        AND available_balance IS NOT NULL
        AND COALESCE(timestamp, sms_date) < ?
      ORDER BY COALESCE(timestamp, sms_date) DESC
      LIMIT 1
      ''',
      [bankName, cardOrAccount, beforeTs],
    );
    if (rows.isEmpty) return null;
    return (rows.first['available_balance'] as num).toDouble();
  }

  Future<double?> _totalBalanceAtOrBefore(Database database, int ts) async {
    final rows = await database.rawQuery(
      '''
      SELECT SUM(latest_balance) AS total
      FROM (
        SELECT t.available_balance AS latest_balance
        FROM transactions t
        INNER JOIN (
          SELECT bank_name, card_or_account, MAX(COALESCE(timestamp, sms_date)) AS max_ts
          FROM transactions
          WHERE available_balance IS NOT NULL
            AND card_or_account IS NOT NULL
            AND COALESCE(timestamp, sms_date) <= ?
          GROUP BY bank_name, card_or_account
        ) latest
          ON t.bank_name = latest.bank_name
         AND t.card_or_account = latest.card_or_account
         AND COALESCE(t.timestamp, t.sms_date) = latest.max_ts
        WHERE t.available_balance IS NOT NULL
      )
      ''',
      [ts],
    );
    final total = rows.first['total'];
    if (total == null) return null;
    return (total as num).toDouble();
  }

  Future<double?> _totalCurrentBalance(Database database) async {
    final rows = await database.rawQuery(
      '''
      SELECT SUM(t.available_balance) AS total
      FROM transactions t
      INNER JOIN (
        SELECT bank_name, card_or_account, MAX(COALESCE(timestamp, sms_date)) AS max_ts
        FROM transactions
        WHERE available_balance IS NOT NULL
          AND card_or_account IS NOT NULL
        GROUP BY bank_name, card_or_account
      ) latest
        ON t.bank_name = latest.bank_name
       AND t.card_or_account = latest.card_or_account
       AND COALESCE(t.timestamp, t.sms_date) = latest.max_ts
      WHERE t.available_balance IS NOT NULL
      ''',
    );
    final total = rows.first['total'];
    if (total == null) return null;
    return (total as num).toDouble();
  }

  BalanceTrend _trend(double current, double? previous) {
    if (previous == null) return BalanceTrend.unknown;
    if (current > previous) return BalanceTrend.up;
    if (current < previous) return BalanceTrend.down;
    return BalanceTrend.unchanged;
  }
}
