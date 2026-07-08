import 'dart:convert';
import 'dart:io';

import 'package:excel/excel.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';

import '../models/transaction.dart';
import 'transaction_repository.dart';

enum ExportFormat { csv, excel, json }

class ExportResult {
  const ExportResult({required this.path, required this.transactionCount});

  final String path;
  final int transactionCount;
}

class ExportService {
  ExportService({TransactionRepository? repository})
      : _repository = repository ?? TransactionRepository();

  final TransactionRepository _repository;
  Directory? _testOutputDir;

  @visibleForTesting
  void setTestOutputDir(Directory dir) => _testOutputDir = dir;
  static final _dateFmt = DateFormat('yyyy-MM-dd HH:mm');
  static final _stampFmt = DateFormat('yyyy-MM-dd');

  Future<ExportResult> exportTransactions({
    required ExportFormat format,
    DateTime? startDate,
    DateTime? endDate,
    List<String>? bankFilter,
  }) async {
    var txs = await _repository.getAll(from: startDate, to: endDate);
    if (bankFilter != null && bankFilter.isNotEmpty) {
      final banks = bankFilter.toSet();
      txs = txs.where((t) => banks.contains(t.bankName)).toList();
    }

    final stamp = _stampFmt.format(DateTime.now());
    final file = switch (format) {
      ExportFormat.csv => await _exportCsv(txs, stamp),
      ExportFormat.excel => await _exportExcel(txs, stamp, startDate, endDate),
      ExportFormat.json => await _exportJson(txs, stamp),
    };

    return ExportResult(path: file.path, transactionCount: txs.length);
  }

  Future<void> shareExport(String path) async {
    await Share.shareXFiles(
      [XFile(path)],
      text: 'SpendWise Export',
    );
  }

  Future<File> _exportCsv(List<BankTransaction> txs, String stamp) async {
    const header =
        'Date,Time,Bank,Card,Merchant,Category,Type,Amount,Currency,Balance After,Reference #';
    final buf = StringBuffer('$header\n');

    for (final tx in txs) {
      final when = _txDate(tx);
      buf.writeln([
        DateFormat('yyyy-MM-dd').format(when),
        DateFormat('HH:mm').format(when),
        _csv(tx.bankName),
        _csv(tx.cardOrAccount ?? tx.cardLast4 ?? ''),
        _csv(tx.merchant ?? tx.counterparty ?? ''),
        _csv(tx.category ?? ''),
        _csv(tx.creditDebitLabel),
        tx.amount.toStringAsFixed(2),
        tx.currency,
        _formatBalance(tx),
        _csv(tx.reference ?? ''),
      ].join(','));
    }

    return _writeFile('spendwise_export_$stamp.csv', buf.toString());
  }

  Future<File> _exportExcel(
    List<BankTransaction> txs,
    String stamp,
    DateTime? from,
    DateTime? to,
  ) async {
    final excel = Excel.createExcel();
    final sheet = excel['Transactions'];
    excel.delete('Sheet1');

    const headers = [
      'Date', 'Time', 'Bank', 'Card', 'Merchant', 'Category',
      'Type', 'Amount', 'Currency', 'Balance After', 'Reference #',
    ];
    for (var c = 0; c < headers.length; c++) {
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 0)).value =
          TextCellValue(headers[c]);
    }

    for (var r = 0; r < txs.length; r++) {
      final tx = txs[r];
      final when = _txDate(tx);
      final balance = tx.availableBalance ?? tx.balanceAfter;
      final row = [
        DateFormat('yyyy-MM-dd').format(when),
        DateFormat('HH:mm').format(when),
        tx.bankName,
        tx.cardOrAccount ?? tx.cardLast4 ?? '',
        tx.merchant ?? tx.counterparty ?? '',
        tx.category ?? '',
        tx.creditDebitLabel,
        tx.amount.toStringAsFixed(2),
        tx.currency,
        balance?.toStringAsFixed(2) ?? '',
        tx.reference ?? '',
      ];
      for (var c = 0; c < row.length; c++) {
        sheet
            .cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: r + 1))
            .value = TextCellValue(row[c]);
      }
    }

    final summary = excel['Summary'];
    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month);
    final spent = await _repository.monthToDateTotal();
    final income = await _repository.monthToDateIncome();
    final merchants = await _repository.merchantTotals();
    final categories = await _repository.categoryTotals();
    final categoryTotal = categories.values.fold(0.0, (a, b) => a + b);

    summary.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0)).value =
        TextCellValue('Metric');
    summary.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: 0)).value =
        TextCellValue('Value');
    summary.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 1)).value =
        TextCellValue('Total Spent (${DateFormat('MMM yyyy').format(monthStart)})');
    summary.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: 1)).value =
        TextCellValue(spent.toStringAsFixed(2));
    summary.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 2)).value =
        TextCellValue('Total Income');
    summary.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: 2)).value =
        TextCellValue(income.toStringAsFixed(2));
    summary.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 3)).value =
        TextCellValue('Net Savings');
    summary.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: 3)).value =
        TextCellValue((income - spent).toStringAsFixed(2));

    var row = 5;
    summary.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row)).value =
        TextCellValue('Top Merchants');
    row++;
    final topMerchants = merchants.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    for (final e in topMerchants.take(5)) {
      summary.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row)).value =
          TextCellValue(e.key);
      summary.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row)).value =
          TextCellValue(e.value.toStringAsFixed(2));
      row++;
    }

    row++;
    summary.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row)).value =
        TextCellValue('Category Breakdown');
    row++;
    summary.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row)).value =
        TextCellValue('Category');
    summary.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row)).value =
        TextCellValue('Amount');
    summary.cell(CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: row)).value =
        TextCellValue('%');
    row++;
    for (final e in categories.entries) {
      final pct = categoryTotal > 0 ? (e.value / categoryTotal * 100) : 0;
      summary.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row)).value =
          TextCellValue(e.key);
      summary.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row)).value =
          TextCellValue(e.value.toStringAsFixed(2));
      summary.cell(CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: row)).value =
          TextCellValue('${pct.toStringAsFixed(1)}%');
      row++;
    }

    final bytes = excel.encode()!;
    return _writeBytes('spendwise_export_$stamp.xlsx', bytes);
  }

  Future<File> _exportJson(List<BankTransaction> txs, String stamp) async {
    final data = txs
        .map(
          (tx) => {
            ...tx.toMap(),
            'rawSms': tx.rawMessage,
          },
        )
        .toList();
    return _writeFile('spendwise_backup_$stamp.json', jsonEncode(data));
  }

  String _csv(String value) {
    if (value.contains(',') || value.contains('"') || value.contains('\n')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }

  String _formatBalance(BankTransaction tx) {
    final balance = tx.availableBalance ?? tx.balanceAfter;
    return balance?.toStringAsFixed(2) ?? '';
  }

  DateTime _txDate(BankTransaction tx) {
    return tx.timestamp ??
        DateTime.fromMillisecondsSinceEpoch(tx.smsDate ?? 0);
  }

  Future<File> _writeFile(String name, String content) async {
    final dir = await _exportDir();
    final docsFile = File('${dir.path}/$name');
    await docsFile.writeAsString(content);

    if (Platform.isAndroid && _testOutputDir == null) {
      await _copyToDownloadsIfPossible(docsFile, name);
    }
    return docsFile;
  }

  Future<File> _writeBytes(String name, List<int> bytes) async {
    final dir = await _exportDir();
    final docsFile = File('${dir.path}/$name');
    await docsFile.writeAsBytes(bytes);

    if (Platform.isAndroid && _testOutputDir == null) {
      await _copyToDownloadsIfPossible(docsFile, name);
    }
    return docsFile;
  }

  Future<Directory> _exportDir() async {
    if (_testOutputDir != null) return _testOutputDir!;
    return getApplicationDocumentsDirectory();
  }

  Future<void> _copyToDownloadsIfPossible(File source, String name) async {
    try {
      if (await Permission.storage.request().isGranted ||
          await Permission.manageExternalStorage.request().isGranted) {
        final downloads = Directory('/storage/emulated/0/Download');
        if (await downloads.exists()) {
          await source.copy('${downloads.path}/$name');
        }
      }
    } catch (_) {
      // Scoped storage may block copy; documents dir copy still works.
    }
  }

  /// Legacy single-format export.
  Future<File> export(ExportFormat format) async {
    final result = await exportTransactions(format: format);
    return File(result.path);
  }

  Future<void> shareFile(File file) => shareExport(file.path);
}
