import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

class ErrorLogger {
  ErrorLogger._();
  static final ErrorLogger instance = ErrorLogger._();

  File? _logFile;

  Future<File> get logFile async {
    if (_logFile != null) return _logFile!;
    final dir = await getApplicationDocumentsDirectory();
    _logFile = File('${dir.path}/error_log.txt');
    return _logFile!;
  }

  Future<void> log(Object error, [StackTrace? stack]) async {
    try {
      final file = await logFile;
      final line =
          '[${DateTime.now().toIso8601String()}] $error\n${stack ?? ''}\n';
      await file.writeAsString(line, mode: FileMode.append);
    } catch (_) {
      debugPrint('ErrorLogger failed: $error');
    }
  }
}

void setupGlobalErrorHandling() {
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    ErrorLogger.instance.log(details.exception, details.stack);
  };

  runZonedGuarded(
    () {},
    (error, stack) {
      ErrorLogger.instance.log(error, stack);
    },
  );
}
