## 0.1.0

* Initial release of `bhasha_kit`.
* `BhashaConfig`, `BhashaLanguage` (with `indianPresets` and value equality), and `BhashaTypography` / `BhashaTypographyHelper`.
* `BhashaProvider` (powered by `provider`) with lifecycle-safe `BhashaScope`, runtime `updateDictionary()` / `updateConfig()`, `trPlural()`, `translateBatch()`, and `BuildContext` helpers (`.bhasha`, `.bhashaRead`, `.tr()`, `.trPlural()`).
* Pluggable `TranslatorAdapter` (`GoogleTranslatorAdapter` with long-text chunking and multi-sentence reconstruction, `CallbackTranslatorAdapter`, `FallbackTranslatorChain`) and true-LRU `TranslationCacheStore` (`MemoryTranslationCacheStore`, coalesced `SharedPrefsTranslationCacheStore`).
* `BhashaTranslationEngine` with longest-first glossary `protectedTerms`, `{param}` placeholder protection, in-flight request deduplication, bounded concurrency, sync hot-cache lookup, and tag/script-preserving HTML translation.
* `BhashaTextSanitizer` for Devanagari danda (`।`/`॥`) word-wrap, HTML entity decoding, and script detection.
* Customizable widgets: `BhashaText`, `BhashaHtmlView`, `BhashaBadge`, `BhashaPickerSheet`, and `BhashaPickerDialog`.
