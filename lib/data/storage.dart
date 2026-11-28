import 'package:hive_ce_flutter/hive_flutter.dart';

/// Everything the app keeps on the phone. Nothing is uploaded.
abstract class AppStorage {
  String? read(String key);
  Future<void> write(String key, String value);

  /// Custom universities as JSON strings, keyed by id.
  Map<String, String> readCustomUniversities();
  Future<void> putCustomUniversity(String id, String json);
  Future<void> deleteCustomUniversity(String id);
}

class HiveStorage implements AppStorage {
  HiveStorage._(this._app, this._custom);

  static const _appBox = 'app';
  static const _customBox = 'custom_universities';

  static Future<HiveStorage> open() async {
    await Hive.initFlutter();
    final app = await _openSafely(_appBox);
    final custom = await _openSafely(_customBox);
    return HiveStorage._(app, custom);
  }

  /// A corrupted box (e.g. phone died mid-write) must never stop the app from
  /// starting: drop that box and start it empty.
  static Future<Box<String>> _openSafely(String name) async {
    try {
      return await Hive.openBox<String>(name);
    } catch (_) {
      try {
        await Hive.deleteBoxFromDisk(name);
      } catch (_) {}
      return Hive.openBox<String>(name);
    }
  }

  final Box<String> _app;
  final Box<String> _custom;

  @override
  String? read(String key) => _app.get(key);

  @override
  Future<void> write(String key, String value) => _app.put(key, value);

  @override
  Map<String, String> readCustomUniversities() => {
    for (final k in _custom.keys) k.toString(): _custom.get(k)!,
  };

  @override
  Future<void> putCustomUniversity(String id, String json) =>
      _custom.put(id, json);

  @override
  Future<void> deleteCustomUniversity(String id) => _custom.delete(id);
}

/// In-memory storage for tests.
class MemoryStorage implements AppStorage {
  final Map<String, String> values = {};
  final Map<String, String> custom = {};

  @override
  String? read(String key) => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Map<String, String> readCustomUniversities() => Map.of(custom);

  @override
  Future<void> putCustomUniversity(String id, String json) async =>
      custom[id] = json;

  @override
  Future<void> deleteCustomUniversity(String id) async => custom.remove(id);
}
