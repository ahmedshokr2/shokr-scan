import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'models.dart';

/// سجل محلي على الجهاز بس: آخر الفحوصات + الكود + آخر لينك.
/// مفيش أي حساب ومفيش أي حاجة بتتبعت في أي مكان.
abstract class Store {
  Future<List<ScanReport>> history();
  Future<void> addScan(ScanReport report);
  Future<void> clearHistory();
  Future<Map<String, dynamic>> settings();
  Future<void> saveSettings(Map<String, dynamic> values);
}

class FileStore implements Store {
  FileStore({this.maxItems = 20});

  final int maxItems;

  Future<File> _file(String name) async {
    final dir = await getApplicationSupportDirectory();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return File('${dir.path}/$name');
  }

  @override
  Future<List<ScanReport>> history() async {
    try {
      final file = await _file('history.json');
      if (!await file.exists()) return [];
      final raw = jsonDecode(await file.readAsString());
      if (raw is! List) return [];
      return raw
          .whereType<Map<String, dynamic>>()
          .map(ScanReport.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }

  @override
  Future<void> addScan(ScanReport report) async {
    final items = await history();
    final list = [report, ...items.where((r) => r.target != report.target)];
    final trimmed = list.take(maxItems).toList();
    final file = await _file('history.json');
    await file.writeAsString(jsonEncode(trimmed.map((r) => r.toJson()).toList()));
  }

  @override
  Future<void> clearHistory() async {
    final file = await _file('history.json');
    if (await file.exists()) await file.delete();
  }

  @override
  Future<Map<String, dynamic>> settings() async {
    try {
      final file = await _file('settings.json');
      if (!await file.exists()) return {};
      final raw = jsonDecode(await file.readAsString());
      return raw is Map<String, dynamic> ? raw : {};
    } catch (_) {
      return {};
    }
  }

  @override
  Future<void> saveSettings(Map<String, dynamic> values) async {
    final file = await _file('settings.json');
    final current = await settings();
    await file.writeAsString(jsonEncode({...current, ...values}));
  }
}

/// نسخة في الذاكرة للاختبارات واللقطات.
class MemoryStore implements Store {
  MemoryStore([List<ScanReport>? seed]) : _items = [...?seed];

  final List<ScanReport> _items;
  Map<String, dynamic> _settings = {};

  @override
  Future<List<ScanReport>> history() async => List.unmodifiable(_items);

  @override
  Future<void> addScan(ScanReport report) async {
    _items
      ..removeWhere((r) => r.target == report.target)
      ..insert(0, report);
  }

  @override
  Future<void> clearHistory() async => _items.clear();

  @override
  Future<Map<String, dynamic>> settings() async => Map.of(_settings);

  @override
  Future<void> saveSettings(Map<String, dynamic> values) async => _settings = {..._settings, ...values};
}
