import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/bhasha_config.dart';
import '../config/bhasha_language.dart';
import '../config/bhasha_typography.dart';
import '../translation/translation_engine.dart';

/// Provider-compatible [ChangeNotifier] managing the active [BhashaLanguage],
/// translation engine, typography rules, dynamic dictionary updates,
/// per-language conversion ON/OFF toggles, structured API data conversion,
/// and persistence hooks.
class BhashaProvider extends ChangeNotifier {
  BhashaConfig _config;
  late final BhashaTranslationEngine engine;

  late BhashaLanguage _currentLanguage;
  final Completer<void> _initCompleter = Completer<void>();
  bool _isInitialized = false;
  bool _languageOverridden = false;
  bool _conversionOverridden = false;
  bool _disposed = false;
  int _dictionaryVersion = 0;
  int _conversionVersion = 0;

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

    final shouldLoadLang =
        _config.persistSelection || _config.onLoadLanguage != null;
    final shouldLoadConversion =
        _config.persistConversionSettings ||
        _config.onLoadConversionSettings != null;

    if (shouldLoadLang || shouldLoadConversion) {
      _loadInitialState(
        loadLanguage: shouldLoadLang,
        loadConversion: shouldLoadConversion,
      );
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

  /// Increments whenever dynamic conversion ON/OFF flags or dictionaries change.
  int get conversionVersion => _conversionVersion;

  /// Whether master dynamic conversion is currently ON.
  bool get isDynamicTranslationEnabled => engine.isDynamicTranslationEnabled;

  /// Per-language conversion toggle value (ignoring the master switch).
  bool isLanguageConversionFlagEnabled(String code) =>
      engine.languageConversionStates[code.toLowerCase()] ?? true;

  /// Returns `true` when dynamic conversion is active for [code]
  /// (requires both master switch ON and [code] enabled).
  bool isConversionEnabledFor(String code) =>
      engine.isConversionEnabledFor(code);

  /// Languages whose dynamic conversion is currently enabled.
  List<BhashaLanguage> get enabledConversionLanguages => _config.languages
      .where((lang) => isConversionEnabledFor(lang.code))
      .toList(growable: false);

  BhashaTypography? get currentTypography =>
      _config.enableSmartTypography
          ? BhashaTypographyHelper.resolve(
            languageCode: _currentLanguage.code,
            override: _currentLanguage.typography,
          )
          : _currentLanguage.typography;

  Future<void> _loadInitialState({
    required bool loadLanguage,
    required bool loadConversion,
  }) async {
    try {
      SharedPreferences? prefs;
      if ((loadLanguage && _config.onLoadLanguage == null) ||
          (loadConversion && _config.onLoadConversionSettings == null)) {
        prefs = await SharedPreferences.getInstance();
      }

      if (loadLanguage) {
        String? savedCode;
        if (_config.onLoadLanguage != null) {
          savedCode = await _config.onLoadLanguage!();
        } else {
          savedCode = prefs?.getString(_config.storageKey);
        }

        if (!_disposed &&
            !_languageOverridden &&
            savedCode != null &&
            savedCode.isNotEmpty) {
          final next = BhashaLanguage.tryFindByCode(
            _config.languages,
            savedCode,
          );
          if (next != null && next.code != _currentLanguage.code) {
            _currentLanguage = next;
          }
        }
      }

      if (loadConversion && !_disposed && !_conversionOverridden) {
        Map<String, dynamic>? savedSettings;
        if (_config.onLoadConversionSettings != null) {
          savedSettings = await _config.onLoadConversionSettings!();
        } else {
          final raw = prefs?.getString(_config.conversionSettingsStorageKey);
          if (raw != null && raw.isNotEmpty) {
            final decoded = jsonDecode(raw);
            if (decoded is Map<String, dynamic>) {
              savedSettings = decoded;
            }
          }
        }

        if (savedSettings != null && !_disposed && !_conversionOverridden) {
          final global = savedSettings['global'];
          if (global is bool) {
            engine.setDynamicTranslationEnabled(global);
          }
          final langs = savedSettings['languages'];
          if (langs is Map) {
            final mapped = <String, bool>{};
            langs.forEach((k, v) {
              if (v is bool) {
                mapped[k.toString().toLowerCase()] = v;
              }
            });
            engine.setConversionStates(mapped);
          }
          _conversionVersion++;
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

  Future<void> _persistConversionSettings() async {
    final payload = <String, dynamic>{
      'global': engine.isDynamicTranslationEnabled,
      'languages': engine.languageConversionStates,
    };
    _config.onConversionSettingsChanged?.call(
      engine.isDynamicTranslationEnabled,
      engine.languageConversionStates,
    );
    try {
      if (_config.onSaveConversionSettings != null) {
        await _config.onSaveConversionSettings!(payload);
      } else if (_config.persistConversionSettings) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _config.conversionSettingsStorageKey,
          jsonEncode(payload),
        );
      }
    } catch (_) {
      // Non-fatal persistence failure
    }
  }

  /// Turns global dynamic conversion ON or OFF and persists the preference.
  /// Static dictionary translations (`tr`) continue working even when OFF.
  Future<void> setDynamicTranslationEnabled(bool enabled) async {
    _conversionOverridden = true;
    if (engine.isDynamicTranslationEnabled == enabled) return;
    engine.setDynamicTranslationEnabled(enabled);
    _conversionVersion++;
    if (!_disposed) {
      notifyListeners();
    }
    await _persistConversionSettings();
  }

  /// Enables or disables dynamic conversion specifically for [code] and
  /// persists the updated toggle map.
  Future<void> setLanguageConversionEnabled(String code, bool enabled) async {
    final normalized = code.toLowerCase();
    _conversionOverridden = true;
    if (isLanguageConversionFlagEnabled(normalized) == enabled) return;
    engine.setLanguageConversionEnabled(normalized, enabled);
    _conversionVersion++;
    if (!_disposed) {
      notifyListeners();
    }
    await _persistConversionSettings();
  }

  /// Toggles dynamic conversion ON/OFF for [code] and returns the new state.
  Future<bool> toggleLanguageConversion(String code) async {
    final next = !isLanguageConversionFlagEnabled(code);
    await setLanguageConversionEnabled(code, next);
    return next;
  }

  /// Bulk-updates per-language conversion ON/OFF flags and persists them.
  Future<void> setConversionLanguages(Map<String, bool> states) async {
    _conversionOverridden = true;
    engine.setConversionStates(states);
    _conversionVersion++;
    if (!_disposed) {
      notifyListeners();
    }
    await _persistConversionSettings();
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
    _conversionVersion++;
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
  void updateConfig(
    BhashaConfig nextConfig, {
    bool preserveConversionStates = true,
  }) {
    if (nextConfig.languages.isEmpty) {
      throw ArgumentError.value(
        nextConfig.languages,
        'nextConfig.languages',
        'languages list cannot be empty',
      );
    }
    _config = nextConfig;
    engine.updateConfig(
      nextConfig,
      preserveConversionStates: preserveConversionStates,
    );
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
    _conversionVersion++;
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

  /// Synchronous dictionary lookup with `{placeholder}` substitution for the active language.
  String tr(String keyOrText, {Map<String, String>? params}) =>
      trFor(keyOrText, _currentLanguage.code, params: params);

  /// Synchronous dictionary lookup targeting a specific [languageCode].
  String trFor(
    String keyOrText,
    String languageCode, {
    Map<String, String>? params,
  }) {
    return engine.lookupDictionary(keyOrText, languageCode, params: params) ??
        BhashaTranslationEngine.applyParams(keyOrText, params);
  }

  /// Synchronous static localization lookup across multiple [languageCodes]
  /// (defaults to all supported languages).
  Map<String, String> trMultiple(
    String keyOrText, {
    List<String>? languageCodes,
    Map<String, String>? params,
  }) {
    final codes =
        languageCodes ??
        _config.languages.map((l) => l.code).toList(growable: false);
    return {
      for (final code in codes) code: trFor(keyOrText, code, params: params),
    };
  }

  /// Synchronous plural-aware dictionary lookup checking `${key}_zero`,
  /// `${key}_one`, `${key}_other`, and falling back to [key].
  String trPlural(String key, int count, {Map<String, String>? params}) {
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
  }) =>
      engine.translateBatch(texts, targetLanguageCode ?? _currentLanguage.code);

  /// Dynamic async HTML translation preserving markup & tag spacing.
  Future<String> translateHtml(String html, {String? targetLanguageCode}) =>
      engine.translateHtml(html, targetLanguageCode ?? _currentLanguage.code);

  /// Converts [text] into multiple languages at once (defaults to all enabled
  /// languages when [targetLanguageCodes] is omitted).
  Future<Map<String, String>> translateToMultiple(
    String text, {
    List<String>? targetLanguageCodes,
    Map<String, String>? params,
    bool onlyEnabled = true,
  }) => engine.translateToMultiple(
    text,
    targetLanguageCodes ??
        _config.languages.map((l) => l.code).toList(growable: false),
    params: params,
    onlyEnabled: onlyEnabled,
  );

  /// Converts [html] into multiple languages at once.
  Future<Map<String, String>> translateHtmlToMultiple(
    String html, {
    List<String>? targetLanguageCodes,
    bool onlyEnabled = true,
  }) => engine.translateHtmlToMultiple(
    html,
    targetLanguageCodes ??
        _config.languages.map((l) => l.code).toList(growable: false),
    onlyEnabled: onlyEnabled,
  );

  /// Translates an API JSON response `Map<String, dynamic>` into the active
  /// (or specified) language, preserving IDs, URLs, timestamps, and non-strings.
  Future<Map<String, dynamic>> translateMap(
    Map<String, dynamic> data, {
    String? targetLanguageCode,
    Set<String>? fields,
    Set<String>? htmlFields,
    Set<String>? excludeFields,
    bool deep = true,
    bool autoDetectHtml = false,
  }) => engine.translateMap(
    data,
    targetLanguageCode ?? _currentLanguage.code,
    fields: fields,
    htmlFields: htmlFields,
    excludeFields: excludeFields,
    deep: deep,
    autoDetectHtml: autoDetectHtml,
  );

  /// Translates a list of API JSON items into the active (or specified) language.
  Future<List<Map<String, dynamic>>> translateList(
    List<Map<String, dynamic>> items, {
    String? targetLanguageCode,
    Set<String>? fields,
    Set<String>? htmlFields,
    Set<String>? excludeFields,
    bool deep = true,
    bool autoDetectHtml = false,
  }) => engine.translateList(
    items,
    targetLanguageCode ?? _currentLanguage.code,
    fields: fields,
    htmlFields: htmlFields,
    excludeFields: excludeFields,
    deep: deep,
    autoDetectHtml: autoDetectHtml,
  );

  /// Converts an API JSON map into multiple languages simultaneously.
  Future<Map<String, Map<String, dynamic>>> translateMapToMultiple(
    Map<String, dynamic> data, {
    List<String>? targetLanguageCodes,
    Set<String>? fields,
    Set<String>? htmlFields,
    Set<String>? excludeFields,
    bool deep = true,
    bool autoDetectHtml = false,
    bool onlyEnabled = true,
  }) => engine.translateMapToMultiple(
    data,
    targetLanguageCodes ??
        _config.languages.map((l) => l.code).toList(growable: false),
    fields: fields,
    htmlFields: htmlFields,
    excludeFields: excludeFields,
    deep: deep,
    autoDetectHtml: autoDetectHtml,
    onlyEnabled: onlyEnabled,
  );

  /// Type-safe API model translation helper (`toJson` -> translate -> `fromJson`).
  Future<T> translateModel<T>(
    T model, {
    required Map<String, dynamic> Function(T) toJson,
    required T Function(Map<String, dynamic>) fromJson,
    String? targetLanguageCode,
    Set<String>? fields,
    Set<String>? htmlFields,
    Set<String>? excludeFields,
    bool deep = true,
    bool autoDetectHtml = false,
  }) => engine.translateModel<T>(
    model,
    targetLanguageCode ?? _currentLanguage.code,
    toJson: toJson,
    fromJson: fromJson,
    fields: fields,
    htmlFields: htmlFields,
    excludeFields: excludeFields,
    deep: deep,
    autoDetectHtml: autoDetectHtml,
  );

  /// Pre-translates and caches [texts] for one or more languages in the
  /// background (ideal during splash or feed preloading to eliminate UI flicker).
  Future<void> prewarmCache(
    List<String> texts, {
    List<String>? targetLanguageCodes,
    bool isHtml = false,
  }) async {
    if (texts.isEmpty) return;
    final targets = (targetLanguageCodes ?? [_currentLanguage.code])
        .where(isConversionEnabledFor)
        .toList(growable: false);
    for (final lang in targets) {
      if (isHtml) {
        for (final html in texts) {
          await engine.translateHtml(html, lang);
        }
      } else {
        await engine.translateBatch(texts, lang);
      }
    }
  }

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
      Provider.of<BhashaProvider>(
        this,
        listen: true,
      ).tr(keyOrText, params: params);

  /// Instant pluralized dictionary translation using the active language.
  String trPlural(String key, int count, {Map<String, String>? params}) =>
      Provider.of<BhashaProvider>(
        this,
        listen: true,
      ).trPlural(key, count, params: params);
}
