import 'dart:async';
import 'dart:convert';

import 'package:bhasha_kit/bhasha_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('BhashaTextSanitizer & BhashaTypography', () {
    test(
      'adds readable space after Devanagari danda except closing quotes',
      () {
        const input = 'यह पहला वाक्य है।दूसरा वाक्य यहाँ है॥तीसरा वाक्य है।”';
        final result = BhashaTextSanitizer.sanitizeForWordWrap(input);
        expect(
          result,
          'यह पहला वाक्य है। दूसरा वाक्य यहाँ है॥ तीसरा वाक्य है।”',
        );
      },
    );

    test(
      'strips HTML tags, scripts, and decodes entities in htmlToPlainText',
      () {
        const html =
            '<style>p{color:red}</style><script>alert(1)</script>'
            '<p>Hello <b>World</b>&nbsp;&amp; <i>Flutter</i>&mdash;2026&#33;</p>';
        expect(
          BhashaTextSanitizer.htmlToPlainText(html),
          'Hello World & Flutter—2026!',
        );
      },
    );

    test(
      'tunes Devanagari style with 0.0 letterSpacing to preserve shirorekha',
      () {
        const base = TextStyle(fontSize: 16, letterSpacing: -0.5);
        final tuned = BhashaTypographyHelper.tuneTextStyle(
          base,
          languageCode: 'hi',
          sampleText: 'नमस्ते दुनिया',
          applyLineHeight: true,
        );

        expect(tuned?.letterSpacing, 0.0);
        expect(
          tuned?.wordSpacing,
          BhashaTypography.devanagariDefault.wordSpacing,
        );
        expect(tuned?.height, BhashaTypography.devanagariDefault.lineHeight);
        expect(tuned?.fontFamilyFallback, contains('Noto Sans Devanagari'));
      },
    );

    test('BhashaLanguage and BhashaTypography implement value equality', () {
      const a = BhashaLanguage(
        code: 'hi',
        countryCode: 'IN',
        name: 'Hindi',
        nativeName: 'हिन्दी',
        metadata: {'id': 1},
      );
      const b = BhashaLanguage(
        code: 'hi',
        countryCode: 'IN',
        name: 'Hindi',
        nativeName: 'हिन्दी',
        metadata: {'id': 1},
      );
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(BhashaLanguage.tryFindByCode([a], 'hi_in'), equals(a));
      expect(BhashaLanguage.tryFindByCode([a], 'unknown'), isNull);
    });
  });

  group('Translation Adapters & Cache', () {
    test(
      'GoogleTranslatorAdapter parses multi-sentence dict-chrome-ex response',
      () async {
        final mockClient = MockClient((request) async {
          expect(request.url.host, 'clients5.google.com');
          return http.Response(
            jsonEncode([
              ['नमस्ते भारत।', 'en'],
              ['कैसे हैं आप?', 'en'],
            ]),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        });

        final adapter = GoogleTranslatorAdapter(client: mockClient);
        final result = await adapter.translate(
          'Hello India. How are you?',
          sourceLang: 'en',
          targetLang: 'hi',
        );
        expect(result, 'नमस्ते भारत। कैसे हैं आप?');
      },
    );

    test('GoogleTranslatorAdapter rejects MyMemory warning responses', () async {
      final mockClient = MockClient((request) async {
        if (request.url.host == 'api.mymemory.translated.net') {
          return http.Response(
            jsonEncode({
              'responseStatus': 429,
              'responseData': {
                'translatedText':
                    'MYMEMORY WARNING: YOU USED ALL AVAILABLE FREE TRANSLATIONS',
              },
            }),
            200,
          );
        }
        return http.Response('err', 500);
      });

      final adapter = GoogleTranslatorAdapter(client: mockClient);
      final result = await adapter.translate(
        'Hello',
        sourceLang: 'en',
        targetLang: 'hi',
      );
      expect(result, isNull);
    });

    test(
      'GoogleTranslatorAdapter chunks long texts beyond maxChunkLength',
      () async {
        var calls = 0;
        final mockClient = MockClient((request) async {
          calls++;
          final q = request.url.queryParameters['q'] ?? '';
          return http.Response(
            jsonEncode(['[$q]', 'en']),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        });

        final adapter = GoogleTranslatorAdapter(
          client: mockClient,
          maxChunkLength: 40,
        );
        final result = await adapter.translate(
          'First sentence here. Second sentence follows right after.',
          sourceLang: 'en',
          targetLang: 'hi',
        );
        expect(calls, greaterThanOrEqualTo(2));
        expect(result, contains('First sentence here.'));
        expect(result, contains('Second sentence follows right after.'));
      },
    );

    test(
      'FallbackTranslatorChain falls through errors and null results',
      () async {
        final chain = FallbackTranslatorChain([
          CallbackTranslatorAdapter(
            (_, __, ___) async => throw Exception('boom'),
          ),
          CallbackTranslatorAdapter((_, __, ___) async => null),
          CallbackTranslatorAdapter((text, _, tl) async => '$text [$tl]'),
        ]);

        final result = await chain.translate(
          'News',
          sourceLang: 'en',
          targetLang: 'hi',
        );
        expect(result, 'News [hi]');
      },
    );

    test('MemoryTranslationCacheStore uses true LRU eviction', () async {
      final cache = MemoryTranslationCacheStore(maxEntries: 2);
      await cache.write('a', '1');
      await cache.write('b', '2');
      // Touch 'a' so 'b' becomes least-recently-used
      expect(await cache.read('a'), '1');
      await cache.write('c', '3');

      expect(await cache.read('a'), '1');
      expect(await cache.read('b'), isNull);
      expect(await cache.read('c'), '3');
    });

    test(
      'SharedPrefsTranslationCacheStore handles concurrent writes and prefix clear',
      () async {
        final cache1 = SharedPrefsTranslationCacheStore(
          storageKey: 'test_cache',
        );
        await Future.wait([
          cache1.write('hi_en_t_hello', 'नमस्ते'),
          cache1.write('mr_en_t_hello', 'नमस्कार'),
        ]);

        final cache2 = SharedPrefsTranslationCacheStore(
          storageKey: 'test_cache',
        );
        final reads = await Future.wait([
          cache2.read('hi_en_t_hello'),
          cache2.read('mr_en_t_hello'),
        ]);
        expect(reads, ['नमस्ते', 'नमस्कार']);

        await cache2.clear(keyPrefix: 'hi_');
        expect(await cache2.read('hi_en_t_hello'), isNull);
        expect(await cache2.read('mr_en_t_hello'), 'नमस्कार');
      },
    );
  });

  group('BhashaTranslationEngine', () {
    test(
      'protects overlapping glossary terms, params, and HTML tag/script blocks',
      () async {
        final engine = BhashaTranslationEngine(
          BhashaConfig(
            protectedTerms: const ['Kubja', 'Kubja Pro', 'Flutter'],
            translator: CallbackTranslatorAdapter((text, _, tl) async {
              if (!text.contains('Kubja') && !text.contains('{name}')) {
                if (text.startsWith('Welcome to ')) {
                  return text.replaceFirst('Welcome to', 'स्वागत है');
                }
              }
              if (text == 'Hello') return 'नमस्ते';
              if (text == 'world') return 'दुनिया';
              return '$text-$tl';
            }),
          ),
        );

        final plain = await engine.translateText(
          'Welcome to Kubja Pro, {name}',
          'hi',
          params: const {'name': 'Ritesh'},
        );
        expect(plain, 'स्वागत है Kubja Pro, Ritesh');

        final htmlOut = await engine.translateHtml(
          '<p>Hello <b>world</b></p><code>keepCode()</code>',
          'hi',
        );
        expect(htmlOut, '<p>नमस्ते <b>दुनिया</b></p><code>keepCode()</code>');
      },
    );

    test(
      'skips translation for punctuation, URLs, emails, and same-language non-ASCII symbols',
      () async {
        var adapterCalls = 0;
        final engine = BhashaTranslationEngine(
          BhashaConfig(
            sourceLanguageCode: 'en',
            translator: CallbackTranslatorAdapter((text, _, tl) async {
              adapterCalls++;
              return '$text [$tl]';
            }),
          ),
        );

        expect(
          await engine.translateText('Price is ₹100 — today', 'en'),
          'Price is ₹100 — today',
        );
        expect(
          await engine.translateText('https://flutter.dev', 'hi'),
          'https://flutter.dev',
        );
        expect(
          await engine.translateText('user@example.com', 'hi'),
          'user@example.com',
        );
        expect(adapterCalls, 0);
      },
    );

    test(
      'deduplicates concurrent in-flight requests and reports errors',
      () async {
        var adapterCalls = 0;
        Object? capturedError;
        final completer = Completer<String?>();

        final dedupEngine = BhashaTranslationEngine(
          BhashaConfig(
            translator: CallbackTranslatorAdapter((_, __, ___) {
              adapterCalls++;
              return completer.future;
            }),
          ),
        );

        final f1 = dedupEngine.translateText('Headline', 'hi');
        final f2 = dedupEngine.translateText('Headline', 'hi');
        final f3 = dedupEngine.translateText('Headline', 'hi');

        completer.complete('सुर्खी');
        expect(await Future.wait([f1, f2, f3]), ['सुर्खी', 'सुर्खी', 'सुर्खी']);
        expect(adapterCalls, 1);

        final errorEngine = BhashaTranslationEngine(
          BhashaConfig(
            onTranslationError: (err, _, __, ___) => capturedError = err,
            translator: CallbackTranslatorAdapter(
              (_, __, ___) async => throw StateError('adapter down'),
            ),
          ),
        );
        expect(await errorEngine.translateText('Fallback', 'hi'), 'Fallback');
        expect(capturedError, isA<StateError>());
      },
    );

    test('supports pluralization via lookupPlural', () {
      final engine = BhashaTranslationEngine(
        const BhashaConfig(
          dictionary: {
            'en': {
              'items_zero': 'No items',
              'items_one': '{count} item',
              'items_other': '{count} items',
            },
          },
        ),
      );

      expect(engine.lookupPlural('items', 0, 'en'), 'No items');
      expect(engine.lookupPlural('items', 1, 'en'), '1 item');
      expect(engine.lookupPlural('items', 5, 'en'), '5 items');
    });
  });

  group('BhashaProvider & Widgets', () {
    test(
      'changeLanguage before storage load completes is not overwritten',
      () async {
        final loadCompleter = Completer<String?>();
        final provider = BhashaProvider(
          config: BhashaConfig(
            defaultLanguageCode: 'en',
            onLoadLanguage: () => loadCompleter.future,
            onSaveLanguage: (_) async {},
          ),
        );

        await provider.changeLanguage('mr');
        loadCompleter.complete('hi');
        await provider.initialized;

        expect(provider.currentLanguageCode, 'mr');
      },
    );

    test(
      'updateDictionary merges entries and tr interpolates fallback params',
      () {
        final provider = BhashaProvider(
          config: const BhashaConfig(
            defaultLanguageCode: 'en',
            persistSelection: false,
          ),
        );

        expect(
          provider.tr('Hi {name}', params: const {'name': 'Ritesh'}),
          'Hi Ritesh',
        );
        provider.updateDictionary({
          'en': {'greet': 'Welcome, {name}!'},
        });
        expect(
          provider.tr('greet', params: const {'name': 'Ritesh'}),
          'Welcome, Ritesh!',
        );
      },
    );

    testWidgets(
      'BhashaProvider restores saved selection and BhashaText updates',
      (tester) async {
        SharedPreferences.setMockInitialValues({'custom_lang_key': 'hi'});

        final provider = BhashaProvider(
          config: BhashaConfig(
            storageKey: 'custom_lang_key',
            dictionary: const {
              'en': {'welcome': 'Hello, {name}!'},
              'hi': {'welcome': 'नमस्ते, {name}!'},
            },
            translator: CallbackTranslatorAdapter((text, _, tl) async {
              return '$text [$tl]';
            }),
          ),
        );

        await tester.pumpWidget(
          BhashaScope(
            provider: provider,
            builder:
                (context, bhasha) => MaterialApp(
                  locale: bhasha.currentLocale,
                  home: Scaffold(
                    appBar: AppBar(
                      actions: const [BhashaBadge(showCode: true)],
                    ),
                    body: const Column(
                      children: [
                        BhashaText('welcome', params: {'name': 'Ritesh'}),
                        BhashaText('Breaking News'),
                      ],
                    ),
                  ),
                ),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.text('नमस्ते, Ritesh!'), findsOneWidget);
        expect(find.text('Breaking News [hi]'), findsOneWidget);
        expect(find.text('हिन्दी (HI)'), findsOneWidget);

        await provider.changeLanguage('en');
        await tester.pumpAndSettle();

        expect(find.text('Hello, Ritesh!'), findsOneWidget);
        expect(find.text('Breaking News'), findsOneWidget);
      },
    );

    testWidgets(
      'BhashaHtmlView applies customStyles, RTL, and dynamic translation',
      (tester) async {
        final provider = BhashaProvider(
          config: BhashaConfig(
            defaultLanguageCode: 'hi',
            persistSelection: false,
            translator: CallbackTranslatorAdapter((text, _, __) async {
              if (text == 'Daily News') return 'दैनिक समाचार';
              return text;
            }),
          ),
        );

        await tester.pumpWidget(
          BhashaScope(
            provider: provider,
            builder:
                (_, __) => MaterialApp(
                  home: Scaffold(
                    body: BhashaHtmlView(
                      html: '<p>Daily News</p>',
                      customStyles: {'p': Style(fontWeight: FontWeight.bold)},
                    ),
                  ),
                ),
          ),
        );

        await tester.pumpAndSettle();
        expect(find.textContaining('दैनिक समाचार'), findsOneWidget);
      },
    );

    testWidgets(
      'BhashaBadge falls back to icon when flag is empty and opens picker',
      (tester) async {
        final provider = BhashaProvider(
          config: const BhashaConfig(
            defaultLanguageCode: 'en',
            persistSelection: false,
            languages: [
              BhashaLanguage(
                code: 'en',
                name: 'English',
                nativeName: 'English',
                flag: '',
              ),
              BhashaLanguage(
                code: 'mr',
                name: 'Marathi',
                nativeName: 'मराठी',
                flag: '🇮🇳',
              ),
            ],
          ),
        );

        await tester.pumpWidget(
          BhashaScope(
            provider: provider,
            builder:
                (_, __) => const MaterialApp(
                  home: Scaffold(body: Center(child: BhashaBadge())),
                ),
          ),
        );

        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.translate_rounded), findsOneWidget);
        expect(find.text('English'), findsOneWidget);

        await tester.tap(find.byType(BhashaBadge));
        await tester.pumpAndSettle();

        expect(find.text('Choose Language'), findsOneWidget);
        await tester.enterText(find.byType(TextField), 'Marathi');
        await tester.pumpAndSettle();

        await tester.tap(find.text('मराठी'));
        await tester.pumpAndSettle();

        expect(provider.currentLanguageCode, 'mr');
        expect(find.text('मराठी'), findsOneWidget);
      },
    );

    testWidgets('BhashaPickerDialog grid renders cleanly without overflow', (
      tester,
    ) async {
      final provider = BhashaProvider(
        config: const BhashaConfig(
          defaultLanguageCode: 'en',
          persistSelection: false,
        ),
      );

      await tester.pumpWidget(
        BhashaScope(
          provider: provider,
          builder:
              (_, __) => MaterialApp(
                home: Builder(
                  builder:
                      (context) => Scaffold(
                        body: Center(
                          child: ElevatedButton(
                            onPressed:
                                () => BhashaPickerDialog.show(
                                  context,
                                  layout: BhashaPickerLayout.grid,
                                ),
                            child: const Text('Open'),
                          ),
                        ),
                      ),
                ),
              ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text('हिन्दी'), findsOneWidget);
      await tester.tap(find.text('हिन्दी'));
      await tester.pumpAndSettle();
      expect(provider.currentLanguageCode, 'hi');
    });
  });
}
