# bhasha_kit

A highly customizable, production-grade Flutter language-conversion & localization toolkit built on **`provider`**, crafted especially for multi-language apps and Indian scripts (Hindi, Marathi, Bengali, Tamil, Telugu, Kannada, Malayalam, Gujarati, Punjabi, Urdu, and more).

## Features

- **Provider-first state management**: `BhashaProvider` + lifecycle-safe `BhashaScope` + `.bhasha` / `.bhashaRead` / `.tr()` / `.trPlural()` `BuildContext` extensions.
- **Hybrid static + dynamic translation**: Static dictionaries with `{param}` placeholders and `trPlural` (`_zero`, `_one`, `_other`), runtime `updateDictionary()`, plus async translation with synchronous hot-cache reads and `translateBatch()`.
- **Resilient translation engine**: In-flight request deduplication, bounded concurrency (`maxConcurrentTranslations`), automatic long-text chunking (`GoogleTranslatorAdapter`), `{param}` & longest-first `protectedTerms` protection, smart script detection, and `onTranslationError` hooks.
- **Pluggable translator & two-tier cache**: Use `GoogleTranslatorAdapter` (`dict-chrome-ex` -> `gtx` -> `MyMemory`), wrap any API with `CallbackTranslatorAdapter`, chain backups with `FallbackTranslatorChain`, and swap true-LRU `MemoryTranslationCacheStore` / coalesced `SharedPrefsTranslationCacheStore` or implement your own.
- **Script-aware smart typography**: Automatic `BhashaTypography` tuning keeps Devanagari *shirorekha* intact (`wordSpacing`, `letterSpacing: 0.0`, `lineHeight`, and `BhashaTextSanitizer` around `।` / `॥`).
- **Customizable & RTL-aware UI widgets**:
  - `BhashaText` — static/dynamic text with `styleResolver`, `loadingBuilder`, `textScaler`, and full `builder`.
  - `BhashaHtmlView` — HTML rendering (`flutter_html`) with tag/script-block preservation, automatic RTL `Directionality`, safe URL scheme handling, custom styles, custom image/table builders, and full-screen image viewer.
  - `BhashaBadge` — accessible header pill switcher with custom `style`, icons, `tooltip`, or full `builder`.
  - `BhashaPickerSheet` & `BhashaPickerDialog` — keyboard-safe, searchable list/grid language pickers with `headerBuilder`, `itemBuilder`, and `emptyBuilder`.

## Quick Start

```dart
import 'package:bhasha_kit/bhasha_kit.dart';
import 'package:flutter/material.dart';

void main() {
  runApp(
    BhashaScope(
      config: const BhashaConfig(
        defaultLanguageCode: 'en',
        protectedTerms: ['Kubja', 'Flutter'],
        dictionary: {
          'en': {'app_title': 'Daily News', 'welcome': 'Hello, {name}!'},
          'hi': {'app_title': 'दैनिक समाचार', 'welcome': 'नमस्ते, {name}!'},
        },
      ),
      builder: (context, provider) {
        return MaterialApp(
          locale: provider.currentLocale,
          theme: provider.applyTheme(ThemeData.light()),
          home: const HomeScreen(),
        );
      },
    ),
  );
}
```

Use widgets anywhere inside the tree:

```dart
const BhashaText('welcome', params: {'name': 'Ritesh'});
const BhashaHtmlView(html: '<p>Breaking news from <b>Kubja</b>.</p>');
const BhashaBadge(); // Opens BhashaPickerSheet when tapped
```

See [example/lib/main.dart](example/lib/main.dart) for full customization examples (custom translator adapters, picker styles, grid layout, and custom typography).
