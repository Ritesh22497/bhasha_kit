/// Text cleanup and language-syntax normalization utilities ensuring Indic,
/// Urdu/RTL, Odia, and Latin text never loses inter-word spaces, corrupts
/// punctuation grammar, or suffers mid-word wrapping glitches.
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
  static final RegExp _isoDateOrUuidRegex = RegExp(
    r'^(\d{4}-\d{2}-\d{2}([T ]\d{2}:\d{2}(:\d{2}(\.\d+)?)?Z?)?|[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})$',
  );

  /// Normalizes invisible spacing characters, removes stray spaces before
  /// punctuation, and guarantees readable spaces after Indic danda (`।`/`॥`),
  /// Urdu punctuation (`۔`/`،`/`؟`), and Western sentence stops while keeping
  /// URLs, emails, and HTML tag attributes untouched.
  ///
  /// When [languageCode] is `'or'`, Odia-specific NMT/BPE cleanup ([cleanOdiaText])
  /// is also applied automatically to text nodes.
  static String sanitizeForWordWrap(String text, {String? languageCode}) {
    if (text.isEmpty) return text;
    final sanitized = _transformHtmlTextNodes(text, _sanitizePlainTextSegment);
    if (languageCode != null && languageCode.toLowerCase() == 'or') {
      return _transformHtmlTextNodes(sanitized, _cleanOdiaPreservingSpacing);
    }
    return sanitized;
  }

  /// Applies language-specific sentence & punctuation normalization.
  static String sanitizeForLanguage(String text, String languageCode) {
    return sanitizeForWordWrap(text, languageCode: languageCode);
  }

  static String _sanitizePlainTextSegment(String text) {
    if (text.isEmpty) return text;

    // Mask URLs and emails so punctuation rules never split domains or queries.
    final protected = <String>[];
    var masked = text.replaceAllMapped(
      RegExp(
        r'''(https?:\/\/[^\s<>"']+|www\.[^\s<>"']+|[^\s@<>"']+@[^\s@<>"']+\.[^\s@<>"']+)''',
        caseSensitive: false,
      ),
      (m) {
        final idx = protected.length;
        protected.add(m.group(0)!);
        return '[[_BKURL_${idx}_]]';
      },
    );

    masked = masked
        .replaceAll('\u00AD', '')
        .replaceAll('\u200B', '')
        .replaceAll('&shy;', '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('\u00A0', ' ')
        .replaceAll(RegExp(r'[\u2002-\u200A\u202F\u205F\u3000]'), ' ')
        // Remove stray spaces before Indic, Urdu, and Western punctuation.
        .replaceAllMapped(
          RegExp(r'[ \t]+([।॥\u06D4\u060C\u061F\u061B.,!?:;])'),
          (m) => m[1]!,
        )
        // Ensure space after Devanagari/Bengali/Odia/Punjabi danda before words.
        .replaceAllMapped(
          RegExp(r"""([।॥])([^\s<>"'\)\]\u0964\u0965”’»?!.,;:])"""),
          (m) => '${m[1]} ${m[2]}',
        )
        // Ensure space after Urdu full stop (۔), comma (،), or question mark (؟).
        .replaceAllMapped(
          RegExp(
            r"""([\u06D4\u060C\u061F])([^\s<>"'\)\]\u06D4\u060C\u061F”’»])""",
          ),
          (m) => '${m[1]} ${m[2]}',
        )
        // Ensure space after Western sentence punctuation when directly followed by a letter.
        .replaceAllMapped(
          RegExp(r'([.!?])([a-zA-Z\u0900-\u0D7F])'),
          (m) => '${m[1]} ${m[2]}',
        );

    for (var i = 0; i < protected.length; i++) {
      masked = masked.replaceAll('[[_BKURL_${i}_]]', protected[i]);
    }
    return masked;
  }

  static String _cleanOdiaPreservingSpacing(String node) {
    final leading = RegExp(r'^\s+').stringMatch(node) ?? '';
    final trailing = RegExp(r'\s+$').stringMatch(node) ?? '';
    final cleaned = cleanOdiaText(node);
    if (cleaned.isEmpty) return node;
    return '$leading$cleaned$trailing';
  }

  /// Transforms only text outside `<...>` HTML tags so attributes (`src`, `href`)
  /// are never altered.
  static String _transformHtmlTextNodes(
    String input,
    String Function(String) transform,
  ) {
    if (input.isEmpty) return input;
    if (!input.contains('<') || !input.contains('>')) {
      return transform(input);
    }

    final tagRegex = RegExp(r'<[^>]+>');
    final matches = tagRegex.allMatches(input).toList(growable: false);
    if (matches.isEmpty) {
      return transform(input);
    }

    final buffer = StringBuffer();
    var lastIndex = 0;
    for (final match in matches) {
      if (match.start > lastIndex) {
        buffer.write(transform(input.substring(lastIndex, match.start)));
      }
      buffer.write(input.substring(match.start, match.end));
      lastIndex = match.end;
    }
    if (lastIndex < input.length) {
      buffer.write(transform(input.substring(lastIndex)));
    }
    return buffer.toString();
  }

  /// Repairs common Odia NMT/BPE anomalies:
  /// 1. Converts ASCII pipe `|` sentence terminators into Indic Danda `।`.
  /// 2. Repairs subword BPE token corruptions where English roots or dots
  ///    are injected inside Odia words.
  /// 3. Normalizes punctuation spacing around danda and matras.
  static String cleanOdiaText(String text) {
    if (text.isEmpty) return text;

    var res = text
        .replaceAll('&nbsp;', ' ')
        .replaceAll('\u00A0', ' ')
        .replaceAll('\u200B', '')
        .replaceAll('\u00AD', '');

    // Replace ASCII pipe `|` sentence terminators with Indic Danda `।`
    res = res.replaceAllMapped(RegExp(r'[ \t]*\|+[ \t]*'), (_) => '। ');

    // AI-vowel (ୈ) Vriddhi derivations
    res = res
        .replaceAll(
          RegExp(
            r'ବ\s*(?:scientific|scient|ସାଇଣ୍ଟିଫିକ୍)\s*ଜ୍ଞାନିକ',
            caseSensitive: false,
          ),
          'ବୈଜ୍ଞାନିକ',
        )
        .replaceAll(
          RegExp(r'ବ\s*(?:techn\w*|technology)\s*ଷୟିକ', caseSensitive: false),
          'ବୈଷୟିକ',
        )
        .replaceAll(
          RegExp(r'ବ\s*(?:foreign|foreig\w*)\s*ଦେଶିକ', caseSensitive: false),
          'ବୈଦେଶିକ',
        )
        .replaceAll(
          RegExp(
            r'ବ\s*(?:electronic|electric\w*)\s*ଦ୍ୟୁତିକ',
            caseSensitive: false,
          ),
          'ବୈଦ୍ୟୁତିକ',
        )
        .replaceAll(
          RegExp(
            r'ଅର୍ଥନ\s*(?:reforms?|economic\w*|\.|\s*)\s*ତିକ',
            caseSensitive: false,
          ),
          'ଅର୍ଥନୈତିକ',
        )
        .replaceAll(
          RegExp(r'ରାଜନ\s*(?:political|polit\w*)\s*ତିକ', caseSensitive: false),
          'ରାଜନୈତିକ',
        )
        .replaceAll(
          RegExp(r'ନ\s*(?:moral)\s*ତିକ', caseSensitive: false),
          'ନୈତିକ',
        )
        .replaceAll(
          RegExp(r'ଦ\s*(?:daily)\s*ନିକ', caseSensitive: false),
          'ଦୈନିକ',
        )
        .replaceAll(
          RegExp(
            r'ଶ\s*(?:educational|education)\s*କ୍ଷିକ',
            caseSensitive: false,
          ),
          'ଶୈକ୍ଷିକ',
        );

    // AU-vowel (ୌ) derivations
    res = res
        .replaceAll(
          RegExp(r'ଭ\s*(?:ograph|geograph\w*)\s*ଗୋଳିକ', caseSensitive: false),
          'ଭୌଗୋଳିକ',
        )
        .replaceAll(
          RegExp(r'ମ\s*(?:fundamental|basic)\s*ଳିକ', caseSensitive: false),
          'ମୌଳିକ',
        )
        .replaceAll(
          RegExp(
            r'ସ\s*(?:ar|solar)\s*ର(?=[\s।,!?:;]|$|\b)',
            caseSensitive: false,
          ),
          'ସୌର',
        )
        .replaceAll(
          RegExp(r'ଭ\s*(?:physic\w*)\s*ତିକ', caseSensitive: false),
          'ଭୌତିକ',
        );

    // Independent vowels ଐ, ଔ
    res = res
        .replaceAll(
          RegExp(r'(?:Supreme\s+|histor\w*\s*)ତିହାସିକ', caseSensitive: false),
          'ଐତିହାସିକ',
        )
        .replaceAll(
          RegExp(r'(?:heritage\s*)ତିହ୍ୟ', caseSensitive: false),
          'ଐତିହ୍ୟ',
        )
        .replaceAll(
          RegExp(r'(?:phar\w*|pharmaceutical)\s*ଷଧ', caseSensitive: false),
          'ଔଷଧ',
        )
        .replaceAll(
          RegExp(r'(?:industrial)\s*ଦ୍ୟୋଗିକ', caseSensitive: false),
          'ଔଦ୍ୟୋଗିକ',
        );

    // Flapped ଢ / ଢ଼ & reading words
    res = res
        .replaceAll(
          RegExp(r'ପ\s*(?:to|read|\.|\s*)\s*ିବାକୁ', caseSensitive: false),
          'ପଢ଼ିବାକୁ',
        )
        .replaceAll(
          RegExp(r'ପ\s*(?:to|read|\.|\s*)\s*଼?ନ୍ତୁ', caseSensitive: false),
          'ପଢ଼ନ୍ତୁ',
        )
        .replaceAll(
          RegExp(r'ପ\s*(?:to|read|\.|\s*)\s*ିବା', caseSensitive: false),
          'ପଢ଼ିବା',
        )
        .replaceAll(
          RegExp(r'ପି\s*(?:generation|gen)\s*ିର', caseSensitive: false),
          'ପିଢ଼ିର',
        )
        .replaceAll(
          RegExp(r'ପି\s*(?:generation|gen)\s*ି', caseSensitive: false),
          'ପିଢ଼ି',
        );

    // Conjuncts with ୱ
    res = res
        .replaceAll(
          RegExp(r'ସ୍\s*(?:welcome)\s*ାଗତ', caseSensitive: false),
          'ସ୍ୱାଗତ',
        )
        .replaceAll(
          RegExp(
            r'ଆହ୍\s*(?:to|toward|\.|\s*challenge\w*)\s*ାନ',
            caseSensitive: false,
          ),
          'ଆହ୍ୱାନ',
        );

    // Repair rogue English token stuck before an Odia matra ([\u0B3E-\u0B57])
    res =
        res
            .replaceAllMapped(
              RegExp(r'([\u0B15-\u0B39])\s+[A-Za-z]+\s*([\u0B3E-\u0B57])'),
              (m) => '${m[1]}${m[2]}',
            )
            .replaceAll(RegExp(r'\s*\.\s*([\u0B3E-\u0B57])'), r'$1')
            .replaceAll(RegExp(r'[ \t]+([।॥.,!?:;])'), r'$1')
            .replaceAllMapped(
              RegExp(r"""([।॥])([^\s<>"'\)\]\u0964\u0965”’»?!.,;:])"""),
              (m) => '${m[1]} ${m[2]}',
            )
            .replaceAll(RegExp(r'[ \t]*।+[ \t]*।+'), '। ')
            .replaceAll(RegExp(r'[ \t]{2,}'), ' ')
            .trim();

    return res;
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
      return _latinWordRegex.hasMatch(text) && !_devanagariRegex.hasMatch(text);
    }
    return false;
  }

  /// Returns `true` for strings that should never be sent to a translator
  /// (pure numbers, currencies, punctuation, ISO timestamps, UUIDs, URLs, emails, `@handles`).
  static bool isNonTranslatableToken(
    String text, {
    bool skipUrlsAndEmails = true,
  }) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return true;
    if (_numericOrPunctRegex.hasMatch(trimmed)) return true;
    if (_isoDateOrUuidRegex.hasMatch(trimmed)) return true;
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
    out = out.replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
      final code = int.tryParse(m[1]!);
      if (code == null || code <= 0 || code > 0x10FFFF) return m[0]!;
      return String.fromCharCode(code);
    });
    out = out.replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (m) {
      final code = int.tryParse(m[1]!, radix: 16);
      if (code == null || code <= 0 || code > 0x10FFFF) return m[0]!;
      return String.fromCharCode(code);
    });
    return out;
  }
}
