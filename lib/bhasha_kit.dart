/// A highly customizable Flutter localization, multi-language API conversion,
/// and dynamic translation toolkit powered by `Provider`, featuring script-aware
/// Indic/Odia/Urdu typography, per-language conversion ON/OFF toggles, protected
/// glossary terms, pluggable translator adapters and caches, and beginner-friendly
/// widgets (`BhashaApp`, `BhashaText`, `BhashaHtmlView`, `BhashaApiBuilder`,
/// `BhashaBadge`, `BhashaPickerSheet`, `BhashaLanguageSettingsView`).
library;

// Configuration & Typography
export 'src/config/bhasha_config.dart';
export 'src/config/bhasha_language.dart';
export 'src/config/bhasha_typography.dart';

// Provider, Scope & Beginner Facade
export 'src/provider/bhasha_facade.dart';
export 'src/provider/bhasha_provider.dart';
export 'src/provider/bhasha_scope.dart';

// Translation Engine, Cache & Adapters
export 'src/translation/google_translator_adapter.dart';
export 'src/translation/text_sanitizer.dart';
export 'src/translation/translation_cache.dart';
export 'src/translation/translation_engine.dart';
export 'src/translation/translator_adapter.dart';

// Customizable Widgets
export 'src/widgets/bhasha_api_builder.dart';
export 'src/widgets/bhasha_app.dart';
export 'src/widgets/bhasha_badge.dart';
export 'src/widgets/bhasha_dropdown.dart';
export 'src/widgets/bhasha_html_view.dart';
export 'src/widgets/bhasha_picker.dart';
export 'src/widgets/bhasha_settings_view.dart';
export 'src/widgets/bhasha_text.dart';
