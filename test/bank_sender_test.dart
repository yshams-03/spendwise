import 'package:bank_sms_analytics/data/sample_messages.dart';
import 'package:bank_sms_analytics/db/bank_sender_repository.dart';
import 'package:bank_sms_analytics/db/database_helper.dart';
import 'package:bank_sms_analytics/models/bank_sender.dart';
import 'package:bank_sms_analytics/parsers/parser_registry.dart';
import 'package:bank_sms_analytics/utils/sender_normalizer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// In-memory DB that mirrors the v4 `bank_senders` migration schema.
Future<Database> _createTestDb() async {
  return openDatabase(
    inMemoryDatabasePath,
    version: DatabaseHelper.schemaVersion,
    onCreate: (db, _) async {
      await DatabaseHelper.createBankSendersTable(db);
      await DatabaseHelper.seedBuiltInBankSenders(db);
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database testDb;
  late BankSenderRepository repo;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    testDb = await _createTestDb();
    repo = BankSenderRepository(db: DatabaseHelper.test(testDb));
  });

  tearDown(() async {
    await testDb.close();
  });

  test('Built-in senders are seeded on first launch', () async {
    final senders = await repo.getAllSenders();
    expect(senders.where((s) => s.id == '19700').length, 1);
    expect(senders.where((s) => s.id == '19623').length, 1);
    expect(senders.firstWhere((s) => s.id == '19700').displayName, 'CIB Bank');
  });

  test('Custom sender can be added and retrieved', () async {
    await repo.insertSender(
      BankSender(
        id: 'nbe-1',
        displayName: 'NBE',
        senderAddress: 'NBE',
        parserType: ParserType.autoDetect,
        isBuiltIn: false,
        addedAt: DateTime.now(),
      ),
    );
    final all = await repo.getAllSenders();
    final nbe = all.firstWhere((s) => s.id == 'nbe-1');
    expect(nbe.displayName, 'NBE');
    expect(nbe.senderAddress, 'NBE');
    expect(nbe.parserType, ParserType.autoDetect);
    expect(nbe.isBuiltIn, isFalse);
  });

  test('Duplicate sender address is rejected', () async {
    await expectLater(
      repo.insertSender(
        BankSender(
          id: 'dup',
          displayName: 'Duplicate CIB',
          senderAddress: '19700',
          parserType: ParserType.cib,
          isBuiltIn: false,
        ),
      ),
      throwsA(isA<DuplicateSenderException>()),
    );
  });

  test('Matches CIB sender label from inbox address', () async {
    final active = await repo.getActiveSenders();
    final matched = await repo.findMatchingSender('CIB', active);
    expect(matched?.id, '19700');
  });

  test('Matches bank from SMS body when sender label is unknown', () async {
    final active = await repo.getActiveSenders();
    final matched = await repo.findMatchingSender(
      'Unknown',
      active,
      body: sampleBankMessages.first,
    );
    expect(matched?.id, '19700');
  });

  test('Inactive sender is excluded from sync', () async {
    final cib = (await repo.getAllSenders()).firstWhere((s) => s.id == '19700');
    await repo.updateSender(cib.copyWith(isActive: false));
    final active = await repo.getActiveSenders();
    expect(active.any((s) => s.id == '19700'), isFalse);
    expect(active.any((s) => s.id == '19623'), isTrue);
  });

  group('SenderNormalizer', () {
    test('strips +20 and spaces', () {
      expect(SenderAddressNormalizer.normalize('+2019700'), '19700');
      expect(SenderAddressNormalizer.normalize(' 19700 '), '19700');
      expect(
        SenderAddressNormalizer.matches('+2019700', '19700'),
        isTrue,
      );
    });

    test('CIB Bank address matching', () {
      expect(SenderAddressNormalizer.normalize('CIB Bank'), 'CIBBANK');
    });
  });

  test('Uses inbox sender label as bank name on transactions', () {
    final registry = ParserRegistry();
    final sender = BankSender.builtInDefaults().firstWhere((s) => s.id == '19700');
    final tx = registry.parseForSender(
      sampleBankMessages.first,
      bankSender: sender,
      sender: 'CIB',
    );
    expect(tx, isNotNull);
    expect(tx!.bankName, 'CIB');
  });

  test('Auto-detect parser tries all built-in parsers', () {
    final arabicSms = sampleBankMessages[5];
    final registry = ParserRegistry();
    final sender = BankSender.builtInDefaults().firstWhere((s) => s.id == '19623');
    final tx = registry.parseForSender(
      arabicSms,
      bankSender: sender.copyWith(parserType: ParserType.autoDetect),
      sender: '19623',
    );
    expect(tx, isNotNull);
    expect(tx!.bankName, '19623');
  });
}
