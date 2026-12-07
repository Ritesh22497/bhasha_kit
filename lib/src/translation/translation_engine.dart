import 'dart:async';

import '../config/bhasha_config.dart';
import 'google_translator_adapter.dart';
import 'text_sanitizer.dart';
import 'translation_cache.dart';
import 'translator_adapter.dart';

/// Orchestrates static dictionary lookup, pluralization, glossary & placeholder
/// protection, two-tier caching, in-flight request deduplication, bounded
/// concurrency, and whitespace-preserving HTML translation.
class BhashaTranslationEngine {
  BhashaConfig _config;
  TranslatorAdapter _adapter;
  TranslationCacheStore _cache;
  late MemoryTranslationCacheStore _hotCache;
  final Map<String, Future<String>> _inFlight = {};

  BhashaTranslationEngine(BhashaConfig config)
    : _config = config,
      _adapter = config.translator ?? const GoogleTranslatorAdapter(),
      _cache = config.cacheStore ?? MemoryTranslationCacheStore() {
    _hotCache = MemoryTranslationCacheStore(
      maxEntries: _config.maxHotCacheEntries,
    );
  }

  BhashaConfig get config => _config;

  /// Updates engine configuration at runtime (e.g. merged remote dictionary).
  void updateConfig(BhashaConfig nextConfig) {
    final adapterChanged = !identical(nextConfig.translator, _config.translator);
    final cacheChanged = !identical(nextConfig.cacheStore, _config.cacheStore);
    final hotSizeChanged =
        nextConfig.maxHotCacheEntries != _config.maxHotCacheEntries;
    _config = nextConfig;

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
  /// numeric/URL tokens, `{param}` placeholders, and `config.protectedTerms`.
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
      final sanitized = BhashaTextSanitizer.sanitizeForWordWrap(post);
      final withParams = applyParams(sanitized, params);
      return '$leadingWs$withParams$trailingWs';
    }

    // 1. Static dictionary override first
    final dictHit = lookupDictionary(trimmed, targetLang, params: params);
    if (dictHit != null) {
      return '$leadingWs$dictHit$trailingWs';
    }

    // 2. Skip rules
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

    // 3. Hot memory + persistent cache check
    final cacheKey = _buildKey(trimmed, targetLang);
    final hot = _hotCache.readSync(cacheKey);
    if (hot != null) return finalize(hot);

    final cached = await _cache.read(cacheKey);
    if (cached != null && cached.isNotEmpty) {
      _hotCache.writeSync(cacheKey, cached);
      return finalize(cached);
    }

    // 4. Deduplicate concurrent requests for identical source text & language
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
      final sortedTerms =
          _config.protectedTerms
              .where((t) => t.isNotEmpty)
              .toSet()
              .toList(growable: false)
            ..sort((a, b) => b.length.compareTo(a.length));
      for (final term in sortedTerms) {
        if (prepared.contains(term)) {
          final token = '__BKTERM${tokenIndex}__';
          protectedEntries.add(_ProtectedToken(tokenIndex, token, term));
          prepared = prepared.replaceAll(term, token);
          tokenIndex++;
        }
      }
    }

    // Also protect `{placeholder}` tokens so translators don't translate `{name}` -> `{नाम}`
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
          // Fallback if translator altered casing or inserted whitespace around underscores
          final tolerant = RegExp(
            '__\\s*BKTERM${entry.index}\\s*__',
            caseSensitive: false,
          );
          restored = restored.replaceAll(tolerant, entry.original);
        }
        final cleaned = BhashaTextSanitizer.sanitizeForWordWrap(restored);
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

  /// Translates HTML markup by translating text chunks while keeping HTML tags,
  /// comments, `<script>`/`<style>`/`<code>`/`<pre>` blocks, and surrounding
  /// whitespace intact so inline words never glue together.
  Future<String> translateHtml(String htmlContent, String targetLang) async {
    final cleanInput = BhashaTextSanitizer.sanitizeForWordWrap(htmlContent);
    if (cleanInput.trim().isEmpty) return cleanInput;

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
    // Match non-translatable blocks (comments, script, style, code, pre) or any HTML tag
    final tokenRegex = RegExp(
      r'<!--[\s\S]*?-->|<script\b[^>]*>[\s\S]*?<\/script>|<style\b[^>]*>[\s\S]*?<\/style>|<code\b[^>]*>[\s\S]*?<\/code>|<pre\b[^>]*>[\s\S]*?<\/pre>|<[^>]+>',
      caseSensitive: false,
    );
    final matches = tokenRegex.allMatches(cleanInput).toList(growable: false);
    if (matches.isEmpty) {
      final result = await translateText(cleanInput, targetLang);
      _hotCache.writeSync(cacheKey, result);
      await _cache.write(cacheKey, result);
      return result;
    }

    final segments = <_HtmlSegment>[];
    int lastEnd = 0;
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
        _HtmlSegment(
          cleanInput.substring(lastEnd),
          isTagOrVerbatim: false,
        ),
      );
    }

    final translatedChunks = await _mapWithConcurrency(
      segments,
      _config.maxConcurrentTranslations,
      (segment) async {
        if (segment.isTagOrVerbatim || segment.value.trim().isEmpty) {
          return segment.value;
        }
        return translateText(segment.value, targetLang);
      },
    );

    final translatedHtml = BhashaTextSanitizer.sanitizeForWordWrap(
      translatedChunks.join(),
    );
    _hotCache.writeSync(cacheKey, translatedHtml);
    await _cache.write(cacheKey, translatedHtml);
    return translatedHtml;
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

  /// Deterministic 64-bit FNV-1a hash encoded in base-36 for compact cache keys.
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
