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

/// Side-effect callback invoked whenever the active language changes.
typedef OnLanguageChangedCallback =
    void Function(BhashaLanguage previous, BhashaLanguage current);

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

  /// Optional SharedPreferences key used when custom load/save hooks aren't supplied.
  final String storageKey;

  /// Whether `BhashaProvider` automatically loads/saves selected language via SharedPreferences.
  final bool persistSelection;

  /// Optional predicate to skip translation for matching inputs.
  final ShouldTranslatePredicate? shouldTranslate;

  /// Optional hook to normalize text before sending it to the translator.
  final TextTransformCallback? preProcessText;

  /// Optional hook to transform translated text before displaying or caching it.
  final TextTransformCallback? postProcessText;

  /// Optional listener invoked after language changes successfully.
  final OnLanguageChangedCallback? onLanguageChanged;

  /// Optional error observer invoked when an adapter throws during translation.
  final TranslationErrorCallback? onTranslationError;

  /// Enables automatic script-aware font fallback, wordSpacing, and letterSpacing tuning.
  final bool enableSmartTypography;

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
    this.storageKey = 'bhasha_kit_selected_language',
    this.persistSelection = true,
    this.shouldTranslate,
    this.preProcessText,
    this.postProcessText,
    this.onLanguageChanged,
    this.onTranslationError,
    this.enableSmartTypography = true,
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
    String? storageKey,
    bool? persistSelection,
    ShouldTranslatePredicate? shouldTranslate,
    TextTransformCallback? preProcessText,
    TextTransformCallback? postProcessText,
    OnLanguageChangedCallback? onLanguageChanged,
    TranslationErrorCallback? onTranslationError,
    bool? enableSmartTypography,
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
      storageKey: storageKey ?? this.storageKey,
      persistSelection: persistSelection ?? this.persistSelection,
      shouldTranslate: shouldTranslate ?? this.shouldTranslate,
      preProcessText: preProcessText ?? this.preProcessText,
      postProcessText: postProcessText ?? this.postProcessText,
      onLanguageChanged: onLanguageChanged ?? this.onLanguageChanged,
      onTranslationError: onTranslationError ?? this.onTranslationError,
      enableSmartTypography:
          enableSmartTypography ?? this.enableSmartTypography,
      maxHotCacheEntries: maxHotCacheEntries ?? this.maxHotCacheEntries,
      maxConcurrentTranslations:
          maxConcurrentTranslations ?? this.maxConcurrentTranslations,
      skipUrlsAndEmails: skipUrlsAndEmails ?? this.skipUrlsAndEmails,
    );
  }
}
