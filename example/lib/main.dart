import 'package:bhasha_kit/bhasha_kit.dart';
import 'package:flutter/material.dart';

void main() {
  runApp(const BhashaKitExampleApp());
}

/// Beginner-friendly + full-featured example using `BhashaApp`.
///
/// Notice how `BhashaApp` automatically sets up:
/// - `BhashaScope` + `BhashaProvider`
/// - Persistent translation disk cache (`SharedPreferences`)
/// - Script-aware Indic/Odia/Urdu typography & RTL directionality
/// - Per-language & master conversion ON/OFF persistence
class BhashaKitExampleApp extends StatelessWidget {
  const BhashaKitExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return BhashaApp(
      debugShowCheckedModeBanner: false,
      title: 'BhashaKit Example',
      defaultLanguageCode: 'en',
      // Brand names or keywords that should NEVER be altered during translation
      protectedTerms: const ['BhashaKit', 'Flutter', 'The Eminent News'],
      // Static instant dictionary (works offline and even when dynamic conversion is OFF)
      dictionary: const {
        'en': {
          'app_title': 'BhashaKit Showcase',
          'greeting': 'Welcome, {user}!',
          'items_zero': 'No articles',
          'items_one': '{count} article',
          'items_other': '{count} articles',
          'switch_sheet': 'Picker + Toggles',
          'switch_dialog': 'Grid Picker',
          'settings_btn': 'Language Settings',
        },
        'hi': {
          'app_title': 'भाषाकिट शोकेस',
          'greeting': 'स्वागत है, {user}!',
          'items_zero': 'कोई लेख नहीं',
          'items_one': '{count} लेख',
          'items_other': '{count} लेख',
          'switch_sheet': 'पिकर + टॉगल',
          'switch_dialog': 'ग्रिड पिकर',
          'settings_btn': 'भाषा सेटिंग्स',
        },
      },
      // Optional custom adapter chain (defaults to GoogleTranslatorAdapter automatically)
      translator: FallbackTranslatorChain([
        CallbackTranslatorAdapter((text, sourceLang, targetLang) async {
          if (targetLang == 'hi' &&
              text.contains('Custom translator adapter demo')) {
            return 'कस्टम अनुवादक एडाप्टर डेमो — BhashaKit और Flutter के साथ।';
          }
          return null;
        }),
        const GoogleTranslatorAdapter(),
      ]),
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.indigo),
      home: const ExampleHomeScreen(),
    );
  }
}

class ExampleHomeScreen extends StatelessWidget {
  const ExampleHomeScreen({super.key});

  static const _sampleApiArticle = <String, dynamic>{
    'id': 'art_101',
    'published_at': '2026-12-08T10:30:00Z',
    'image_url': 'https://flutter.dev/images/flutter-logo-sharing.png',
    'headline': 'The Eminent News launches multi-script support with BhashaKit',
    'summary': 'Switch languages or toggle conversion ON/OFF anytime.',
    'body':
        '<p><b>BhashaKit</b> renders Hindi, Odia, Urdu and more with clean '
        'word spacing।अगला वाक्य भी साफ़ दिखेगा।</p>'
        '<blockquote>Inline links like <a href="https://flutter.dev">Flutter</a> '
        'stay grammatically intact inside sentences.</blockquote>',
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const BhashaText('app_title'),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: Center(child: BhashaBadge(showCode: true)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BhashaText(
                    'greeting',
                    params: const {'user': 'Ritesh'},
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(context.trPlural('items', 3)),
                  const SizedBox(height: 8),
                  const BhashaText(
                    'Custom translator adapter demo for BhashaKit.',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                onPressed:
                    () => Bhasha.openPicker(
                      context,
                      showConversionToggles: true,
                      showMasterToggle: true,
                    ),
                icon: const Icon(Icons.list_alt_rounded),
                label: const BhashaText('switch_sheet'),
              ),
              OutlinedButton.icon(
                onPressed: () => Bhasha.openDialogPicker(context),
                icon: const Icon(Icons.grid_view_rounded),
                label: const BhashaText('switch_dialog'),
              ),
              ElevatedButton.icon(
                onPressed: () => Bhasha.openSettings(context),
                icon: const Icon(Icons.tune_rounded),
                label: const BhashaText('settings_btn'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: BhashaApiBuilder.map(
                data: _sampleApiArticle,
                fields: const {'headline', 'summary'},
                htmlFields: const {'body'},
                builder: (context, article, isTranslating) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (isTranslating) const LinearProgressIndicator(),
                      Text(
                        article['headline'] as String,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      Text(article['summary'] as String),
                      const Divider(height: 20),
                      BhashaHtmlView(
                        html: article['body'] as String,
                        translateDynamic: false,
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
