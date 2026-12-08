import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'text_sanitizer.dart';
import 'translator_adapter.dart';

/// Built-in multi-endpoint translator (`dict-chrome-ex` -> `gtx` -> `MyMemory`).
///
/// Features:
/// - Automatically uses `POST` on GTX for payloads > 500 characters and chunks
///   extra-long texts (> [maxChunkLength]) at sentence/word boundaries.
/// - Reconstructs multi-sentence responses across all endpoints.
/// - Applies language-aware syntax sanitization (Indic danda, Urdu punctuation,
///   Odia NMT/BPE repair).
/// - Rejects MyMemory quota-warning strings so errors are never cached as text.
class GoogleTranslatorAdapter extends TranslatorAdapter {
  final Duration timeout;
  final Map<String, String> headers;
  final bool enableMyMemoryFallback;
  final int maxChunkLength;
  final http.Client? client;

  static const Map<String, String> defaultHeaders = {
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
    'Accept': '*/*',
  };

  const GoogleTranslatorAdapter({
    this.timeout = const Duration(seconds: 6),
    this.headers = defaultHeaders,
    this.enableMyMemoryFallback = true,
    this.maxChunkLength = 1800,
    this.client,
  });

  Future<http.Response> _get(Uri url, {Map<String, String>? requestHeaders}) {
    final future =
        client != null
            ? client!.get(url, headers: requestHeaders)
            : http.get(url, headers: requestHeaders);
    return future.timeout(timeout);
  }

  Future<http.Response> _post(
    Uri url,
    Map<String, String> body, {
    Map<String, String>? requestHeaders,
  }) {
    final mergedHeaders = <String, String>{
      ...headers,
      'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
      if (requestHeaders != null) ...requestHeaders,
    };
    final future =
        client != null
            ? client!.post(url, headers: mergedHeaders, body: body)
            : http.post(url, headers: mergedHeaders, body: body);
    return future.timeout(timeout);
  }

  @override
  Future<String?> translate(
    String text, {
    required String sourceLang,
    required String targetLang,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return text;
    final sl = sourceLang.isEmpty ? 'auto' : sourceLang;

    if (trimmed.length <= maxChunkLength || maxChunkLength <= 0) {
      return _translateSingleChunk(trimmed, sl: sl, tl: targetLang);
    }

    final chunks = _splitIntoChunks(trimmed, maxChunkLength);
    final results = <String>[];
    for (final chunk in chunks) {
      final translated = await _translateSingleChunk(
        chunk,
        sl: sl,
        tl: targetLang,
      );
      if (translated == null || translated.trim().isEmpty) {
        return null;
      }
      results.add(translated.trim());
    }
    return BhashaTextSanitizer.sanitizeForLanguage(
      results.join(' '),
      targetLang,
    );
  }

  Future<String?> _translateSingleChunk(
    String trimmed, {
    required String sl,
    required String tl,
  }) async {
    // 1. Primary Endpoint: dict-chrome-ex (for <= 500 chars)
    if (trimmed.length <= 500) {
      try {
        final url = Uri.https(
          'clients5.google.com',
          '/translate_a/t',
          <String, String>{
            'client': 'dict-chrome-ex',
            'sl': sl,
            'tl': tl,
            'q': trimmed,
          },
        );
        final response = await _get(url, requestHeaders: headers);
        if (response.statusCode == 200) {
          final decoded = jsonDecode(response.body);
          final parsed = _parseDictChromeExResponse(decoded);
          if (parsed != null && parsed.isNotEmpty) {
            return BhashaTextSanitizer.sanitizeForLanguage(parsed, tl);
          }
        }
      } catch (e) {
        debugPrint('BhashaKit Google primary endpoint error: $e');
      }
    }

    // 2. GTX Endpoint: translate.googleapis.com (uses POST for > 500 chars)
    try {
      final response =
          trimmed.length > 500
              ? await _post(
                Uri.https('translate.googleapis.com', '/translate_a/single'),
                <String, String>{
                  'client': 'gtx',
                  'sl': sl,
                  'tl': tl,
                  'dt': 't',
                  'q': trimmed,
                },
              )
              : await _get(
                Uri.https(
                  'translate.googleapis.com',
                  '/translate_a/single',
                  <String, String>{
                    'client': 'gtx',
                    'sl': sl,
                    'tl': tl,
                    'dt': 't',
                    'q': trimmed,
                  },
                ),
                requestHeaders: headers,
              );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is List && decoded.isNotEmpty && decoded[0] is List) {
          final sb = StringBuffer();
          for (final part in decoded[0] as List<dynamic>) {
            if (part is List && part.isNotEmpty && part[0] != null) {
              _appendSegment(sb, part[0].toString());
            }
          }
          final res = BhashaTextSanitizer.sanitizeForLanguage(
            sb.toString().trim(),
            tl,
          );
          if (res.isNotEmpty) return res;
        }
      }
    } catch (e) {
      debugPrint('BhashaKit Google GTX endpoint error: $e');
    }

    // Fallback to dict-chrome-ex for > 500 chars if GTX failed and payload fits URL
    if (trimmed.length > 500 && trimmed.length <= 1200) {
      try {
        final url = Uri.https(
          'clients5.google.com',
          '/translate_a/t',
          <String, String>{
            'client': 'dict-chrome-ex',
            'sl': sl,
            'tl': tl,
            'q': trimmed,
          },
        );
        final response = await _get(url, requestHeaders: headers);
        if (response.statusCode == 200) {
          final decoded = jsonDecode(response.body);
          final parsed = _parseDictChromeExResponse(decoded);
          if (parsed != null && parsed.isNotEmpty) {
            return BhashaTextSanitizer.sanitizeForLanguage(parsed, tl);
          }
        }
      } catch (e) {
        debugPrint('BhashaKit Google dict-chrome-ex fallback error: $e');
      }
    }

    // 3. Tertiary Endpoint: MyMemory fallback
    if (enableMyMemoryFallback) {
      try {
        final effectiveSource = sl == 'auto' ? 'en' : sl;
        final url = Uri.https(
          'api.mymemory.translated.net',
          '/get',
          <String, String>{'q': trimmed, 'langpair': '$effectiveSource|$tl'},
        );
        final response = await _get(url);
        if (response.statusCode == 200) {
          final decoded = jsonDecode(response.body);
          if (decoded is Map) {
            final status = decoded['responseStatus'];
            final isOk = status == null || status == 200 || status == '200';
            final responseData = decoded['responseData'];
            if (isOk && responseData is Map) {
              final translatedText = responseData['translatedText'];
              if (translatedText is String) {
                final clean = translatedText.trim();
                if (clean.isNotEmpty &&
                    !clean.toUpperCase().startsWith('MYMEMORY WARNING')) {
                  return BhashaTextSanitizer.sanitizeForLanguage(clean, tl);
                }
              }
            }
          }
        }
      } catch (e) {
        debugPrint('BhashaKit MyMemory fallback error: $e');
      }
    }

    return null;
  }

  String? _parseDictChromeExResponse(dynamic decoded) {
    if (decoded is! List || decoded.isEmpty) return null;

    if (decoded[0] is String) {
      final first = (decoded[0] as String).trim();
      return first.isEmpty ? null : first;
    }

    final sb = StringBuffer();
    void collect(dynamic node) {
      if (node is List && node.isNotEmpty) {
        if (node[0] is String) {
          _appendSegment(sb, node[0] as String);
        } else {
          for (final item in node) {
            collect(item);
          }
        }
      }
    }

    collect(decoded);
    final result = sb.toString().trim();
    return result.isEmpty ? null : result;
  }

  static void _appendSegment(StringBuffer sb, String segment) {
    if (segment.isEmpty) return;
    if (sb.isNotEmpty) {
      final current = sb.toString();
      final endsWithSpace = RegExp(r'\s$').hasMatch(current);
      final startsWithSpaceOrPunct = RegExp(
        r'^[\s.,!?;:।॥\u06D4\u060C\u061F)\]\-–—]',
      ).hasMatch(segment);
      if (!endsWithSpace && !startsWithSpaceOrPunct) {
        sb.write(' ');
      }
    }
    sb.write(segment);
  }

  static List<String> _splitIntoChunks(String text, int maxLen) {
    final chunks = <String>[];
    var remaining = text;
    while (remaining.length > maxLen) {
      var splitAt = -1;
      final window = remaining.substring(0, maxLen);
      for (final sep in [
        '\n',
        '. ',
        '। ',
        '॥ ',
        '۔ ',
        '! ',
        '? ',
        '; ',
        ', ',
        ' ',
      ]) {
        final idx = window.lastIndexOf(sep);
        if (idx > maxLen ~/ 3) {
          splitAt = idx + sep.length;
          break;
        }
      }
      if (splitAt <= 0) {
        splitAt = maxLen;
      }
      final part = remaining.substring(0, splitAt).trim();
      if (part.isNotEmpty) chunks.add(part);
      remaining = remaining.substring(splitAt).trimLeft();
    }
    if (remaining.isNotEmpty) chunks.add(remaining);
    return chunks;
  }
}
