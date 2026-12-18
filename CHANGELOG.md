## 0.1.0

* Initial release of `bhasha_kit`.
* `BhashaConfig`, `BhashaConfig.easy`, `BhashaLanguage` (12 presets including Odia `or`, value equality, and `defaultConversionEnabled`), and script-specific `BhashaTypography` presets (`devanagariDefault`, `odiaDefault`, `gurmukhiDefault`, `urduDefault`, `bengaliDefault`, `tamilDefault`, `teluguDefault`, `kannadaDefault`, `malayalamDefault`, `gujaratiDefault`).
* `BhashaProvider` with lifecycle-safe `BhashaScope`, `Bhasha` static helper facade, `BhashaQuickContextX`, runtime `updateDictionary()` / `updateConfig()`, `trPlural()`, `trMultiple()`, `translateBatch()`, `translateToMultiple()`, `translateMap()`, `translateList()`, `translateModel()`, and persisted master + per-language conversion ON/OFF toggles (`setDynamicTranslationEnabled`, `setLanguageConversionEnabled`, `toggleLanguageConversion`).
* `BhashaTranslationEngine` with TEN-style block + inline token masking (`[[_T0_]]`) HTML translation, longest-first glossary `protectedTerms`, `{param}` protection, in-flight deduplication, and bounded concurrency.
* `GoogleTranslatorAdapter` with GTX `POST` for > 500 chars, long-text chunking, multi-sentence reconstruction, and `MyMemory` warning filtering.
* `BhashaTextSanitizer` with URL masking, HTML text-node-only punctuation normalization (Indic danda `।`/`॥`, Urdu `۔`/`،`/`؟`, Western `.!?`), and Odia NMT/BPE repair (`cleanOdiaText`).
* Customizable widgets: `BhashaApp` (zero-boilerplate beginner wrapper with `GlobalMaterialLocalizations`), `BhashaText` (with `selectable` support), `BhashaHtmlView`, `BhashaApiBuilder`, `BhashaBadge`, `BhashaDropdown`, `BhashaPickerSheet`, `BhashaPickerDialog`, and `BhashaLanguageSettingsView`.
