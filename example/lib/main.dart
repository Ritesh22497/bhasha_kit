import 'package:bhasha_kit/bhasha_kit.dart';
import 'package:flutter/material.dart';

void main() {
  runApp(const BhashaKitExampleApp());
}

/// Demonstrates full customization of `bhasha_kit`:
/// - Custom static dictionary + `{param}` substitution
/// - Glossary `protectedTerms`
/// - `FallbackTranslatorChain` combining a custom translator & Google fallback
/// - `SharedPrefsTranslationCacheStore` persistence
/// - Customizable `BhashaText`, `BhashaHtmlView`, `BhashaBadge`, and pickers
class BhashaKitExampleApp extends StatelessWidget {
  const BhashaKitExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return BhashaScope(
      config: BhashaConfig(
        defaultLanguageCode: 'en',
        protectedTerms: const ['BhashaKit', 'Flutter'],
        dictionary: const {
          'en': {
            'app_title': 'BhashaKit Showcase',
            'greeting': 'Welcome, {user}!',
            'switch_sheet': 'Open Sheet Picker (List)',
            'switch_dialog': 'Open Dialog Picker (Grid)',
          },
          'hi': {
            'app_title': 'भाषाकिट शोकेस',
            'greeting': 'स्वागत है, {user}!',
            'switch_sheet': 'शीट पिकर खोलें (सूची)',
            'switch_dialog': 'डायलॉग पिकर खोलें (ग्रिड)',
          },
        },
        cacheStore: SharedPrefsTranslationCacheStore(
          ttl: const Duration(days: 7),
        ),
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
      ),
      builder: (context, bhasha) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'BhashaKit Example',
          locale: bhasha.currentLocale,
          theme: bhasha.applyTheme(
            ThemeData(useMaterial3: true, colorSchemeSeed: Colors.indigo),
          ),
          home: const ExampleHomeScreen(),
        );
      },
    );
  }
}

class ExampleHomeScreen extends StatelessWidget {
  const ExampleHomeScreen({super.key});

  static const _sampleHtml = '''
  <h3>Daily Update from <b>BhashaKit</b></h3>
  <p>BhashaKit helps <b>Flutter</b> apps render Hindi, Marathi, Tamil and more with clean word spacing।अगला वाक्य भी साफ़ दिखेगा।</p>
  <blockquote>Custom blockquote, inline links like <a href="https://flutter.dev">Flutter</a>, and responsive tables work out of the box.</blockquote>
  <table>
    <tr><th>Feature</th><th>Customizable</th></tr>
    <tr><td>Translator</td><td>Adapter / Chain</td></tr>
    <tr><td>Typography</td><td>Per-language</td></tr>
  </table>
  ''';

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
                    () =>
                        BhashaPickerSheet.show(context, showLanguageCode: true),
                icon: const Icon(Icons.list_alt_rounded),
                label: const BhashaText('switch_sheet'),
              ),
              OutlinedButton.icon(
                onPressed:
                    () => BhashaPickerDialog.show(
                      context,
                      layout: BhashaPickerLayout.grid,
                      style: const BhashaPickerStyle(
                        accentColor: Colors.indigo,
                        gridCrossAxisCount: 2,
                      ),
                    ),
                icon: const Icon(Icons.grid_view_rounded),
                label: const BhashaText('switch_dialog'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: BhashaHtmlView(html: _sampleHtml),
            ),
          ),
        ],
      ),
    );
  }
}
