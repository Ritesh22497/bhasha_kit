import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/bhasha_config.dart';
import '../config/bhasha_language.dart';
import '../config/bhasha_typography.dart';
import '../translation/translation_engine.dart';

/// Provider-compatible [ChangeNotifier] managing the active [BhashaLanguage],
/// translation engine, typography rules, dynamic dictionary updates, and
/// persistence hooks.
class BhashaProvider extends ChangeNotifier {
  BhashaConfig _config;
  late final BhashaTranslationEngine engine;

  late BhashaLanguage _currentLanguage;
  final Completer<void> _initCompleter = Completer<void>();
  bool _isInitialized = false;
  bool _languageOverridden = false;
  bool _disposed = false;
  int _dictionaryVersion = 0;

  BhashaProvider({BhashaConfig? config})
    : _config = config ?? const BhashaConfig() {
    if (_config.languages.isEmpty) {
      throw ArgumentError.value(
        _config.languages,
        'config.languages',
        'languages list cannot be empty',
      );
    }
    engine = BhashaTranslationEngine(_config);
    _currentLanguage = BhashaLanguage.findByCode(
      _config.languages,
      _config.defaultLanguageCode,
    );
    if (_config.persistSelection || _config.onLoadLanguage != null) {
      _loadSavedLanguage();
    } else {
      _isInitialized = true;
      _initCompleter.complete();
    }
  }

  BhashaConfig get config => _config;
  List<BhashaLanguage> get supportedLanguages => _config.languages;
  BhashaLanguage get currentLanguage => _currentLanguage;
  String get currentLanguageCode => _currentLanguage.code;
  Locale get currentLocale => _currentLanguage.locale;
  bool get isRtl => _currentLanguage.isRtl;
  TextDirection get textDirection =>
      isRtl ? TextDirection.rtl : TextDirection.ltr;
  bool get isInitialized => _isInitialized;
  Future<void> get initialized => _initCompleter.future;

  /// Increments whenever [updateConfig] or [updateDictionary] changes translations.
  int get dictionaryVersion => _dictionaryVersion;

  BhashaTypography? get currentTypography =>
      _config.enableSmartTypography
          ? BhashaTypographyHelper.resolve(
            languageCode: _currentLanguage.code,
            override: _currentLanguage.typography,
          )
          : _currentLanguage.typography;

  Future<void> _loadSavedLanguage() async {
    try {
      String? savedCode;
      if (_config.onLoadLanguage != null) {
        savedCode = await _config.onLoadLanguage!();
      } else {
        final prefs = await SharedPreferences.getInstance();
        savedCode = prefs.getString(_config.storageKey);
      }

      if (!_disposed &&
          !_languageOverridden &&
          savedCode != null &&
          savedCode.isNotEmpty) {
        final next = BhashaLanguage.tryFindByCode(_config.languages, savedCode);
        if (next != null && next.code != _currentLanguage.code) {
          _currentLanguage = next;
        }
      }
    } catch (_) {
      // Ignore storage read failures gracefully
    } finally {
      _isInitialized = true;
      if (!_initCompleter.isCompleted) {
        _initCompleter.complete();
      }
      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  /// Switches the active language, persists it, and notifies all listeners.
  /// If [code] does not match any supported language in `config.languages`,
  /// this method is a safe no-op.
  Future<void> changeLanguage(String code) async {
    final next = BhashaLanguage.tryFindByCode(_config.languages, code);
    if (next == null) {
      debugPrint('BhashaKit: ignoring unknown language code "$code".');
      return;
    }

    _languageOverridden = true;
    if (next.code == _currentLanguage.code) return;

    final previous = _currentLanguage;
    _currentLanguage = next;
    if (!_disposed) {
      notifyListeners();
    }

    _config.onLanguageChanged?.call(previous, next);

    try {
      if (_config.onSaveLanguage != null) {
        await _config.onSaveLanguage!(next.code);
      } else if (_config.persistSelection) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_config.storageKey, next.code);
      }
    } catch (_) {
      // Non-fatal persistence failure
    }
  }

  /// Updates configuration at runtime (for example after fetching remote
  /// dictionaries or updating `protectedTerms`).
  void updateConfig(BhashaConfig nextConfig) {
    if (nextConfig.languages.isEmpty) {
      throw ArgumentError.value(
        nextConfig.languages,
        'nextConfig.languages',
        'languages list cannot be empty',
      );
    }
    _config = nextConfig;
    engine.updateConfig(nextConfig);
    _currentLanguage =
        BhashaLanguage.tryFindByCode(
          nextConfig.languages,
          _currentLanguage.code,
        ) ??
        BhashaLanguage.findByCode(
          nextConfig.languages,
          nextConfig.defaultLanguageCode,
        );
    _dictionaryVersion++;
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// Merges (or replaces) static dictionary entries at runtime and rebuilds
  /// listening widgets.
  void updateDictionary(
    Map<String, Map<String, String>> entries, {
    bool merge = true,
  }) {
    final updated = <String, Map<String, String>>{};
    if (merge) {
      _config.dictionary.forEach((lang, map) {
        updated[lang.toLowerCase()] = Map<String, String>.from(map);
      });
    }
    entries.forEach((lang, map) {
      final code = lang.toLowerCase();
      final target = updated.putIfAbsent(code, () => <String, String>{});
      target.addAll(map);
    });
    updateConfig(_config.copyWith(dictionary: updated));
  }

  /// Synchronous dictionary lookup with `{placeholder}` substitution.
  /// Also interpolates [params] when [keyOrText] is returned directly as fallback.
  String tr(String keyOrText, {Map<String, String>? params}) {
    return engine.lookupDictionary(
          keyOrText,
          _currentLanguage.code,
          params: params,
        ) ??
        BhashaTranslationEngine.applyParams(keyOrText, params);
  }

  /// Synchronous plural-aware dictionary lookup checking `${key}_zero`,
  /// `${key}_one`, `${key}_other`, and falling back to [key].
  String trPlural(
    String key,
    int count, {
    Map<String, String>? params,
  }) {
    final effectiveParams = <String, String>{
      'count': count.toString(),
      if (params != null) ...params,
    };
    return engine.lookupPlural(
          key,
          count,
          _currentLanguage.code,
          params: effectiveParams,
        ) ??
        BhashaTranslationEngine.applyParams(key, effectiveParams);
  }

  /// Dynamic async text translation for programmatic calls (snackbars, dialogs, TTS).
  Future<String> translate(
    String text, {
    String? targetLanguageCode,
    Map<String, String>? params,
  }) => engine.translateText(
    text,
    targetLanguageCode ?? _currentLanguage.code,
    params: params,
  );

  /// Dynamic async batch translation with bounded concurrency for pre-warming feeds.
  Future<List<String>> translateBatch(
    List<String> texts, {
    String? targetLanguageCode,
  }) => engine.translateBatch(
    texts,
    targetLanguageCode ?? _currentLanguage.code,
  );

  /// Dynamic async HTML translation preserving markup & tag spacing.
  Future<String> translateHtml(
    String html, {
    String? targetLanguageCode,
  }) => engine.translateHtml(
    html,
    targetLanguageCode ?? _currentLanguage.code,
  );

  /// Clears cached translations (all languages or a specific [languageCode]).
  Future<void> clearCache({String? languageCode}) =>
      engine.clearCache(languageCode: languageCode);

  /// Tunes a [ThemeData] for the active language typography when enabled.
  ThemeData applyTheme(ThemeData base) {
    if (!_config.enableSmartTypography) return base;
    return BhashaTypographyHelper.applyToTheme(
      base,
      languageCode: _currentLanguage.code,
      override: _currentLanguage.typography,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Convenient `BuildContext` helpers for Provider-based access.
extension BhashaBuildContextX on BuildContext {
  /// Reads/watches [BhashaProvider] from the widget tree.
  BhashaProvider get bhasha => Provider.of<BhashaProvider>(this, listen: true);

  /// Non-listening access to [BhashaProvider] (safe in callbacks).
  BhashaProvider get bhashaRead =>
      Provider.of<BhashaProvider>(this, listen: false);

  /// Instant dictionary translation using the active language.
  String tr(String keyOrText, {Map<String, String>? params}) =>
      Provider.of<BhashaProvider>(this, listen: true)
          .tr(keyOrText, params: params);

  /// Instant pluralized dictionary translation using the active language.
  String trPlural(String key, int count, {Map<String, String>? params}) =>
      Provider.of<BhashaProvider>(this, listen: true)
          .trPlural(key, count, params: params);
}
