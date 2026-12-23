import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';

import 'app/debt_app.dart';
import 'core/services/error_log.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    unawaited(
      ErrorLog.record('FlutterError', details.exception, details.stack),
    );
  };
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    unawaited(ErrorLog.record('PlatformDispatcher', error, stack));
    return true;
  };
  runZonedGuarded(
    () => runApp(const DebtApp()),
    (Object error, StackTrace stack) =>
        unawaited(ErrorLog.record('Zone', error, stack)),
  );
}