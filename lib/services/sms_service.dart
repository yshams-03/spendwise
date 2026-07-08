import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_sms_inbox/flutter_sms_inbox.dart';
import 'package:permission_handler/permission_handler.dart';

import '../db/bank_sender_repository.dart';
import '../db/database_helper.dart';
import '../models/bank_sender.dart';
import '../models/transaction.dart';
import '../parsers/parser_registry.dart';
import '../utils/sender_normalizer.dart';
import 'transaction_repository.dart';

enum SyncState {
  idle,
  requestingPermission,
  permissionDenied,
  permissionPermanentlyDenied,
  syncing,
  success,
  error,
}

enum SyncMode { incremental, deep, quick }

@immutable
class SyncProgress {
  const SyncProgress({
    required this.scanned,
    required this.parsed,
    required this.saved,
    this.totalEstimate,
    this.message,
  });

  final int scanned;
  final int parsed;
  final int saved;
  final int? totalEstimate;
  final String? message;
}

@immutable
class SyncResult {
  const SyncResult({
    required this.scanned,
    required this.parsed,
    required this.saved,
    this.error,
    this.state = SyncState.success,
    this.cancelled = false,
    this.activeBankCount = 0,
    this.mode = SyncMode.incremental,
  });

  final int scanned;
  final int parsed;
  final int saved;
  final String? error;
  final SyncState state;
  final bool cancelled;
  final int activeBankCount;
  final SyncMode mode;

  bool get ok => error == null && !cancelled;
}

/// Serializable SMS payload for isolate parsing.
class SmsParseInput {
  const SmsParseInput({
    required this.body,
    required this.sender,
    required this.dateMs,
    required this.parserType,
    required this.bankDisplayName,
    required this.bankId,
    this.customRegex,
  });

  final String body;
  final String sender;
  final int? dateMs;
  final String parserType;
  final String bankDisplayName;
  final String bankId;
  final String? customRegex;
}

List<Map<String, Object?>> parseSmsBatch(List<SmsParseInput> batch) {
  final registry = ParserRegistry();
  final results = <Map<String, Object?>>[];
  for (final item in batch) {
    final bankSender = BankSender(
      id: item.bankId,
      displayName: item.bankDisplayName,
      senderAddress: item.sender,
      parserType: ParserType.fromDb(item.parserType),
      isBuiltIn: false,
      customRegexPattern: item.customRegex,
    );
    final tx = registry.parseForSender(
      item.body,
      bankSender: bankSender,
      smsDate: item.dateMs,
      sender: item.sender,
    );
    if (tx != null && tx.type != TransactionType.systemNotice) {
      results.add(tx.toMap());
    }
  }
  return results;
}

class SmsService extends ChangeNotifier {
  /// Bank SMS older than this are ignored during sync.
  static const syncLookbackDays = 365;
  static const quickLookbackDays = 30;

  /// Safety cap per sync (bank SMS only, after sender + date filters).
  static const defaultMaxMessages = 10000;
  static const deepParseBatchSize = 100;
  static const incrementalParseBatchSize = 50;
  static const smsQueryPageSize = 500;

  SmsService({
    ParserRegistry? parser,
    TransactionRepository? repository,
    DatabaseHelper? databaseHelper,
    BankSenderRepository? bankSenderRepository,
    SmsQuery? smsQuery,
  })  : _parser = parser ?? ParserRegistry(),
        _repository = repository ?? TransactionRepository(),
        _db = databaseHelper ?? DatabaseHelper.instance,
        _bankSenders = bankSenderRepository ?? BankSenderRepository(),
        _query = smsQuery ?? SmsQuery();

  final ParserRegistry _parser;
  final TransactionRepository _repository;
  final DatabaseHelper _db;
  final BankSenderRepository _bankSenders;
  final SmsQuery _query;

  SyncState _state = SyncState.idle;
  String? _lastError;
  int _parsedCount = 0;
  int _scannedCount = 0;
  int _savedCount = 0;
  int? _totalEstimate;
  String? _progressMessage;
  int _activeBankCount = 0;
  bool _cancelRequested = false;

  SyncState get state => _state;
  bool get isSyncing => _state == SyncState.syncing;
  String? get lastError => _lastError;
  int get parsedCount => _parsedCount;
  int get scannedCount => _scannedCount;
  int get savedCount => _savedCount;
  int? get totalEstimate => _totalEstimate;
  String? get progressMessage => _progressMessage;
  int get activeBankCount => _activeBankCount;

  Future<bool> hasPermission() async {
    if (!Platform.isAndroid) return false;
    return Permission.sms.isGranted;
  }

  Future<bool> isPermanentlyDenied() async {
    if (!Platform.isAndroid) return false;
    return Permission.sms.isPermanentlyDenied;
  }

  Future<bool> shouldShowRationale() async {
    if (!Platform.isAndroid) return false;
    return Permission.sms.shouldShowRequestRationale;
  }

  Future<SyncState> requestPermissionFlow() async {
    if (!Platform.isAndroid) {
      _setState(SyncState.error, 'SMS reading is only supported on Android.');
      return _state;
    }

    if (await hasPermission()) {
      _setState(SyncState.success);
      return _state;
    }

    if (await isPermanentlyDenied()) {
      _setState(SyncState.permissionPermanentlyDenied);
      return _state;
    }

    _setState(SyncState.requestingPermission);
    final status = await Permission.sms.request();

    if (status.isGranted) {
      _setState(SyncState.success);
    } else if (status.isPermanentlyDenied) {
      _setState(SyncState.permissionPermanentlyDenied);
    } else {
      _setState(SyncState.permissionDenied);
    }
    return _state;
  }

  void cancelSync() {
    _cancelRequested = true;
  }

  Future<SyncResult> syncInbox({
    SyncMode mode = SyncMode.incremental,
    int? maxMessages,
    void Function(SyncProgress progress)? onProgress,
  }) {
    switch (mode) {
      case SyncMode.deep:
        return syncDeepHistory(
          maxMessages: maxMessages,
          onProgress: onProgress,
        );
      case SyncMode.quick:
        return _sync(
          mode: SyncMode.quick,
          lookbackDays: quickLookbackDays,
          incremental: false,
          maxMessages: maxMessages,
          onProgress: onProgress,
        );
      case SyncMode.incremental:
        return _sync(
          mode: SyncMode.incremental,
          lookbackDays: syncLookbackDays,
          incremental: true,
          maxMessages: maxMessages,
          onProgress: onProgress,
        );
    }
  }

  Future<SyncResult> syncDeepHistory({
    int? maxMessages,
    void Function(SyncProgress progress)? onProgress,
  }) {
    return _sync(
      mode: SyncMode.deep,
      lookbackDays: syncLookbackDays,
      incremental: false,
      maxMessages: maxMessages,
      onProgress: onProgress,
      deepResume: true,
    );
  }

  /// Uses deep sync until the first full-year import has completed.
  Future<SyncMode> recommendedSyncMode() async {
    final meta = await _db.getSyncMetadata();
    return meta.firstSyncCompleted ? SyncMode.incremental : SyncMode.deep;
  }

  Future<SyncResult> _sync({
    required SyncMode mode,
    required int lookbackDays,
    required bool incremental,
    int? maxMessages,
    void Function(SyncProgress progress)? onProgress,
    bool deepResume = false,
  }) async {
    final messageLimit = maxMessages ?? defaultMaxMessages;
    if (!Platform.isAndroid) {
      return SyncResult(
        scanned: 0,
        parsed: 0,
        saved: 0,
        error: 'SMS reading is only supported on Android.',
        state: SyncState.error,
        mode: mode,
      );
    }

    if (!await hasPermission()) {
      return SyncResult(
        scanned: 0,
        parsed: 0,
        saved: 0,
        error: 'SMS permission not granted.',
        state: SyncState.permissionDenied,
        mode: mode,
      );
    }

    final activeSenders = await _bankSenders.getActiveSenders();
    _activeBankCount = activeSenders.length;
    notifyListeners();

    if (activeSenders.isEmpty) {
      return SyncResult(
        scanned: 0,
        parsed: 0,
        saved: 0,
        error: 'No banks selected. Enable banks in Settings.',
        state: SyncState.error,
        activeBankCount: 0,
        mode: mode,
      );
    }

    _cancelRequested = false;
    _parsedCount = 0;
    _scannedCount = 0;
    _savedCount = 0;
    _totalEstimate = null;
    _progressMessage = mode == SyncMode.deep
        ? 'This may take a moment — scanning up to 1 year of messages.'
        : null;
    _setState(SyncState.syncing);
    notifyListeners();

    try {
      final metadata = await _db.getSyncMetadata();
      final lastSync = incremental ? metadata.lastSyncTimestamp : null;
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final lookbackMs = DateTime.now()
          .subtract(Duration(days: lookbackDays))
          .millisecondsSinceEpoch;

      var scanned = 0;
      var saved = 0;
      var savedNewestSmsDate = lastSync ?? 0;
      var deepestInRun = metadata.deepestSyncTimestamp;
      var offset = 0;
      var hasMoreInbox = true;
      final parseBatchSize =
          mode == SyncMode.deep ? deepParseBatchSize : incrementalParseBatchSize;

      while (hasMoreInbox && scanned < messageLimit) {
        if (_cancelRequested) {
          _setState(SyncState.idle);
          return SyncResult(
            scanned: scanned,
            parsed: _parsedCount,
            saved: saved,
            state: SyncState.idle,
            cancelled: true,
            activeBankCount: activeSenders.length,
            mode: mode,
          );
        }

        final page = await _query.querySms(
          kinds: [SmsQueryKind.inbox],
          sort: true,
          start: offset,
          count: smsQueryPageSize,
        );
        if (page.isEmpty) {
          hasMoreInbox = false;
          break;
        }
        if (page.length < smsQueryPageSize) {
          hasMoreInbox = false;
        }
        offset += page.length;

        final toParse = <SmsParseInput>[];
        for (final message in page) {
          if (scanned >= messageLimit) break;
          final body = message.body?.trim();
          if (body == null || body.isEmpty) continue;

          final dateMs = message.date?.millisecondsSinceEpoch;
          if (dateMs == null) continue;

          if (dateMs < lookbackMs) continue;
          if (lastSync != null && dateMs <= lastSync) continue;

          final sender = message.address ?? '';
          final matched = await _bankSenders.findMatchingSender(
            sender,
            activeSenders,
            body: body,
          );
          if (matched == null) continue;

          final bankLabel = SmsSenderDisplay.labelFromAddress(sender);
          scanned++;
          toParse.add(
            SmsParseInput(
              body: body,
              sender: sender,
              dateMs: dateMs,
              parserType: matched.parserType.name,
              bankDisplayName:
                  bankLabel.isNotEmpty ? bankLabel : matched.displayName,
              bankId: matched.id,
              customRegex: matched.customRegexPattern,
            ),
          );
        }

        _scannedCount = scanned;
        _totalEstimate = scanned;
        _progressMessage = mode == SyncMode.deep
            ? 'Scanning message $scanned${_totalEstimate != null ? '...' : ''}'
            : null;
        _emitProgress(onProgress, scanned, saved);

        for (var i = 0; i < toParse.length; i += parseBatchSize) {
          if (_cancelRequested) break;

          final batch = toParse.sublist(
            i,
            i + parseBatchSize > toParse.length ? toParse.length : i + parseBatchSize,
          );

          List<BankTransaction> parsed;
          try {
            if (batch.length > 10) {
              final maps = await compute(parseSmsBatch, batch);
              parsed = maps.map(BankTransaction.fromMap).toList();
            } else {
              parsed = _parseBatchInline(batch);
            }
          } catch (_) {
            parsed = _parseBatchInline(batch);
          }

          final inserted = await _repository.insertTransactionsBatch(parsed);
          saved += inserted;
          _savedCount = saved;
          _parsedCount += parsed.length;

          for (final tx in parsed) {
            final dateMs = tx.smsDate ?? tx.timestamp?.millisecondsSinceEpoch;
            if (dateMs != null) {
              if (dateMs > savedNewestSmsDate) savedNewestSmsDate = dateMs;
              if (deepestInRun == 0 || dateMs < deepestInRun) {
                deepestInRun = dateMs;
              }
            }
          }

          if (mode == SyncMode.deep && batch.isNotEmpty) {
            final oldestInBatch = batch
                .map((m) => m.dateMs ?? nowMs)
                .reduce((a, b) => a < b ? a : b);
            if (deepestInRun == 0 || oldestInBatch < deepestInRun) {
              deepestInRun = oldestInBatch;
            }
            await _db.updateSyncMetadata(deepestSyncTimestamp: deepestInRun);
          }

          _emitProgress(onProgress, scanned, saved);
          notifyListeners();
          if (mode == SyncMode.deep) {
            await Future<void>.delayed(const Duration(milliseconds: 50));
          }
        }
      }

      if (saved > 0 && savedNewestSmsDate > (lastSync ?? 0)) {
        await _db.updateSyncMetadata(lastSyncTimestamp: savedNewestSmsDate);
      }
      if (mode == SyncMode.deep) {
        if (deepestInRun > 0) {
          await _db.updateSyncMetadata(deepestSyncTimestamp: deepestInRun);
        }
        await _db.markFirstSyncCompleted();
      }
      final total = await _db.countAll();
      await _db.updateSyncMetadata(totalTransactions: total);

      _setState(SyncState.success);
      notifyListeners();

      return SyncResult(
        scanned: scanned,
        parsed: _parsedCount,
        saved: saved,
        state: SyncState.success,
        activeBankCount: activeSenders.length,
        mode: mode,
      );
    } catch (e) {
      _setState(SyncState.error, e.toString());
      notifyListeners();
      return SyncResult(
        scanned: _scannedCount,
        parsed: _parsedCount,
        saved: _savedCount,
        error: e.toString(),
        state: SyncState.error,
        activeBankCount: _activeBankCount,
        mode: mode,
      );
    }
  }

  void _emitProgress(
    void Function(SyncProgress progress)? onProgress,
    int scanned,
    int saved,
  ) {
    onProgress?.call(
      SyncProgress(
        scanned: scanned,
        parsed: _parsedCount,
        saved: saved,
        totalEstimate: _totalEstimate,
        message: _progressMessage,
      ),
    );
  }

  Future<List<BankTransaction>> importSamples(List<String> bodies) async {
    final activeSenders = await _bankSenders.getActiveSenders();
    final parsed = <BankTransaction>[];
    for (final body in bodies) {
      BankTransaction? tx;
      for (final sender in activeSenders) {
        tx = _parser.parseForSender(
          body,
          bankSender: sender,
          sender: sender.senderAddress,
        );
        if (tx != null) break;
      }
      tx ??= _parser.parse(body);
      if (tx != null && tx.type != TransactionType.systemNotice) {
        parsed.add(tx);
      }
    }
    await _repository.insertTransactionsBatch(parsed);
    final total = await _db.countAll();
    await _db.updateSyncMetadata(totalTransactions: total);
    return parsed;
  }

  List<BankTransaction> _parseBatchInline(List<SmsParseInput> batch) {
    final parsed = <BankTransaction>[];
    for (final item in batch) {
      final bankSender = BankSender(
        id: item.bankId,
        displayName: item.bankDisplayName,
        senderAddress: item.sender,
        parserType: ParserType.fromDb(item.parserType),
        isBuiltIn: false,
        customRegexPattern: item.customRegex,
      );
      final tx = _parser.parseForSender(
        item.body,
        bankSender: bankSender,
        smsDate: item.dateMs,
        sender: item.sender,
      );
      if (tx != null && tx.type != TransactionType.systemNotice) {
        parsed.add(tx);
      }
    }
    return parsed;
  }

  Future<void> resetSync() => _db.resetSyncMetadata();

  Future<SyncMetadata> getSyncMetadata() => _db.getSyncMetadata();

  void _setState(SyncState s, [String? error]) {
    _state = s;
    _lastError = error;
    if (s != SyncState.error) _lastError = null;
  }
}

SyncState permissionResultToState(PermissionStatus status) {
  if (status.isGranted) return SyncState.success;
  if (status.isPermanentlyDenied) return SyncState.permissionPermanentlyDenied;
  return SyncState.permissionDenied;
}
