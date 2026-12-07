/// Text cleanup utilities ensuring Indic/Devanagari and HTML-translated text
/// never loses inter-word spaces or suffers mid-word wrapping glitches.
class BhashaTextSanitizer {
  static final RegExp _nonLatinScriptRegex = RegExp(
    r'[\u0370-\u03FF\u0400-\u052F\u0590-\u05FF\u0600-\u06FF\u0750-\u077F'
    r'\u0900-\u0D7F\u0E00-\u0E7F\u3040-\u30FF\u4E00-\u9FFF\uAC00-\uD7AF]',
  );
  static final RegExp _latinWordRegex = RegExp(r'[A-Za-z]{2,}');
  static final RegExp _devanagariRegex = RegExp(r'[\u0900-\u097F]');
  static final RegExp _urlRegex = RegExp(
    r'^(https?:\/\/|www\.)\S+$',
    caseSensitive: false,
  );
  static final RegExp _emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static final RegExp _handleRegex = RegExp(r'^@[A-Za-z0-9_.-]+$');
  static final RegExp _numericOrPunctRegex = RegExp(
    r'^[\d\s.,:%+\-–—/\\()\[\]{}$€£¥₹₩@#&*=|<>~`^!?।॥]+$',
  );

  /// Normalizes invisible spacing characters (`&nbsp;`, thin/NBSP spaces, soft hyphens)
  /// and inserts missing space after Devanagari danda (`।` / `॥`) before words.
  static String sanitizeForWordWrap(String text) {
    if (text.isEmpty) return text;
    return text
        .replaceAll('\u00AD', '')
        .replaceAll('\u200B', '')
        .replaceAll('&shy;', '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('\u00A0', ' ')
        .replaceAll(RegExp(r'[\u2002-\u200A\u202F\u205F\u3000]'), ' ')
        .replaceAllMapped(
          RegExp(r"""([।॥])([^\s<>"'\)\]\u0964\u0965”’»?!.,;:])"""),
          (m) => '${m[1]} ${m[2]}',
        );
  }

  /// Returns `true` if [text] contains non-Latin script characters (Indic, Arabic,
  /// CJK, Cyrillic, etc.), ignoring punctuation like `—`, `₹`, smart quotes, and emojis.
  static bool hasNonLatinScript(String text) =>
      text.isNotEmpty && _nonLatinScriptRegex.hasMatch(text);

  /// Returns `true` when [text] likely needs translation even if
  /// `targetLang == sourceLanguageCode` (e.g., mixed-script user input).
  static bool needsTranslationForSameLanguage(
    String text, {
    required String sourceLanguageCode,
  }) {
    final src = sourceLanguageCode.toLowerCase();
    const latinSources = {
      'en',
      'es',
      'fr',
      'de',
      'pt',
      'it',
      'nl',
      'sv',
      'no',
      'da',
      'fi',
      'pl',
      'tr',
      'id',
      'ms',
      'vi',
    };
    if (latinSources.contains(src)) {
      return hasNonLatinScript(text);
    }
    const devanagariSources = {
      'hi',
      'mr',
      'ne',
      'sa',
      'kok',
      'mai',
      'bho',
      'doi',
    };
    if (devanagariSources.contains(src)) {
      // Only translate if there are Latin words (excluding template tokens)
      return _latinWordRegex.hasMatch(text) && !_devanagariRegex.hasMatch(text);
    }
    return false;
  }

  /// Returns `true` for strings that should never be sent to a translator
  /// (pure numbers, currencies, punctuation, URLs, emails, or `@handles`).
  static bool isNonTranslatableToken(
    String text, {
    bool skipUrlsAndEmails = true,
  }) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return true;
    if (_numericOrPunctRegex.hasMatch(trimmed)) return true;
    if (skipUrlsAndEmails) {
      if (_urlRegex.hasMatch(trimmed) ||
          _emailRegex.hasMatch(trimmed) ||
          _handleRegex.hasMatch(trimmed)) {
        return true;
      }
    }
    return false;
  }

  /// Converts HTML markup into clean plain text while preserving paragraph breaks
  /// and word boundaries (ideal for height calculations, excerpts, or sharing).
  static String htmlToPlainText(String html) {
    if (html.isEmpty) return html;
    final withoutScripts = html
        .replaceAll(
          RegExp(r'<script\b[^>]*>[\s\S]*?<\/script>', caseSensitive: false),
          '',
        )
        .replaceAll(
          RegExp(r'<style\b[^>]*>[\s\S]*?<\/style>', caseSensitive: false),
          '',
        )
        .replaceAll(RegExp(r'<!--[\s\S]*?-->'), '');

    final cleanInput = sanitizeForWordWrap(withoutScripts);
    final withLineBreaks = cleanInput
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(
          RegExp(
            r'</(p|div|li|h[1-6]|tr|blockquote|pre)>',
            caseSensitive: false,
          ),
          '\n',
        )
        .replaceAll(RegExp(r'</(td|th)>', caseSensitive: false), ' ');

    var stripped = withLineBreaks.replaceAll(RegExp(r'<[^>]+>'), '');
    stripped = _decodeHtmlEntities(stripped)
        .replaceAll(RegExp(r'[ \t]*\n[ \t]*'), '\n')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .replaceAll(RegExp(r'[ \t]{2,}'), ' ');
    return sanitizeForWordWrap(stripped).trim();
  }

  static String _decodeHtmlEntities(String input) {
    const named = <String, String>{
      '&amp;': '&',
      '&lt;': '<',
      '&gt;': '>',
      '&quot;': '"',
      '&#39;': "'",
      '&apos;': "'",
      '&ndash;': '–',
      '&mdash;': '—',
      '&hellip;': '…',
      '&copy;': '©',
      '&reg;': '®',
      '&trade;': '™',
      '&lsquo;': '‘',
      '&rsquo;': '’',
      '&ldquo;': '“',
      '&rdquo;': '”',
    };
    var out = input;
    named.forEach((entity, char) {
      out = out.replaceAll(entity, char);
    });
    // Numeric decimal entities (&#123;)
    out = out.replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
      final code = int.tryParse(m[1]!);
      if (code == null || code <= 0 || code > 0x10FFFF) return m[0]!;
      return String.fromCharCode(code);
    });
    // Numeric hex entities (&#x1F600;)
    out = out.replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (m) {
      final code = int.tryParse(m[1]!, radix: 16);
      if (code == null || code <= 0 || code > 0x10FFFF) return m[0]!;
      return String.fromCharCode(code);
    });
    return out;
  }
}
