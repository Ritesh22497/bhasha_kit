import 'dart:async';

import '../config/bhasha_config.dart';
import 'google_translator_adapter.dart';
import 'text_sanitizer.dart';
import 'translation_cache.dart';
import 'translator_adapter.dart';

/// Orchestrates static dictionary lookup, pluralization, glossary & placeholder
/// protection, two-tier caching, in-flight request deduplication, bounded
/// concurrency, TEN-style inline-token HTML translation, multi-language &
/// structured API/JSON conversion, and per-language conversion ON/OFF gates.
class BhashaTranslationEngine {
  /// Default API field names automatically skipped during auto-field
  /// `translateMap` conversion unless explicitly included in `fields`.
  static const Set<String> defaultExcludedApiFields = {
    'id',
    '_id',
    'uuid',
    'uid',
    'slug',
    'url',
    'uri',
    'link',
    'href',
    'src',
    'image',
    'image_url',
    'imageurl',
    'avatar',
    'thumbnail',
    'icon',
    'email',
    'phone',
    'mobile',
    'token',
    'code',
    'lang',
    'language',
    'locale',
    'created_at',
    'createdat',
    'updated_at',
    'updatedat',
    'deleted_at',
    'deletedat',
    'published_at',
    'publishedat',
    'timestamp',
    'date',
    'time',
  };

  BhashaConfig _config;
  TranslatorAdapter _adapter;
  TranslationCacheStore _cache;
  late MemoryTranslationCacheStore _hotCache;
  final Map<String, Future<String>> _inFlight = {};

  bool _dynamicTranslationEnabled;
  final Map<String, bool> _languageConversionStates = {};

  BhashaTranslationEngine(BhashaConfig config)
    : _config = config,
      _adapter = config.translator ?? const GoogleTranslatorAdapter(),
      _cache = config.cacheStore ?? MemoryTranslationCacheStore(),
      _dynamicTranslationEnabled = config.enableDynamicTranslation {
    _hotCache = MemoryTranslationCacheStore(
      maxEntries: _config.maxHotCacheEntries,
    );
    _seedConversionStates(config);
  }

  void _seedConversionStates(BhashaConfig cfg) {
    _languageConversionStates.clear();
    for (final lang in cfg.languages) {
      _languageConversionStates[lang.code.toLowerCase()] =
          lang.defaultConversionEnabled;
    }
    cfg.defaultLanguageConversion.forEach((code, enabled) {
      _languageConversionStates[code.toLowerCase()] = enabled;
    });
  }

  BhashaConfig get config => _config;

  /// Whether global dynamic translation is currently ON.
  bool get isDynamicTranslationEnabled => _dynamicTranslationEnabled;

  /// Unmodifiable snapshot of per-language conversion ON/OFF flags.
  Map<String, bool> get languageConversionStates =>
      Map.unmodifiable(_languageConversionStates);

  /// Updates the global dynamic translation ON/OFF switch.
  void setDynamicTranslationEnabled(bool enabled) {
    _dynamicTranslationEnabled = enabled;
  }

  /// Sets the dynamic conversion ON/OFF flag for [languageCode].
  void setLanguageConversionEnabled(String languageCode, bool enabled) {
    _languageConversionStates[languageCode.toLowerCase()] = enabled;
  }

  /// Bulk-updates per-language conversion ON/OFF flags.
  void setConversionStates(Map<String, bool> states) {
    states.forEach((code, enabled) {
      _languageConversionStates[code.toLowerCase()] = enabled;
    });
  }

  /// Returns `true` when dynamic conversion is enabled both globally and for [languageCode].
  bool isConversionEnabledFor(String languageCode) {
    if (!_dynamicTranslationEnabled) return false;
    return _languageConversionStates[languageCode.toLowerCase()] ?? true;
  }

  /// Updates engine configuration at runtime (e.g. merged remote dictionary).
  void updateConfig(
    BhashaConfig nextConfig, {
    bool preserveConversionStates = true,
  }) {
    final adapterChanged =
        !identical(nextConfig.translator, _config.translator);
    final cacheChanged = !identical(nextConfig.cacheStore, _config.cacheStore);
    final hotSizeChanged =
        nextConfig.maxHotCacheEntries != _config.maxHotCacheEntries;
    _config = nextConfig;

    if (!preserveConversionStates) {
      _dynamicTranslationEnabled = nextConfig.enableDynamicTranslation;
      _seedConversionStates(nextConfig);
    }

    if (adapterChanged) {
      _adapter = nextConfig.translator ?? const GoogleTranslatorAdapter();
    }
    if (cacheChanged) {
      _cache = nextConfig.cacheStore ?? MemoryTranslationCacheStore();
    }
    if (hotSizeChanged) {
      _hotCache = MemoryTranslationCacheStore(
        maxEntries: nextConfig.maxHotCacheEntries,
      );
    }
  }

  String _sanitize(String text, {String? languageCode}) {
    if (_config.enableLanguageSyntaxRules && languageCode != null) {
      return BhashaTextSanitizer.sanitizeForLanguage(text, languageCode);
    }
    return BhashaTextSanitizer.sanitizeForWordWrap(text);
  }

  /// Synchronous lookup in static dictionary with optional `{key}` placeholder substitution.
  String? lookupDictionary(
    String keyOrText,
    String targetLang, {
    Map<String, String>? params,
  }) {
    final langMap = _config.dictionary[targetLang.toLowerCase()];
    String? hit = langMap?[keyOrText] ?? langMap?[keyOrText.toLowerCase()];
    if (hit == null) {
      final defaultMap =
          _config.dictionary[_config.defaultLanguageCode.toLowerCase()];
      hit = defaultMap?[keyOrText] ?? defaultMap?[keyOrText.toLowerCase()];
    }
    if (hit == null) return null;
    return applyParams(hit, params);
  }

  /// Plural-aware dictionary lookup checking `${key}_zero`, `${key}_one`,
  /// `${key}_other`, and falling back to [key]. Injects `{count}` automatically.
  String? lookupPlural(
    String key,
    int count,
    String targetLang, {
    Map<String, String>? params,
  }) {
    final effectiveParams = <String, String>{
      'count': count.toString(),
      if (params != null) ...params,
    };

    final candidates = <String>[
      if (count == 0) '${key}_zero',
      if (count == 1) '${key}_one',
      if (count != 0 && count != 1) '${key}_other',
      if (count == 0) '${key}_other',
      key,
    ];

    for (final candidate in candidates) {
      final hit = lookupDictionary(
        candidate,
        targetLang,
        params: effectiveParams,
      );
      if (hit != null) return hit;
    }
    return null;
  }

  /// Synchronous read from hot memory cache (prevents frame flicker during rebuilds).
  String? getCachedSync(String text, String targetLang, {bool isHtml = false}) {
    if (!isConversionEnabledFor(targetLang)) return null;
    final trimmed = BhashaTextSanitizer.sanitizeForWordWrap(text).trim();
    if (trimmed.isEmpty) return text;
    final cacheKey = _buildKey(trimmed, targetLang, isHtml: isHtml);
    final mem = _hotCache.readSync(cacheKey);
    if (mem == null) return null;
    if (isHtml) return mem;
    final leading = RegExp(r'^\s+').stringMatch(text) ?? '';
    final trailing = RegExp(r'\s+$').stringMatch(text) ?? '';
    return '$leading$mem$trailing';
  }

  /// Translates plain text while preserving leading/trailing whitespace,
  /// numeric/URL tokens, `{param}` placeholders, `config.protectedTerms`,
  /// and language-specific punctuation/syntax rules.
  Future<String> translateText(
    String text,
    String targetLang, {
    Map<String, String>? params,
  }) async {
    final normalized = BhashaTextSanitizer.sanitizeForWordWrap(text);
    final leadingWs = RegExp(r'^\s+').stringMatch(normalized) ?? '';
    final trailingWs = RegExp(r'\s+$').stringMatch(normalized) ?? '';
    final trimmed = normalized.trim();
    if (trimmed.isEmpty) return normalized;

    String finalize(String value) {
      final post =
          _config.postProcessText != null
              ? _config.postProcessText!(value.trim(), targetLang)
              : value.trim();
      final sanitized = _sanitize(post, languageCode: targetLang);
      final withParams = applyParams(sanitized, params);
      return '$leadingWs$withParams$trailingWs';
    }

    // 1. Static dictionary override always runs (even when dynamic conversion is OFF)
    final dictHit = lookupDictionary(trimmed, targetLang, params: params);
    if (dictHit != null) {
      return '$leadingWs$dictHit$trailingWs';
    }

    // 2. Conversion ON/OFF gate
    if (!isConversionEnabledFor(targetLang)) {
      return applyParams(normalized, params);
    }

    // 3. Skip rules
    if (_shouldSkipSameLanguage(trimmed, targetLang)) {
      return applyParams(normalized, params);
    }
    if (BhashaTextSanitizer.isNonTranslatableToken(
      trimmed,
      skipUrlsAndEmails: _config.skipUrlsAndEmails,
    )) {
      return applyParams(normalized, params);
    }
    if (_config.shouldTranslate != null &&
        !_config.shouldTranslate!(trimmed, targetLang)) {
      return applyParams(normalized, params);
    }

    // 4. Hot memory + persistent cache check
    final cacheKey = _buildKey(trimmed, targetLang);
    final hot = _hotCache.readSync(cacheKey);
    if (hot != null) return finalize(hot);

    final cached = await _cache.read(cacheKey);
    if (cached != null && cached.isNotEmpty) {
      _hotCache.writeSync(cacheKey, cached);
      return finalize(cached);
    }

    // 5. Deduplicate concurrent requests for identical source text & language
    final existingFuture = _inFlight[cacheKey];
    if (existingFuture != null) {
      final sharedResult = await existingFuture;
      return finalize(sharedResult);
    }

    final future = _executeTextTranslation(trimmed, targetLang, cacheKey);
    _inFlight[cacheKey] = future;
    try {
      final translated = await future;
      if (translated.isEmpty) {
        return applyParams(normalized, params);
      }
      return finalize(translated);
    } finally {
      _inFlight.remove(cacheKey);
    }
  }

  Future<String> _executeTextTranslation(
    String trimmed,
    String targetLang,
    String cacheKey,
  ) async {
    var prepared =
        _config.preProcessText != null
            ? _config.preProcessText!(trimmed, targetLang)
            : trimmed;

    // Protect longest glossary terms first to avoid partial substring collisions
    final protectedEntries = <_ProtectedToken>[];
    var tokenIndex = 0;

    if (_config.protectedTerms.isNotEmpty) {
      final sortedTerms = _config.protectedTerms
        .where((t) => t.isNotEmpty)
        .toSet()
        .toList(growable: false)..sort((a, b) => b.length.compareTo(a.length));
      for (final term in sortedTerms) {
        if (prepared.contains(term)) {
          final token = '__BKTERM${tokenIndex}__';
          protectedEntries.add(_ProtectedToken(tokenIndex, token, term));
          prepared = prepared.replaceAll(term, token);
          tokenIndex++;
        }
      }
    }

    // Protect `{placeholder}` tokens so translators don't translate `{name}`
    final placeholderRegex = RegExp(r'\{[A-Za-z0-9_]+\}');
    final seenPlaceholders = <String>{};
    for (final match in placeholderRegex.allMatches(prepared)) {
      final placeholder = match.group(0)!;
      if (seenPlaceholders.add(placeholder)) {
        final token = '__BKTERM${tokenIndex}__';
        protectedEntries.add(_ProtectedToken(tokenIndex, token, placeholder));
        prepared = prepared.replaceAll(placeholder, token);
        tokenIndex++;
      }
    }

    final sourceLang =
        BhashaTextSanitizer.hasNonLatinScript(trimmed)
            ? 'auto'
            : _config.sourceLanguageCode;

    try {
      final rawTranslated = await _adapter.translate(
        prepared,
        sourceLang: sourceLang,
        targetLang: targetLang,
      );

      if (rawTranslated != null && rawTranslated.trim().isNotEmpty) {
        var restored = rawTranslated.trim();
        for (final entry in protectedEntries) {
          restored = restored.replaceAll(entry.token, entry.original);
          final tolerant = RegExp(
            '__\\s*BKTERM${entry.index}\\s*__',
            caseSensitive: false,
          );
          restored = restored.replaceAll(tolerant, entry.original);
        }
        final cleaned = _sanitize(restored, languageCode: targetLang);
        _hotCache.writeSync(cacheKey, cleaned);
        await _cache.write(cacheKey, cleaned);
        return cleaned;
      }
    } catch (error, stackTrace) {
      _config.onTranslationError?.call(error, stackTrace, trimmed, targetLang);
    }

    return '';
  }

  /// Translates a batch of strings with bounded concurrency.
  Future<List<String>> translateBatch(
    List<String> texts,
    String targetLang,
  ) async {
    if (texts.isEmpty) return const [];
    return _mapWithConcurrency(
      texts,
      _config.maxConcurrentTranslations,
      (item) => translateText(item, targetLang),
    );
  }

  /// Translates [text] into multiple target languages concurrently, returning
  /// a `{languageCode: translatedText}` map.
  ///
  /// When [onlyEnabled] is `true`, languages whose conversion switch is OFF are
  /// omitted (or still checked against static dictionary if present).
  Future<Map<String, String>> translateToMultiple(
    String text,
    List<String> targetLangs, {
    Map<String, String>? params,
    bool onlyEnabled = true,
  }) async {
    final codes = targetLangs
        .map((c) => c.toLowerCase())
        .where((c) => !onlyEnabled || isConversionEnabledFor(c))
        .toSet()
        .toList(growable: false);

    if (codes.isEmpty) return const {};

    final entries = await _mapWithConcurrency(
      codes,
      _config.maxConcurrentTranslations,
      (code) async =>
          MapEntry(code, await translateText(text, code, params: params)),
    );
    return Map<String, String>.fromEntries(entries);
  }

  /// Translates [html] into multiple target languages concurrently, returning
  /// a `{languageCode: translatedHtml}` map.
  Future<Map<String, String>> translateHtmlToMultiple(
    String html,
    List<String> targetLangs, {
    bool onlyEnabled = true,
  }) async {
    final codes = targetLangs
        .map((c) => c.toLowerCase())
        .where((c) => !onlyEnabled || isConversionEnabledFor(c))
        .toSet()
        .toList(growable: false);

    if (codes.isEmpty) return const {};

    final entries = await _mapWithConcurrency(
      codes,
      _config.maxConcurrentTranslations,
      (code) async => MapEntry(code, await translateHtml(html, code)),
    );
    return Map<String, String>.fromEntries(entries);
  }

  /// Translates structured API JSON maps into [targetLang], preserving IDs,
  /// URLs, dates, numbers, and non-string fields automatically.
  ///
  /// - [fields]: Optional whitelist of field names to translate (when omitted,
  ///   all string fields except [excludeFields] and [defaultExcludedApiFields]
  ///   are eligible).
  /// - [htmlFields]: Field names whose string values should be translated via
  ///   [translateHtml] instead of [translateText].
  /// - [excludeFields]: Field names to skip even when [fields] is null.
  /// - [deep]: Whether to recursively translate nested `Map` and `List` values.
  /// - [autoDetectHtml]: Automatically detect `<tag>` markup in fields not in [htmlFields].
  Future<Map<String, dynamic>> translateMap(
    Map<String, dynamic> data,
    String targetLang, {
    Set<String>? fields,
    Set<String>? htmlFields,
    Set<String>? excludeFields,
    bool deep = true,
    bool autoDetectHtml = false,
  }) async {
    if (data.isEmpty) return Map<String, dynamic>.from(data);

    final normalizedHtmlFields =
        htmlFields?.map((e) => e.toLowerCase()).toSet() ?? const <String>{};
    final normalizedFields = fields?.map((e) => e.toLowerCase()).toSet();
    final normalizedExcludes = <String>{
      ...defaultExcludedApiFields,
      if (excludeFields != null) ...excludeFields.map((e) => e.toLowerCase()),
    };

    final cloned = _deepCloneValue(data) as Map<String, dynamic>;
    if (!isConversionEnabledFor(targetLang) &&
        (_config.dictionary[targetLang.toLowerCase()] == null ||
            _config.dictionary[targetLang.toLowerCase()]!.isEmpty)) {
      return cloned;
    }

    final jobs = <_JsonTranslationJob>[];
    _collectMapJobs(
      cloned,
      jobs: jobs,
      fields: normalizedFields,
      htmlFields: normalizedHtmlFields,
      excludeFields: normalizedExcludes,
      deep: deep,
      autoDetectHtml: autoDetectHtml,
    );

    if (jobs.isEmpty) return cloned;

    await _mapWithConcurrency(jobs, _config.maxConcurrentTranslations, (
      job,
    ) async {
      final translated =
          job.isHtml
              ? await translateHtml(job.source, targetLang)
              : await translateText(job.source, targetLang);
      job.apply(translated);
    });

    return cloned;
  }

  /// Translates a list of API JSON items into [targetLang] using bounded concurrency
  /// and automatic in-flight deduplication across items.
  Future<List<Map<String, dynamic>>> translateList(
    List<Map<String, dynamic>> items,
    String targetLang, {
    Set<String>? fields,
    Set<String>? htmlFields,
    Set<String>? excludeFields,
    bool deep = true,
    bool autoDetectHtml = false,
  }) async {
    if (items.isEmpty) return const [];
    return _mapWithConcurrency(
      items,
      _config.maxConcurrentTranslations,
      (item) => translateMap(
        item,
        targetLang,
        fields: fields,
        htmlFields: htmlFields,
        excludeFields: excludeFields,
        deep: deep,
        autoDetectHtml: autoDetectHtml,
      ),
    );
  }

  /// Converts a single API JSON map into multiple target languages at once.
  Future<Map<String, Map<String, dynamic>>> translateMapToMultiple(
    Map<String, dynamic> data,
    List<String> targetLangs, {
    Set<String>? fields,
    Set<String>? htmlFields,
    Set<String>? excludeFields,
    bool deep = true,
    bool autoDetectHtml = false,
    bool onlyEnabled = true,
  }) async {
    final codes = targetLangs
        .map((c) => c.toLowerCase())
        .where((c) => !onlyEnabled || isConversionEnabledFor(c))
        .toSet()
        .toList(growable: false);

    if (codes.isEmpty) return const {};

    final entries = await _mapWithConcurrency(
      codes,
      _config.maxConcurrentTranslations,
      (code) async => MapEntry(
        code,
        await translateMap(
          data,
          code,
          fields: fields,
          htmlFields: htmlFields,
          excludeFields: excludeFields,
          deep: deep,
          autoDetectHtml: autoDetectHtml,
        ),
      ),
    );
    return Map<String, Map<String, dynamic>>.fromEntries(entries);
  }

  /// Type-safe wrapper around [translateMap] for any serializable Dart model.
  Future<T> translateModel<T>(
    T model,
    String targetLang, {
    required Map<String, dynamic> Function(T) toJson,
    required T Function(Map<String, dynamic>) fromJson,
    Set<String>? fields,
    Set<String>? htmlFields,
    Set<String>? excludeFields,
    bool deep = true,
    bool autoDetectHtml = false,
  }) async {
    final translated = await translateMap(
      toJson(model),
      targetLang,
      fields: fields,
      htmlFields: htmlFields,
      excludeFields: excludeFields,
      deep: deep,
      autoDetectHtml: autoDetectHtml,
    );
    return fromJson(translated);
  }

  void _collectMapJobs(
    Map<String, dynamic> map, {
    required List<_JsonTranslationJob> jobs,
    required Set<String>? fields,
    required Set<String> htmlFields,
    required Set<String> excludeFields,
    required bool deep,
    required bool autoDetectHtml,
  }) {
    for (final key in map.keys.toList(growable: false)) {
      final value = map[key];
      final lowerKey = key.toLowerCase();
      final isHtmlField = htmlFields.contains(lowerKey);
      final explicitlyIncluded =
          fields == null || fields.contains(lowerKey) || isHtmlField;

      if (value is String) {
        final shouldInclude =
            fields != null
                ? (fields.contains(lowerKey) || isHtmlField)
                : !excludeFields.contains(lowerKey);
        if (shouldInclude &&
            value.trim().isNotEmpty &&
            !BhashaTextSanitizer.isNonTranslatableToken(
              value,
              skipUrlsAndEmails: _config.skipUrlsAndEmails,
            )) {
          final isHtml =
              isHtmlField || (autoDetectHtml && _looksLikeHtml(value));
          jobs.add(
            _JsonTranslationJob(
              source: value,
              isHtml: isHtml,
              apply: (translated) => map[key] = translated,
            ),
          );
        }
      } else if (deep && value is Map) {
        final nested = value.cast<String, dynamic>();
        _collectMapJobs(
          nested,
          jobs: jobs,
          fields: fields,
          htmlFields: htmlFields,
          excludeFields: excludeFields,
          deep: deep,
          autoDetectHtml: autoDetectHtml,
        );
      } else if (deep && value is List) {
        _collectListJobs(
          value,
          parentEligible:
              explicitlyIncluded && !excludeFields.contains(lowerKey),
          parentIsHtml: isHtmlField,
          jobs: jobs,
          fields: fields,
          htmlFields: htmlFields,
          excludeFields: excludeFields,
          deep: deep,
          autoDetectHtml: autoDetectHtml,
        );
      }
    }
  }

  void _collectListJobs(
    List<dynamic> list, {
    required bool parentEligible,
    required bool parentIsHtml,
    required List<_JsonTranslationJob> jobs,
    required Set<String>? fields,
    required Set<String> htmlFields,
    required Set<String> excludeFields,
    required bool deep,
    required bool autoDetectHtml,
  }) {
    for (var i = 0; i < list.length; i++) {
      final item = list[i];
      if (item is String && parentEligible) {
        if (item.trim().isNotEmpty &&
            !BhashaTextSanitizer.isNonTranslatableToken(
              item,
              skipUrlsAndEmails: _config.skipUrlsAndEmails,
            )) {
          final isHtml =
              parentIsHtml || (autoDetectHtml && _looksLikeHtml(item));
          final index = i;
          jobs.add(
            _JsonTranslationJob(
              source: item,
              isHtml: isHtml,
              apply: (translated) => list[index] = translated,
            ),
          );
        }
      } else if (item is Map) {
        final nested = item.cast<String, dynamic>();
        _collectMapJobs(
          nested,
          jobs: jobs,
          fields: fields,
          htmlFields: htmlFields,
          excludeFields: excludeFields,
          deep: deep,
          autoDetectHtml: autoDetectHtml,
        );
      } else if (item is List) {
        _collectListJobs(
          item,
          parentEligible: parentEligible,
          parentIsHtml: parentIsHtml,
          jobs: jobs,
          fields: fields,
          htmlFields: htmlFields,
          excludeFields: excludeFields,
          deep: deep,
          autoDetectHtml: autoDetectHtml,
        );
      }
    }
  }

  static dynamic _deepCloneValue(dynamic value) {
    if (value is Map) {
      return value.map<String, dynamic>(
        (k, v) => MapEntry(k.toString(), _deepCloneValue(v)),
      );
    }
    if (value is List) {
      return value.map(_deepCloneValue).toList();
    }
    return value;
  }

  static bool _looksLikeHtml(String text) =>
      RegExp(r'<[a-zA-Z][^>]*>').hasMatch(text);

  /// Translates HTML markup using block-level segmentation + smart inline
  /// token masking (`[[_T0_]]`) so inline formatting (`<b>`, `<strong>`, `<a>`,
  /// `<span>`, `<i>`) stays grammatically coherent in SOV/RTL/Indic sentences,
  /// while comments, `<script>`, `<style>`, `<code>`, and `<pre>` remain verbatim.
  Future<String> translateHtml(String htmlContent, String targetLang) async {
    final cleanInput = BhashaTextSanitizer.sanitizeForWordWrap(htmlContent);
    if (cleanInput.trim().isEmpty) return cleanInput;

    if (!isConversionEnabledFor(targetLang)) {
      return cleanInput;
    }

    if (_shouldSkipSameLanguage(cleanInput, targetLang)) {
      return cleanInput;
    }

    final cacheKey = _buildKey(cleanInput.trim(), targetLang, isHtml: true);
    final hot = _hotCache.readSync(cacheKey);
    if (hot != null) return hot;

    final cached = await _cache.read(cacheKey);
    if (cached != null && cached.isNotEmpty) {
      _hotCache.writeSync(cacheKey, cached);
      return cached;
    }

    final existingFuture = _inFlight[cacheKey];
    if (existingFuture != null) {
      return existingFuture;
    }

    final future = _executeHtmlTranslation(cleanInput, targetLang, cacheKey);
    _inFlight[cacheKey] = future;
    try {
      return await future;
    } finally {
      _inFlight.remove(cacheKey);
    }
  }

  Future<String> _executeHtmlTranslation(
    String cleanInput,
    String targetLang,
    String cacheKey,
  ) async {
    // Match verbatim non-translatable blocks or block-level HTML tags
    final blockOrVerbatimRegex = RegExp(
      r'<!--[\s\S]*?-->|<script\b[^>]*>[\s\S]*?<\/script>|<style\b[^>]*>[\s\S]*?<\/style>|<code\b[^>]*>[\s\S]*?<\/code>|<pre\b[^>]*>[\s\S]*?<\/pre>|<(?:\/?(?:p|div|h[1-6]|li|ul|ol|blockquote|table|thead|tbody|tfoot|tr|th|td|br|hr|article|section|header|footer|figure|figcaption)|img|video|audio)(?:\s+[^>]*)?\/?>',
      caseSensitive: false,
    );
    final matches = blockOrVerbatimRegex
        .allMatches(cleanInput)
        .toList(growable: false);

    if (matches.isEmpty) {
      final result = await _translateInlineBlock(cleanInput, targetLang);
      final sanitized = _sanitize(result, languageCode: targetLang);
      _hotCache.writeSync(cacheKey, sanitized);
      await _cache.write(cacheKey, sanitized);
      return sanitized;
    }

    final segments = <_HtmlSegment>[];
    var lastEnd = 0;
    for (final match in matches) {
      if (match.start > lastEnd) {
        segments.add(
          _HtmlSegment(
            cleanInput.substring(lastEnd, match.start),
            isTagOrVerbatim: false,
          ),
        );
      }
      segments.add(
        _HtmlSegment(
          cleanInput.substring(match.start, match.end),
          isTagOrVerbatim: true,
        ),
      );
      lastEnd = match.end;
    }
    if (lastEnd < cleanInput.length) {
      segments.add(
        _HtmlSegment(cleanInput.substring(lastEnd), isTagOrVerbatim: false),
      );
    }

    final translatedChunks = await _mapWithConcurrency(
      segments,
      _config.maxConcurrentTranslations,
      (segment) async {
        if (segment.isTagOrVerbatim || segment.value.trim().isEmpty) {
          return segment.value;
        }
        return _translateInlineBlock(segment.value, targetLang);
      },
    );

    final translatedHtml = _sanitize(
      translatedChunks.join(),
      languageCode: targetLang,
    );
    _hotCache.writeSync(cacheKey, translatedHtml);
    await _cache.write(cacheKey, translatedHtml);
    return translatedHtml;
  }

  /// Masks inline formatting tags (`<b>`, `<strong>`, `<a>`, `<span>`, `<i>`,
  /// etc.) as `[[_T0_]]` so the translator translates the entire grammatical
  /// sentence as a single coherent unit, then restores the original tags.
  Future<String> _translateInlineBlock(String block, String targetLang) async {
    final trimmed = block.trim();
    if (trimmed.isEmpty) return block;

    final leadingWs = RegExp(r'^\s+').stringMatch(block) ?? '';
    final trailingWs = RegExp(r'\s+$').stringMatch(block) ?? '';

    final inlineRegex = RegExp(r'<[^>]+>');
    final matches = inlineRegex.allMatches(trimmed).toList(growable: false);

    if (matches.isEmpty) {
      final res = await translateText(trimmed, targetLang);
      return '$leadingWs$res$trailingWs';
    }

    final tokens = <String>[];
    var lastEnd = 0;
    final maskedBuffer = StringBuffer();
    for (var i = 0; i < matches.length; i++) {
      final match = matches[i];
      if (match.start > lastEnd) {
        maskedBuffer.write(trimmed.substring(lastEnd, match.start));
      }
      tokens.add(trimmed.substring(match.start, match.end));
      maskedBuffer.write('[[_T${i}_]]');
      lastEnd = match.end;
    }
    if (lastEnd < trimmed.length) {
      maskedBuffer.write(trimmed.substring(lastEnd));
    }

    var translated = await translateText(maskedBuffer.toString(), targetLang);

    // Tolerant unmasking if translator inserted whitespace or changed case
    translated = translated.replaceAllMapped(
      RegExp(r'\[\s*\[\s*_\s*[Tt](\d+)\s*_\s*\]\s*\]'),
      (m) {
        final idx = int.tryParse(m[1] ?? '');
        if (idx != null && idx >= 0 && idx < tokens.length) {
          return tokens[idx];
        }
        return m[0]!;
      },
    );

    for (var i = 0; i < tokens.length; i++) {
      translated = translated.replaceAll('[[_T${i}_]]', tokens[i]);
    }

    final sanitized = _sanitize(translated, languageCode: targetLang);
    return '$leadingWs$sanitized$trailingWs';
  }

  bool _shouldSkipSameLanguage(String text, String targetLang) {
    if (targetLang.toLowerCase() != _config.sourceLanguageCode.toLowerCase()) {
      return false;
    }
    return !BhashaTextSanitizer.needsTranslationForSameLanguage(
      text,
      sourceLanguageCode: _config.sourceLanguageCode,
    );
  }

  Future<void> clearCache({String? languageCode}) async {
    if (languageCode == null) {
      await _hotCache.clear();
      await _cache.clear();
      return;
    }
    final prefix = '${languageCode.toLowerCase()}_';
    await _hotCache.clear(keyPrefix: prefix);
    await _cache.clear(keyPrefix: prefix);
  }

  /// Replaces `{key}` placeholders in [template] with values from [params].
  static String applyParams(String template, Map<String, String>? params) {
    if (params == null || params.isEmpty) return template;
    var out = template;
    params.forEach((key, value) {
      out = out.replaceAll('{$key}', value);
    });
    return out;
  }

  String _buildKey(String text, String lang, {bool isHtml = false}) {
    final code = lang.toLowerCase();
    final src = _config.sourceLanguageCode.toLowerCase();
    final kind = isHtml ? 'h' : 't';
    if (text.length <= 64) {
      return '${code}_${src}_${kind}_$text';
    }
    return '${code}_${src}_${kind}_${_fnv1a64(text)}_${text.length}';
  }

  static String _fnv1a64(String input) {
    var hash = BigInt.parse('cbf29ce484222325', radix: 16);
    final prime = BigInt.parse('100000001b3', radix: 16);
    final mask = (BigInt.one << 64) - BigInt.one;
    for (final unit in input.codeUnits) {
      hash = ((hash ^ BigInt.from(unit)) * prime) & mask;
    }
    return hash.toRadixString(36);
  }

  static Future<List<R>> _mapWithConcurrency<T, R>(
    List<T> items,
    int maxConcurrent,
    Future<R> Function(T item) task,
  ) async {
    if (items.isEmpty) return const [];
    final limit = maxConcurrent < 1 ? 1 : maxConcurrent;
    final results = List<R?>.filled(items.length, null);
    var nextIndex = 0;

    Future<void> worker() async {
      while (true) {
        final index = nextIndex++;
        if (index >= items.length) break;
        results[index] = await task(items[index]);
      }
    }

    final workerCount = limit < items.length ? limit : items.length;
    await Future.wait(List.generate(workerCount, (_) => worker()));
    return results.cast<R>();
  }
}

class _ProtectedToken {
  final int index;
  final String token;
  final String original;
  const _ProtectedToken(this.index, this.token, this.original);
}

class _HtmlSegment {
  final String value;
  final bool isTagOrVerbatim;
  const _HtmlSegment(this.value, {required this.isTagOrVerbatim});
}

class _JsonTranslationJob {
  final String source;
  final bool isHtml;
  final void Function(String translated) apply;
  const _JsonTranslationJob({
    required this.source,
    required this.isHtml,
    required this.apply,
  });
}
