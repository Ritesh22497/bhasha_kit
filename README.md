# bhasha_kit

[![pub package](https://img.shields.io/pub/v/bhasha_kit.svg)](https://pub.dev/packages/bhasha_kit)
[![GitHub](https://img.shields.io/badge/GitHub-Ritesh22497%2Fbhasha__kit-blue)](https://github.com/Ritesh22497/bhasha_kit)

**Package URL:** [https://pub.dev/packages/bhasha_kit](https://pub.dev/packages/bhasha_kit)

A beginner-friendly yet production-grade Flutter localization, API-data conversion, and multi-script typography toolkit built on **`provider`** and inspired by **The Eminent News** (`en`, `hi`, `mr`, `ur`, `ta`, `te`, `gu`, `bn`, `pa`, `kn`, `ml`, `or`).

---

## Installation

```bash
flutter pub add bhasha_kit
```

Or add it to your `pubspec.yaml` from [pub.dev](https://pub.dev/packages/bhasha_kit):

```yaml
dependencies:
  bhasha_kit: ^0.1.0
```

---

## 1. 30-Second Quick Start (Beginner Mode)

Replace `MaterialApp` with **`BhashaApp`**. Persistent caching, 12 Indian languages, Indic/RTL typography, grammar/punctuation rules, and language toggles work **out of the box**:

```dart
import 'package:bhasha_kit/bhasha_kit.dart';
import 'package:flutter/material.dart';

void main() {
  runApp(
    const BhashaApp(
      defaultLanguageCode: 'en',
      protectedTerms: ['MyBrand', 'Flutter'],
      dictionary: {
        'en': {'title': 'Daily News', 'welcome': 'Hello, {name}!'},
        'hi': {'title': 'दैनिक समाचार', 'welcome': 'नमस्ते, {name}!'},
      },
      home: HomeScreen(),
    ),
  );
}
```

Inside any screen:

```dart
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const BhashaText('title'),
        actions: const [BhashaBadge()], // Tap to switch language!
      ),
      body: Column(
        children: [
          const BhashaText('welcome', params: {'name': 'Ritesh'}),
          const BhashaText('Breaking news from MyBrand!'), // Auto-translated!
          ElevatedButton(
            onPressed: () => Bhasha.openSettings(context), // ON/OFF controls
            child: const Text('Language Settings'),
          ),
        ],
      ),
    );
  }
}
```

---

## 2. Core Features & Step-by-Step Recipes

### A. Static Localization + Placeholders + Plurals
* **Widget**: `const BhashaText('welcome', params: {'name': 'Ritesh'})`
* **String lookup**: `context.tr('welcome', params: {'name': 'Ritesh'})` or `Bhasha.tr(context, 'welcome')`
* **Plurals** (`_zero`, `_one`, `_other` keys in `dictionary`):
  ```dart
  // Dictionary: {'items_zero': 'No items', 'items_one': '{count} item', 'items_other': '{count} items'}
  Text(context.trPlural('items', 3)); // -> "3 items"
  ```ताज़ा खबर'}});
  ```

### B. Sentence-Accurate HTML (`BhashaHtmlView`)
Uses **Smart Inline Token Masking (`[[_T0_]]`)** so sentences like `<p>The <b>Supreme Court</b> ruled today.</p>` translate as **one grammatical unit** (preserving Hindi/Marathi/Odia/Urdu word order) while protecting URLs, `<code>`, `<pre>`, `<script>`, and `<style>`:

```dart
const BhashaHtmlView(
  html: '<p>The <b>Supreme Court</b> ruled today।अगला वाक्य भी साफ़ दिखेगा।</p>',
);
```

### C. Convert API Data (JSON Maps, Lists, Models)
Automatically skips `id`, `slug`, `image_url`, `created_at`, UUIDs, URLs, emails, and numbers while translating text and `htmlFields`:

```dart
// 1. Declarative Widget for API Map or List
BhashaApiBuilder.map(
  data: apiArticleJson,
  fields: const {'headline', 'summary'},
  htmlFields: const {'body'},
  builder: (context, article, isTranslating) {
    return Column(
      children: [
        if (isTranslating) const LinearProgressIndicator(),
        Text(article['headline']),
        BhashaHtmlView(html: article['body'], translateDynamic: false),
      ],
    );
  },
);

// 2. Programmatic API Conversion
final translatedMap = await Bhasha.translateMap(
  context,
  apiArticleJson,
  fields: const {'headline', 'summary'},
  htmlFields: const {'body'},
);

final translatedList = await Bhasha.translateList(
  context,
  apiArticlesList,
  fields: const {'headline'},
);

// 3. Typed Dart Model Conversion
final translatedModel = await context.bhashaRead.translateModel<Article>(
  article,
  toJson: (a) => a.toJson(),
  fromJson: Article.fromJson,
  fields: const {'title', 'summary'},
);
```

### D. Multi-Language Conversion in One Call
Convert static keys, text, HTML, or API JSON maps into **multiple target languages** at once:

```dart
final multiText = await Bhasha.translateToMultiple(
  context,
  'Breaking News',
  targetLanguageCodes: ['hi', 'mr', 'or'],
);
// {'hi': '...', 'mr': '...', 'or': '...'}

final multiApi = await Bhasha.translateMapToMultiple(
  context,
  apiArticleJson,
  targetLanguageCodes: ['hi', 'mr', 'ta'],
  fields: const {'headline'},
);
```

### E. Turn Conversion ON / OFF (Globally or Per Language)
Control exactly which languages are converted dynamically. When a language's conversion is **OFF**, static `dictionary` translations (`tr`) still work, while dynamic/API calls return the original text cleanly without hitting any API:

```dart
// In config (disable conversion for 'en' and 'ta' by default):
BhashaApp(
  disabledConversionCodes: const ['en', 'ta'],
  home: const HomeScreen(),
);

// At runtime (automatically saved in SharedPreferences):
await Bhasha.setConversion(context, 'hi', false);      // Turn Hindi OFF
await Bhasha.toggleConversion(context, 'hi');          // Toggle Hindi
await Bhasha.setDynamicConversion(context, false);     // Master switch OFF

// Built-in UI with switches:
await Bhasha.openSettings(context);                    // Full settings page
await Bhasha.openPicker(context, showConversionToggles: true, showMasterToggle: true);
```

---

## 3. Complete API Cheatsheet

| Component | Purpose |
| :--- | :--- |
| `BhashaApp` | All-in-one `MaterialApp` + `BhashaScope` wrapper for beginners |
| `BhashaScope` | Provider wrapper when you want to build your own `MaterialApp` |
| `BhashaConfig` / `BhashaConfig.easy` | Central configuration (languages, dictionary, cache, ON/OFF defaults) |
| `BhashaProvider` / `Bhasha` | State manager & static one-line helper facade |
| `BhashaText` | Localized + dynamically translated `Text` with smart Indic spacing |
| `BhashaHtmlView` | Localized HTML viewer with inline-tag grammar masking & image zoom |
| `BhashaApiBuilder` | Reactive converter widget for JSON `Map`, `List`, and models |
| `BhashaBadge` | Tappable header chip showing current language |
| `BhashaDropdown` | Inline Material dropdown language selector for forms & onboarding |
| `BhashaPickerSheet` / `BhashaPickerDialog` | Searchable list/grid language pickers (with optional ON/OFF switches) |
| `BhashaLanguageSettingsView` | Full settings page with search, active card, master & per-language switches |
| `BhashaTextSanitizer` | Indic danda (`।`/`॥`), Urdu (`۔`/`،`/`؟`), Western spacing, & Odia BPE repair |
| `GoogleTranslatorAdapter` / `FallbackTranslatorChain` | Built-in multi-endpoint translator (`dict-chrome-ex` -> `GTX` -> `MyMemory`) |
| `SharedPrefsTranslationCacheStore` | Persistent two-tier LRU + disk cache with TTL |

See [example/lib/main.dart](example/lib/main.dart) for a complete working app.
