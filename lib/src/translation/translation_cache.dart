import 'dart:async';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Contract for caching translated strings/HTML.
abstract class TranslationCacheStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> clear({String? keyPrefix});
}

/// Fast synchronous-friendly in-memory true-LRU translation cache.
class MemoryTranslationCacheStore implements TranslationCacheStore {
  final int maxEntries;
  final Map<String, String> _map = {};

  MemoryTranslationCacheStore({this.maxEntries = 1000});

  int get length => _map.length;

  bool containsKey(String key) => _map.containsKey(key);

  /// Reads [key] synchronously and promotes it as most-recently-used.
  String? readSync(String key) {
    final value = _map.remove(key);
    if (value != null) {
      _map[key] = value;
    }
    return value;
  }

  /// Writes [key] synchronously with LRU eviction.
  void writeSync(String key, String value) {
    if (maxEntries <= 0) return;
    _map.remove(key);
    if (_map.length >= maxEntries) {
      _map.remove(_map.keys.first);
    }
    _map[key] = value;
  }

  @override
  Future<String?> read(String key) async => readSync(key);

  @override
  Future<void> write(String key, String value) async => writeSync(key, value);

  @override
  Future<void> clear({String? keyPrefix}) async {
    if (keyPrefix == null) {
      _map.clear();
      return;
    }
    _map.removeWhere((k, _) => k.startsWith(keyPrefix));
  }
}

/// Two-tier translation cache (in-memory LRU + SharedPreferences disk persistence)
/// with optional TTL expiration, serialized startup loading, and coalesced disk flushes.
class SharedPrefsTranslationCacheStore implements TranslationCacheStore {
  final String storageKey;
  final Duration? ttl;
  final int maxEntries;
  final MemoryTranslationCacheStore _memory;
  final Map<String, _CachedEntry> _diskMap = {};

  Future<void>? _loadFuture;
  bool _loaded = false;
  bool _needsFlush = false;
  Completer<void>? _flushCompleter;

  SharedPrefsTranslationCacheStore({
    this.storageKey = 'bhasha_kit_translation_cache_v1',
    this.ttl,
    this.maxEntries = 500,
  }) : _memory = MemoryTranslationCacheStore(maxEntries: maxEntries);

  bool _isExpired(int ts, int now) =>
      ttl != null && now - ts > ttl!.inMilliseconds;

  Future<void> _ensureLoaded() {
    if (_loaded) return Future<void>.value();
    return _loadFuture ??= _loadFromDisk();
  }

  Future<void> _loadFromDisk() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          final now = DateTime.now().millisecondsSinceEpoch;
          for (final entry in decoded.entries) {
            final v = entry.value;
            if (v is Map<String, dynamic> && v['v'] is String) {
              final ts = (v['t'] as num?)?.toInt() ?? now;
              if (_isExpired(ts, now)) continue;
              _diskMap[entry.key] = _CachedEntry(
                value: v['v'] as String,
                ts: ts,
              );
              _memory.writeSync(entry.key, v['v'] as String);
            }
          }
        }
      }
    } catch (_) {
      // Ignore corrupt cache gracefully
    } finally {
      _loaded = true;
      _loadFuture = null;
    }
  }

  /// Coalesces rapid concurrent writes into a single disk serialization.
  Future<void> flush() {
    _needsFlush = true;
    if (_flushCompleter != null) return _flushCompleter!.future;
    final completer = Completer<void>();
    _flushCompleter = completer;

    Future<void>.delayed(Duration.zero, () async {
      try {
        while (_needsFlush) {
          _needsFlush = false;
          await _writeToDisk();
        }
      } finally {
        _flushCompleter = null;
        if (!completer.isCompleted) {
          completer.complete();
        }
      }
    });

    return completer.future;
  }

  Future<void> _writeToDisk() async {
    try {
      final now = DateTime.now().millisecondsSinceEpoch;
      if (ttl != null) {
        _diskMap.removeWhere((_, e) => _isExpired(e.ts, now));
      }
      final prefs = await SharedPreferences.getInstance();
      final payload = _diskMap.map(
        (k, e) => MapEntry(k, {'v': e.value, 't': e.ts}),
      );
      await prefs.setString(storageKey, jsonEncode(payload));
    } catch (_) {
      // Non-fatal persistence error
    }
  }

  @override
  Future<String?> read(String key) async {
    await _ensureLoaded();
    final disk = _diskMap[key];
    if (disk == null) return _memory.readSync(key);
    final now = DateTime.now().millisecondsSinceEpoch;
    if (_isExpired(disk.ts, now)) {
      _diskMap.remove(key);
      await _memory.clear(keyPrefix: key);
      return null;
    }
    // Promote in LRU order
    _diskMap.remove(key);
    _diskMap[key] = disk;
    _memory.writeSync(key, disk.value);
    return disk.value;
  }

  @override
  Future<void> write(String key, String value) async {
    await _ensureLoaded();
    if (maxEntries <= 0) return;
    _memory.writeSync(key, value);
    _diskMap.remove(key);
    if (_diskMap.length >= maxEntries) {
      _diskMap.remove(_diskMap.keys.first);
    }
    _diskMap[key] = _CachedEntry(
      value: value,
      ts: DateTime.now().millisecondsSinceEpoch,
    );
    await flush();
  }

  @override
  Future<void> clear({String? keyPrefix}) async {
    await _ensureLoaded();
    await _memory.clear(keyPrefix: keyPrefix);
    if (keyPrefix == null) {
      _diskMap.clear();
    } else {
      _diskMap.removeWhere((k, _) => k.startsWith(keyPrefix));
    }
    await flush();
  }
}

class _CachedEntry {
  final String value;
  final int ts;
  const _CachedEntry({required this.value, required this.ts});
}
