/// Signature for user-supplied custom translation functions.
typedef TranslateCallback =
    Future<String?> Function(String text, String sourceLang, String targetLang);

/// Contract for any translation engine (Google, DeepL, OpenAI/Gemini, custom REST API).
abstract class TranslatorAdapter {
  const TranslatorAdapter();

  /// Translates plain [text] from [sourceLang] (or `'auto'`) to [targetLang].
  /// Return `null` or empty string if this adapter cannot handle the request.
  Future<String?> translate(
    String text, {
    required String sourceLang,
    required String targetLang,
  });
}

/// Quick adapter wrapping a custom async callback function.
class CallbackTranslatorAdapter extends TranslatorAdapter {
  final TranslateCallback onTranslate;

  const CallbackTranslatorAdapter(this.onTranslate);

  @override
  Future<String?> translate(
    String text, {
    required String sourceLang,
    required String targetLang,
  }) => onTranslate(text, sourceLang, targetLang);
}

/// Tries multiple [TranslatorAdapter]s in priority order until one returns a non-empty result.
class FallbackTranslatorChain extends TranslatorAdapter {
  final List<TranslatorAdapter> adapters;

  const FallbackTranslatorChain(this.adapters);

  @override
  Future<String?> translate(
    String text, {
    required String sourceLang,
    required String targetLang,
  }) async {
    for (final adapter in adapters) {
      try {
        final result = await adapter.translate(
          text,
          sourceLang: sourceLang,
          targetLang: targetLang,
        );
        if (result != null && result.trim().isNotEmpty) {
          return result;
        }
      } catch (_) {
        // Move to next adapter in chain
      }
    }
    return null;
  }
}

