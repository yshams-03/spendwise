import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Slide-from-right navigation (Cupertino-style on all platforms).
class AppRoutes {
  static Future<T?> push<T>(BuildContext context, Widget page) {
    return Navigator.of(context).push<T>(
      CupertinoPageRoute<T>(builder: (_) => page),
    );
  }
}
