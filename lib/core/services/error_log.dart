import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// سجل آخر الأخطاء داخل التطبيق، لتشخيص أي خروج مفاجئ لاحقًا.
/// يُحفظ في مجلد مستندات التطبيق ولا يدخل النسخ الاحتياطي.
class ErrorLog {
  ErrorLog._();

  static const String _fileName = 'last_errors.log';
  static const int _maxChars = 20000;

  static Future<File> _file() async {
    final Directory dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$_fileName');
  }

  static Future<void> record(
    String context,
    Object error, [
    StackTrace? stack,
  ]) async {
    try {
      final File f = await _file();
      final String entry =
          '[${DateTime.now().toIso8601String()}] $context\n$error\n'
          '${stack ?? ''}\n---\n';
      String old = '';
      if (await f.exists()) old = await f.readAsString();
      String all = entry + old;
      if (all.length > _maxChars) all = all.substring(0, _maxChars);
      await f.writeAsString(all, flush: true);
    } catch (_) {
      // التسجيل نفسه يجب ألا يُسقط التطبيق أبدًا.
    }
  }

  static Future<String> read() async {
    try {
      final File f = await _file();
      if (!await f.exists()) return '';
      return await f.readAsString();
    } catch (_) {
      return '';
    }
  }

  static Future<void> clear() async {
    try {
      final File f = await _file();
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }
}
