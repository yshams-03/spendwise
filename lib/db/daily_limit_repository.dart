import 'package:sqflite_sqlcipher/sqflite.dart';

import '../models/daily_limit.dart';
import 'database_helper.dart';

class DailyLimitRepository {
  DailyLimitRepository({DatabaseHelper? db}) : _db = db ?? DatabaseHelper.instance;

  final DatabaseHelper _db;

  Future<DailyLimit?> getByDate(DateTime date) async {
    final db = await _db.database;
    final rows = await db.query(
      'daily_limits',
      where: 'date = ?',
      whereArgs: [_dateToString(date)],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return DailyLimit.fromMap(rows.first);
  }

  Future<List<DailyLimit>> getBetween(DateTime start, DateTime end) async {
    final db = await _db.database;
    final rows = await db.query(
      'daily_limits',
      where: 'date >= ? AND date <= ?',
      whereArgs: [_dateToString(start), _dateToString(end)],
      orderBy: 'date ASC',
    );
    return rows.map(DailyLimit.fromMap).toList();
  }

  Future<void> upsert(DailyLimit limit) async {
    final db = await _db.database;
    await db.insert(
      'daily_limits',
      limit.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> clearBetween(DateTime start, DateTime end) async {
    final db = await _db.database;
    await db.delete(
      'daily_limits',
      where: 'date >= ? AND date <= ?',
      whereArgs: [_dateToString(start), _dateToString(end)],
    );
  }

  Future<void> clearAll() async {
    final db = await _db.database;
    await db.delete('daily_limits');
  }

  String _dateToString(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
