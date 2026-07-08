import 'package:sqflite_sqlcipher/sqflite.dart';

import '../models/bank_sender.dart';
import '../parsers/sender_normalizer.dart';
import '../utils/sender_normalizer.dart';
import 'database_helper.dart';

class BankSenderRepository {
  BankSenderRepository({DatabaseHelper? db})
      : _db = db ?? DatabaseHelper.instance;

  final DatabaseHelper _db;

  Future<Database> get _database => _db.database;

  Future<List<BankSender>> getAllSenders() async {
    final database = await _database;
    final rows = await database.query(
      'bank_senders',
      orderBy: 'is_built_in DESC, display_name ASC',
    );
    return rows.map(BankSender.fromMap).toList();
  }

  Future<List<BankSender>> getActiveSenders() async {
    final database = await _database;
    final rows = await database.query(
      'bank_senders',
      where: 'is_active = 1',
      orderBy: 'is_built_in DESC, display_name ASC',
    );
    return rows.map(BankSender.fromMap).toList();
  }

  Future<BankSender?> findMatchingSender(
    String rawAddress,
    List<BankSender> senders, {
    String? body,
  }) async {
    for (final sender in senders) {
      if (SenderAddressNormalizer.matches(rawAddress, sender.senderAddress)) {
        return sender;
      }
    }

    final addressHint = SenderNormalizer.bankNameForSender(rawAddress);
    if (addressHint != null) {
      final byHint = _senderForBankHint(addressHint, senders);
      if (byHint != null) return byHint;
    }

    if (body != null && body.trim().isNotEmpty) {
      final bodyHint = _bankHintFromBody(body);
      if (bodyHint != null) {
        return _senderForBankHint(bodyHint, senders);
      }
    }

    return null;
  }

  BankSender? _senderForBankHint(String hint, List<BankSender> senders) {
    for (final sender in senders) {
      if (hint == 'CIB' && sender.parserType == ParserType.cib) return sender;
      if (hint == 'Bank2' && sender.parserType == ParserType.arabicBank) {
        return sender;
      }
      if (sender.displayName.toLowerCase().contains(hint.toLowerCase())) {
        return sender;
      }
    }
    return null;
  }

  String? _bankHintFromBody(String body) {
    final normalized = SenderNormalizer.normalize(body);
    if (normalized.contains('19700') ||
        body.toLowerCase().contains('cib')) {
      return 'CIB';
    }
    if (normalized.contains('19623')) return 'Bank2';
    return SenderNormalizer.bankNameForSender(body);
  }

  Future<bool> isAddressTaken(String address, {String? excludeId}) async {
    final all = await getAllSenders();
    for (final s in all) {
      if (excludeId != null && s.id == excludeId) continue;
      if (SenderAddressNormalizer.matches(address, s.senderAddress)) {
        return true;
      }
    }
    return false;
  }

  Future<void> insertSender(BankSender sender) async {
    if (await isAddressTaken(sender.senderAddress)) {
      throw DuplicateSenderException(sender.senderAddress);
    }
    final database = await _database;
    await database.insert(
      'bank_senders',
      sender.toMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  Future<void> updateSender(BankSender sender) async {
    if (await isAddressTaken(sender.senderAddress, excludeId: sender.id)) {
      throw DuplicateSenderException(sender.senderAddress);
    }
    final database = await _database;
    await database.update(
      'bank_senders',
      sender.toMap(),
      where: 'id = ?',
      whereArgs: [sender.id],
    );
  }

  Future<void> deleteSender(String id) async {
    final database = await _database;
    final rows = await database.query(
      'bank_senders',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (rows.isEmpty) return;
    final sender = BankSender.fromMap(rows.first);
    if (sender.isBuiltIn) {
      throw StateError('Cannot delete built-in sender');
    }
    await database.delete('bank_senders', where: 'id = ?', whereArgs: [id]);
  }
}
