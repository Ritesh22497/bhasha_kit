/// A highly customizable Flutter localization and dynamic translation toolkit
/// powered by `Provider`, featuring script-aware Indic/Devanagari typography,
/// protected glossary terms, pluggable translator adapters and caches, and
/// customizable text, HTML, badge, and language-picker widgets.
library;

// Configuration & Typography
export 'src/config/bhasha_config.dart';
export 'src/config/bhasha_language.dart';
export 'src/config/bhasha_typography.dart';

// Provider & Scope
export 'src/provider/bhasha_provider.dart';
export 'src/provider/bhasha_scope.dart';

// Translation Engine, Cache & Adapters
export 'src/translation/google_translator_adapter.dart';
export 'src/translation/text_sanitizer.dart';
export 'src/translation/translation_cache.dart';
export 'src/translation/translation_engine.dart';
export 'src/translation/translator_adapter.dart';

// Customizable Widgets
export 'src/widgets/bhasha_badge.dart';
export 'src/widgets/bhasha_html_view.dart';
export 'src/widgets/bhasha_picker.dart';
export 'src/widgets/bhasha_text.dart';
