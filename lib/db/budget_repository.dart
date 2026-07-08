import 'package:sqflite_sqlcipher/sqflite.dart';

import '../models/budget.dart';import 'database_helper.dart';

class BudgetRepository {
  BudgetRepository({DatabaseHelper? db}) : _db = db ?? DatabaseHelper.instance;

  final DatabaseHelper _db;

  Future<List<Budget>> getAllBudgets() async {
    final db = await _db.database;
    final rows = await db.query('budgets', orderBy: 'category ASC');
    return rows.map(Budget.fromMap).toList();
  }

  Future<List<Budget>> getActiveBudgets() async {
    final db = await _db.database;
    final rows = await db.query(
      'budgets',
      where: 'is_active = 1 AND monthly_limit > 0',
      orderBy: 'category ASC',
    );
    return rows.map(Budget.fromMap).toList();
  }

  Future<void> upsertBudget(Budget budget) async {
    final db = await _db.database;
    await db.insert(
      'budgets',
      budget.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> upsertAll(List<Budget> budgets) async {
    final db = await _db.database;
    await db.transaction((txn) async {
      for (final budget in budgets) {
        await txn.insert(
          'budgets',
          budget.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<void> deleteBudget(String id) async {
    final db = await _db.database;
    await db.delete('budgets', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> seedDefaultBudgetsIfEmpty() async {
    final db = await _db.database;
    await DatabaseHelper.seedDefaultBudgets(db);
  }
}
