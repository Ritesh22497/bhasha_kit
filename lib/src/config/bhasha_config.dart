import '../translation/translation_cache.dart';
import '../translation/translator_adapter.dart';
import 'bhasha_language.dart';

/// Signature for filtering or bypassing dynamic translation on specific strings.
typedef ShouldTranslatePredicate =
    bool Function(String text, String targetLang);

/// Signature for transforming text before or after translation.
typedef TextTransformCallback = String Function(String text, String targetLang);

/// Persistence hooks allowing callers to plug any storage backend (SharedPreferences,
/// Hive, SecureStorage, remote user profile, etc.).
typedef LoadLanguageCallback = Future<String?> Function();
typedef SaveLanguageCallback = Future<void> Function(String languageCode);

/// Persistence hooks for storing dynamic conversion ON/OFF settings (master + per-language).
typedef LoadConversionSettingsCallback =
    Future<Map<String, dynamic>?> Function();
typedef SaveConversionSettingsCallback =
    Future<void> Function(Map<String, dynamic> settings);

/// Side-effect callback invoked whenever the active language changes.
typedef OnLanguageChangedCallback =
    void Function(BhashaLanguage previous, BhashaLanguage current);

/// Side-effect callback invoked whenever dynamic conversion ON/OFF settings change.
typedef OnConversionSettingsChangedCallback =
    void Function(bool globalEnabled, Map<String, bool> perLanguageEnabled);

/// Optional observer callback invoked when dynamic translation fails.
typedef TranslationErrorCallback =
    void Function(
      Object error,
      StackTrace stackTrace,
      String text,
      String targetLang,
    );

/// Central customization configuration for `BhashaProvider` and all `bhasha_kit` widgets.
class BhashaConfig {
  /// Full list of supported languages shown in pickers and used by `Locale`.
  final List<BhashaLanguage> languages;

  /// Initial / fallback language code when nothing is persisted yet.
  final String defaultLanguageCode;

  /// Base source language code for skip checks (e.g., `'en'`).
  final String sourceLanguageCode;

  /// Static dictionary: `{ 'hi': { 'home': 'होम' }, 'en': { 'home': 'Home' } }`.
  final Map<String, Map<String, String>> dictionary;

  /// Terms that should never be altered by dynamic translation (brand names, handles, etc.).
  final List<String> protectedTerms;

  /// Custom translation backend(s). Defaults to `GoogleTranslatorAdapter`.
  final TranslatorAdapter? translator;

  /// Cache backend for dynamic translations. Defaults to `MemoryTranslationCacheStore`.
  final TranslationCacheStore? cacheStore;

  /// Optional custom storage loader for active language persistence.
  final LoadLanguageCallback? onLoadLanguage;

  /// Optional custom storage saver for active language persistence.
  final SaveLanguageCallback? onSaveLanguage;

  /// Optional custom storage loader for conversion ON/OFF settings.
  final LoadConversionSettingsCallback? onLoadConversionSettings;

  /// Optional custom storage saver for conversion ON/OFF settings.
  final SaveConversionSettingsCallback? onSaveConversionSettings;

  /// Optional SharedPreferences key used when custom load/save hooks aren't supplied.
  final String storageKey;

  /// SharedPreferences key used to persist master & per-language conversion ON/OFF toggles.
  final String conversionSettingsStorageKey;

  /// Whether `BhashaProvider` automatically loads/saves selected language via SharedPreferences.
  final bool persistSelection;

  /// Whether `BhashaProvider` automatically loads/saves conversion ON/OFF toggles.
  final bool persistConversionSettings;

  /// Master ON/OFF default for dynamic translation (static dictionary lookups always stay active).
  final bool enableDynamicTranslation;

  /// Optional per-language conversion ON/OFF defaults (e.g., `{'hi': true, 'or': false}`).
  /// Overrides `BhashaLanguage.defaultConversionEnabled` when specified.
  final Map<String, bool> defaultLanguageConversion;

  /// Optional predicate to skip translation for matching inputs.
  final ShouldTranslatePredicate? shouldTranslate;

  /// Optional hook to normalize text before sending it to the translator.
  final TextTransformCallback? preProcessText;

  /// Optional hook to transform translated text before displaying or caching it.
  final TextTransformCallback? postProcessText;

  /// Optional listener invoked after language changes successfully.
  final OnLanguageChangedCallback? onLanguageChanged;

  /// Optional listener invoked whenever dynamic conversion toggles change.
  final OnConversionSettingsChangedCallback? onConversionSettingsChanged;

  /// Optional error observer invoked when an adapter throws during translation.
  final TranslationErrorCallback? onTranslationError;

  /// Enables automatic script-aware font fallback, wordSpacing, and letterSpacing tuning.
  final bool enableSmartTypography;

  /// Enables language-specific punctuation and syntax normalization (Indic danda,
  /// Urdu punctuation spacing, Odia BPE repair).
  final bool enableLanguageSyntaxRules;

  /// Maximum number of entries kept in the synchronous hot memory cache.
  final int maxHotCacheEntries;

  /// Maximum concurrent adapter requests allowed for HTML chunking and batch translation.
  final int maxConcurrentTranslations;

  /// Skips translating pure URLs, email addresses, and `@handle` tokens automatically.
  final bool skipUrlsAndEmails;

  const BhashaConfig({
    this.languages = BhashaLanguage.indianPresets,
    this.defaultLanguageCode = 'en',
    this.sourceLanguageCode = 'en',
    this.dictionary = const {},
    this.protectedTerms = const [],
    this.translator,
    this.cacheStore,
    this.onLoadLanguage,
    this.onSaveLanguage,
    this.onLoadConversionSettings,
    this.onSaveConversionSettings,
    this.storageKey = 'bhasha_kit_selected_language',
    this.conversionSettingsStorageKey = 'bhasha_kit_conversion_settings_v1',
    this.persistSelection = true,
    this.persistConversionSettings = true,
    this.enableDynamicTranslation = true,
    this.defaultLanguageConversion = const {},
    this.shouldTranslate,
    this.preProcessText,
    this.postProcessText,
    this.onLanguageChanged,
    this.onConversionSettingsChanged,
    this.onTranslationError,
    this.enableSmartTypography = true,
    this.enableLanguageSyntaxRules = true,
    this.maxHotCacheEntries = 1000,
    this.maxConcurrentTranslations = 4,
    this.skipUrlsAndEmails = true,
  }) : assert(
         languages != const <BhashaLanguage>[],
         'languages list cannot be empty',
       ),
       assert(maxHotCacheEntries > 0, 'maxHotCacheEntries must be > 0'),
       assert(
         maxConcurrentTranslations > 0,
         'maxConcurrentTranslations must be > 0',
       );

  /// Beginner-friendly preset constructor with persistent disk caching enabled
  /// out of the box and simple list-based language & ON/OFF configuration.
  ///
  /// Example:
  /// ```dart
  /// BhashaConfig.easy(
  ///   defaultLanguageCode: 'en',
  ///   enabledLanguageCodes: ['en', 'hi', 'mr', 'or'],
  ///   disabledConversionCodes: ['en'],
  ///   protectedTerms: ['MyBrand'],
  /// )
  /// ```
  factory BhashaConfig.easy({
    List<BhashaLanguage> languages = BhashaLanguage.indianPresets,
    List<String>? enabledLanguageCodes,
    String defaultLanguageCode = 'en',
    String sourceLanguageCode = 'en',
    Map<String, Map<String, String>> dictionary = const {},
    List<String> protectedTerms = const [],
    TranslatorAdapter? translator,
    bool enablePersistentCache = true,
    Duration cacheTtl = const Duration(days: 7),
    int maxCachedEntries = 500,
    bool enableDynamicTranslation = true,
    List<String> enabledConversionCodes = const [],
    List<String> disabledConversionCodes = const [],
    bool persistSelection = true,
    bool persistConversionSettings = true,
    bool enableSmartTypography = true,
    bool enableLanguageSyntaxRules = true,
    OnLanguageChangedCallback? onLanguageChanged,
    OnConversionSettingsChangedCallback? onConversionSettingsChanged,
    TranslationErrorCallback? onTranslationError,
  }) {
    var resolvedLanguages = languages;
    if (enabledLanguageCodes != null && enabledLanguageCodes.isNotEmpty) {
      final wanted =
          enabledLanguageCodes.map((e) => e.trim().toLowerCase()).toSet();
      final filtered = languages
          .where((l) => wanted.contains(l.code.toLowerCase()))
          .toList(growable: false);
      if (filtered.isNotEmpty) {
        resolvedLanguages = filtered;
      }
    }

    final conversionMap = <String, bool>{};
    if (enabledConversionCodes.isNotEmpty) {
      final enabledSet =
          enabledConversionCodes.map((e) => e.trim().toLowerCase()).toSet();
      for (final lang in resolvedLanguages) {
        conversionMap[lang.code.toLowerCase()] = enabledSet.contains(
          lang.code.toLowerCase(),
        );
      }
    }
    for (final code in disabledConversionCodes) {
      conversionMap[code.trim().toLowerCase()] = false;
    }

    return BhashaConfig(
      languages: resolvedLanguages,
      defaultLanguageCode: defaultLanguageCode,
      sourceLanguageCode: sourceLanguageCode,
      dictionary: dictionary,
      protectedTerms: protectedTerms,
      translator: translator,
      cacheStore:
          enablePersistentCache
              ? SharedPrefsTranslationCacheStore(
                ttl: cacheTtl,
                maxEntries: maxCachedEntries,
              )
              : null,
      persistSelection: persistSelection,
      persistConversionSettings: persistConversionSettings,
      enableDynamicTranslation: enableDynamicTranslation,
      defaultLanguageConversion: conversionMap,
      enableSmartTypography: enableSmartTypography,
      enableLanguageSyntaxRules: enableLanguageSyntaxRules,
      onLanguageChanged: onLanguageChanged,
      onConversionSettingsChanged: onConversionSettingsChanged,
      onTranslationError: onTranslationError,
    );
  }

  /// Creates a copy of this configuration with selected fields overridden.
  BhashaConfig copyWith({
    List<BhashaLanguage>? languages,
    String? defaultLanguageCode,
    String? sourceLanguageCode,
    Map<String, Map<String, String>>? dictionary,
    List<String>? protectedTerms,
    TranslatorAdapter? translator,
    TranslationCacheStore? cacheStore,
    LoadLanguageCallback? onLoadLanguage,
    SaveLanguageCallback? onSaveLanguage,
    LoadConversionSettingsCallback? onLoadConversionSettings,
    SaveConversionSettingsCallback? onSaveConversionSettings,
    String? storageKey,
    String? conversionSettingsStorageKey,
    bool? persistSelection,
    bool? persistConversionSettings,
    bool? enableDynamicTranslation,
    Map<String, bool>? defaultLanguageConversion,
    ShouldTranslatePredicate? shouldTranslate,
    TextTransformCallback? preProcessText,
    TextTransformCallback? postProcessText,
    OnLanguageChangedCallback? onLanguageChanged,
    OnConversionSettingsChangedCallback? onConversionSettingsChanged,
    TranslationErrorCallback? onTranslationError,
    bool? enableSmartTypography,
    bool? enableLanguageSyntaxRules,
    int? maxHotCacheEntries,
    int? maxConcurrentTranslations,
    bool? skipUrlsAndEmails,
  }) {
    return BhashaConfig(
      languages: languages ?? this.languages,
      defaultLanguageCode: defaultLanguageCode ?? this.defaultLanguageCode,
      sourceLanguageCode: sourceLanguageCode ?? this.sourceLanguageCode,
      dictionary: dictionary ?? this.dictionary,
      protectedTerms: protectedTerms ?? this.protectedTerms,
      translator: translator ?? this.translator,
      cacheStore: cacheStore ?? this.cacheStore,
      onLoadLanguage: onLoadLanguage ?? this.onLoadLanguage,
      onSaveLanguage: onSaveLanguage ?? this.onSaveLanguage,
      onLoadConversionSettings:
          onLoadConversionSettings ?? this.onLoadConversionSettings,
      onSaveConversionSettings:
          onSaveConversionSettings ?? this.onSaveConversionSettings,
      storageKey: storageKey ?? this.storageKey,
      conversionSettingsStorageKey:
          conversionSettingsStorageKey ?? this.conversionSettingsStorageKey,
      persistSelection: persistSelection ?? this.persistSelection,
      persistConversionSettings:
          persistConversionSettings ?? this.persistConversionSettings,
      enableDynamicTranslation:
          enableDynamicTranslation ?? this.enableDynamicTranslation,
      defaultLanguageConversion:
          defaultLanguageConversion ?? this.defaultLanguageConversion,
      shouldTranslate: shouldTranslate ?? this.shouldTranslate,
      preProcessText: preProcessText ?? this.preProcessText,
      postProcessText: postProcessText ?? this.postProcessText,
      onLanguageChanged: onLanguageChanged ?? this.onLanguageChanged,
      onConversionSettingsChanged:
          onConversionSettingsChanged ?? this.onConversionSettingsChanged,
      onTranslationError: onTranslationError ?? this.onTranslationError,
      enableSmartTypography:
          enableSmartTypography ?? this.enableSmartTypography,
      enableLanguageSyntaxRules:
          enableLanguageSyntaxRules ?? this.enableLanguageSyntaxRules,
      maxHotCacheEntries: maxHotCacheEntries ?? this.maxHotCacheEntries,
      maxConcurrentTranslations:
          maxConcurrentTranslations ?? this.maxConcurrentTranslations,
      skipUrlsAndEmails: skipUrlsAndEmails ?? this.skipUrlsAndEmails,
    );
  }
}
