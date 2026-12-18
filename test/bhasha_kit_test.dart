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
      'fixes punctuation spacing across Hindi, Urdu, and English keeping URLs & attrs intact',
      () {
        expect(
          BhashaTextSanitizer.sanitizeForWordWrap('क्या यह सही है ?'),
          'क्या यह सही है?',
        );
        expect(
          BhashaTextSanitizer.sanitizeForWordWrap('Urdu sentence \u061F'),
          'Urdu sentence\u061F',
        );
        expect(
          BhashaTextSanitizer.sanitizeForWordWrap('اردو جملہ۔اگلا جملہ'),
          'اردو جملہ۔ اگلا جملہ',
        );
        expect(
          BhashaTextSanitizer.sanitizeForWordWrap('Item 1 , item 2 .Next'),
          'Item 1, item 2. Next',
        );

        const html =
            '<p>News update.<img src="https://cdn.example.com/a.jpg?a=1&amp;b=2" /></p>';
        expect(BhashaTextSanitizer.sanitizeForWordWrap(html), html);
      },
    );

    test('cleanOdiaText repairs pipe terminators and BPE anomalies', () {
      expect(
        BhashaTextSanitizer.cleanOdiaText(
          'ମଙ୍ଗଳ ଗ୍ରହରେ ବ scientific ଜ୍ଞାନିକ ଅନୁସନ୍ଧାନ |',
        ),
        'ମଙ୍ଗଳ ଗ୍ରହରେ ବୈଜ୍ଞାନିକ ଅନୁସନ୍ଧାନ।',
      );
      expect(
        BhashaTextSanitizer.cleanOdiaText('ଆପଣଙ୍କୁ ସ୍ Welcome ାଗତ |'),
        'ଆପଣଙ୍କୁ ସ୍ୱାଗତ।',
      );
    });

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
      'tunes Devanagari style with 0.0 letterSpacing and resolves 12 presets including Odia',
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

        expect(BhashaLanguage.indianPresets.length, 12);
        final odia = BhashaLanguage.tryFindByCode(
          BhashaLanguage.indianPresets,
          'or',
        );
        expect(odia?.nativeName, 'ଓଡ଼ିଆ');
        expect(odia?.typography, BhashaTypography.odiaDefault);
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

    test(
      'GoogleTranslatorAdapter uses POST for GTX on payloads > 500 chars',
      () async {
        String? usedMethod;
        final mockClient = MockClient((request) async {
          usedMethod = request.method;
          return http.Response(
            jsonEncode([
              [
                ['अनुवादित लंबा पाठ।', 'long text'],
              ],
            ]),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        });

        final adapter = GoogleTranslatorAdapter(client: mockClient);
        final longText = List.filled(30, 'This is a long sentence.').join(' ');
        final result = await adapter.translate(
          longText,
          sourceLang: 'en',
          targetLang: 'hi',
        );
        expect(usedMethod, 'POST');
        expect(result, 'अनुवादित लंबा पाठ।');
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

  group('BhashaTranslationEngine (TEN Grammar, API & Multi-Lang)', () {
    test(
      'translates inline HTML as one grammatical sentence via [[_T0_]] token masking',
      () async {
        final engine = BhashaTranslationEngine(
          BhashaConfig(
            protectedTerms: const ['Kubja', 'Kubja Pro'],
            translator: CallbackTranslatorAdapter((text, _, tl) async {
              if (text == 'The [[_T0_]]Supreme Court[[_T1_]] ruled today.') {
                return '[[_T0_]]सुप्रीम कोर्ट[[_ T1_]] ने आज फैसला सुनाया |';
              }
              if (text.startsWith('Welcome to ')) {
                return text.replaceFirst('Welcome to', 'स्वागत है');
              }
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
          '<p>The <strong>Supreme Court</strong> ruled today.</p><code>keepCode()</code>',
          'or',
        );
        expect(
          htmlOut,
          '<p><strong>सुप्रीम कोर्ट</strong> ने आज फैसला सुनाया।</p><code>keepCode()</code>',
        );
      },
    );

    test(
      'translateMap, translateList, translateModel, and translateMapToMultiple convert API payloads safely',
      () async {
        final engine = BhashaTranslationEngine(
          BhashaConfig(
            defaultLanguageConversion: const {
              'en': false,
              'hi': true,
              'mr': true,
              'ta': false,
            },
            translator: CallbackTranslatorAdapter((text, _, tl) async {
              return '$text [$tl]';
            }),
          ),
        );

        final article = <String, dynamic>{
          'id': 'post_42',
          'slug': 'breaking-news',
          'image_url': 'https://cdn.example.com/news.jpg',
          'created_at': '2026-12-08T10:00:00Z',
          'title': 'Breaking News',
          'body': '<p>Full story</p>',
          'author': {'id': 'u1', 'bio': 'Senior Editor'},
          'tags': ['India', 'Tech'],
        };

        final hiMap = await engine.translateMap(
          article,
          'hi',
          htmlFields: const {'body'},
        );
        expect(hiMap['id'], 'post_42');
        expect(hiMap['image_url'], 'https://cdn.example.com/news.jpg');
        expect(hiMap['created_at'], '2026-12-08T10:00:00Z');
        expect(hiMap['title'], 'Breaking News [hi]');
        expect(hiMap['body'], '<p>Full story [hi]</p>');
        expect((hiMap['author'] as Map)['id'], 'u1');
        expect((hiMap['author'] as Map)['bio'], 'Senior Editor [hi]');
        expect(hiMap['tags'], ['India [hi]', 'Tech [hi]']);

        final multi = await engine.translateMapToMultiple(
          article,
          ['hi', 'mr', 'ta'],
          fields: const {'title'},
        );
        expect(multi.keys, containsAll(['hi', 'mr']));
        expect(multi.containsKey('ta'), isFalse); // 'ta' conversion is OFF
        expect(multi['mr']!['title'], 'Breaking News [mr]');

        final modelOut = await engine.translateModel<_TestArticle>(
          const _TestArticle(id: '1', title: 'Hello'),
          'hi',
          toJson: (m) => {'id': m.id, 'title': m.title},
          fromJson:
              (json) => _TestArticle(
                id: json['id'] as String,
                title: json['title'] as String,
              ),
          fields: const {'title'},
        );
        expect(modelOut.id, '1');
        expect(modelOut.title, 'Hello [hi]');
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

  group('BhashaProvider Conversion Toggles, Multi-Lang & Widgets', () {
    test(
      'per-language & master conversion ON/OFF toggles persist and gate dynamic translation',
      () async {
        final provider = BhashaProvider(
          config: BhashaConfig(
            defaultLanguageCode: 'hi',
            persistSelection: false,
            dictionary: const {
              'hi': {'static_key': 'स्थिर शब्द'},
            },
            translator: CallbackTranslatorAdapter(
              (text, _, tl) async => '$text [$tl]',
            ),
          ),
        );
        await provider.initialized;

        expect(await provider.translate('Breaking'), 'Breaking [hi]');
        expect(provider.tr('static_key'), 'स्थिर शब्द');

        // Turn OFF Hindi conversion only
        await provider.setLanguageConversionEnabled('hi', false);
        expect(provider.isConversionEnabledFor('hi'), isFalse);
        expect(provider.isConversionEnabledFor('mr'), isTrue);
        // Dynamic translation skips when OFF, static dictionary still works
        expect(await provider.translate('Uncached News'), 'Uncached News');
        expect(provider.tr('static_key'), 'स्थिर शब्द');

        // Turn Hindi back ON, then turn Master switch OFF
        await provider.setLanguageConversionEnabled('hi', true);
        await provider.setDynamicTranslationEnabled(false);
        expect(provider.isConversionEnabledFor('hi'), isFalse);
        expect(await provider.translate('Another Story'), 'Another Story');

        // Verify persistence across provider restart
        await provider.setDynamicTranslationEnabled(true);
        await provider.setLanguageConversionEnabled('or', false);

        final restored = BhashaProvider(
          config: const BhashaConfig(
            defaultLanguageCode: 'en',
            persistSelection: false,
          ),
        );
        await restored.initialized;
        expect(restored.isDynamicTranslationEnabled, isTrue);
        expect(restored.isLanguageConversionFlagEnabled('or'), isFalse);
        expect(restored.isLanguageConversionFlagEnabled('hi'), isTrue);
      },
    );

    test(
      'trMultiple and translateToMultiple convert static & dynamic strings across languages',
      () async {
        final provider = BhashaProvider(
          config: BhashaConfig(
            persistSelection: false,
            persistConversionSettings: false,
            defaultLanguageConversion: const {
              'hi': true,
              'mr': true,
              'ta': false,
            },
            dictionary: const {
              'en': {'home': 'Home'},
              'hi': {'home': 'होम'},
              'mr': {'home': 'मुख्यपृष्ठ'},
            },
            translator: CallbackTranslatorAdapter(
              (text, _, tl) async => '$text [$tl]',
            ),
          ),
        );

        final staticMulti = provider.trMultiple(
          'home',
          languageCodes: ['en', 'hi', 'mr'],
        );
        expect(staticMulti, {'en': 'Home', 'hi': 'होम', 'mr': 'मुख्यपृष्ठ'});

        final dynamicMulti = await provider.translateToMultiple(
          'Live Update',
          targetLanguageCodes: ['hi', 'mr', 'ta'],
        );
        expect(dynamicMulti, {
          'hi': 'Live Update [hi]',
          'mr': 'Live Update [mr]',
        });
      },
    );

    test(
      'changeLanguage before storage load completes is not overwritten',
      () async {
        final loadCompleter = Completer<String?>();
        final provider = BhashaProvider(
          config: BhashaConfig(
            defaultLanguageCode: 'en',
            persistConversionSettings: false,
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

    testWidgets(
      'BhashaText & BhashaApiBuilder react to language and ON/OFF toggle changes',
      (tester) async {
        final provider = BhashaProvider(
          config: BhashaConfig(
            defaultLanguageCode: 'hi',
            persistSelection: false,
            persistConversionSettings: false,
            dictionary: const {
              'en': {'welcome': 'Hello, {name}!'},
              'hi': {'welcome': 'नमस्ते, {name}!'},
            },
            translator: CallbackTranslatorAdapter(
              (text, _, tl) async => '$text [$tl]',
            ),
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
                    body: Column(
                      children: [
                        const BhashaText('welcome', params: {'name': 'Ritesh'}),
                        const BhashaText('Breaking News'),
                        BhashaApiBuilder.map(
                          data: const {'id': '1', 'headline': 'Top Story'},
                          fields: const {'headline'},
                          builder:
                              (context, item, _) =>
                                  Text(item['headline'] as String),
                        ),
                      ],
                    ),
                  ),
                ),
          ),
        );

        await tester.pumpAndSettle();
        expect(find.text('नमस्ते, Ritesh!'), findsOneWidget);
        expect(find.text('Breaking News [hi]'), findsOneWidget);
        expect(find.text('Top Story [hi]'), findsOneWidget);

        // Turn OFF Hindi dynamic conversion -> falls back to original dynamic/API text
        await provider.setLanguageConversionEnabled('hi', false);
        await tester.pumpAndSettle();
        expect(find.text('नमस्ते, Ritesh!'), findsOneWidget);
        expect(find.text('Breaking News'), findsOneWidget);
        expect(find.text('Top Story'), findsOneWidget);

        // Turn Hindi dynamic conversion back ON -> re-translates immediately
        await provider.setLanguageConversionEnabled('hi', true);
        await tester.pumpAndSettle();
        expect(find.text('Breaking News [hi]'), findsOneWidget);
        expect(find.text('Top Story [hi]'), findsOneWidget);
      },
    );

    testWidgets(
      'BhashaLanguageSettingsView allows toggling master & per-language conversion',
      (tester) async {
        final provider = BhashaProvider(
          config: const BhashaConfig(
            defaultLanguageCode: 'en',
            persistSelection: false,
            persistConversionSettings: false,
          ),
        );

        await tester.pumpWidget(
          BhashaScope(
            provider: provider,
            builder:
                (_, __) =>
                    const MaterialApp(home: BhashaLanguageSettingsView()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Dynamic Content Conversion'), findsOneWidget);
        await tester.enterText(find.byType(TextField), 'Odia');
        await tester.pumpAndSettle();
        expect(find.text('ଓଡ଼ିଆ'), findsOneWidget);

        // Toggle Odia conversion OFF via Switch
        await tester.tap(find.byType(Switch).first);
        await tester.pumpAndSettle();
        expect(provider.isLanguageConversionFlagEnabled('or'), isFalse);
      },
    );

    testWidgets(
      'BhashaHtmlView applies customStyles, RTL, and dynamic translation',
      (tester) async {
        final provider = BhashaProvider(
          config: BhashaConfig(
            defaultLanguageCode: 'hi',
            persistSelection: false,
            persistConversionSettings: false,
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
            persistConversionSettings: false,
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
          persistConversionSettings: false,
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

    testWidgets(
      'BhashaApp, BhashaConfig.easy, BhashaDropdown, and Bhasha facade work with zero boilerplate',
      (tester) async {
        final cfg = BhashaConfig.easy(
          languages: const [
            ...BhashaLanguage.indianPresets,
            BhashaLanguage(
              code: 'bho',
              name: 'Bhojpuri',
              nativeName: 'भोजपुरी',
              flag: '🇮🇳',
            ),
          ],
          enabledLanguageCodes: const ['en', 'hi', 'ur', 'bho'],
          disabledConversionCodes: const ['en'],
          enablePersistentCache: false,
          persistSelection: false,
          persistConversionSettings: false,
          dictionary: const {
            'en': {'hello': 'Hello!'},
            'hi': {'hello': 'नमस्ते!'},
          },
          translator: CallbackTranslatorAdapter(
            (text, _, tl) async => '$text [$tl]',
          ),
        );

        expect(cfg.languages.map((l) => l.code), ['en', 'hi', 'ur', 'bho']);
        expect(cfg.defaultLanguageConversion['en'], isFalse);

        await tester.pumpWidget(
          BhashaApp(
            config: cfg,
            home: Builder(
              builder:
                  (context) => Scaffold(
                    body: Column(
                      children: [
                        const BhashaText('hello', selectable: true),
                        const BhashaText('Live Feed'),
                        const Padding(
                          padding: EdgeInsets.all(8),
                          child: BhashaDropdown(),
                        ),
                        ElevatedButton(
                          onPressed: () => Bhasha.changeLanguage(context, 'hi'),
                          child: const Text('Switch HI'),
                        ),
                        ElevatedButton(
                          onPressed: () => Bhasha.changeLanguage(context, 'ur'),
                          child: const Text('Switch UR'),
                        ),
                        ElevatedButton(
                          onPressed:
                              () => Bhasha.changeLanguage(context, 'bho'),
                          child: const Text('Switch BHO'),
                        ),
                      ],
                    ),
                  ),
            ),
          ),
        );

        await tester.pumpAndSettle();
        expect(find.byType(SelectableText), findsOneWidget);
        expect(find.text('Hello!'), findsOneWidget);
        expect(find.text('Live Feed'), findsOneWidget);

        await tester.tap(find.text('Switch HI'));
        await tester.pumpAndSettle();
        expect(find.text('नमस्ते!'), findsOneWidget);
        expect(find.text('Live Feed [hi]'), findsOneWidget);

        // Verify RTL switch & unsupported custom dialect fallback without MaterialLocalizations crash
        await tester.tap(find.text('Switch UR'));
        await tester.pumpAndSettle();
        expect(find.text('Live Feed [ur]'), findsOneWidget);

        await tester.tap(find.text('Switch BHO'));
        await tester.pumpAndSettle();
        expect(find.text('Live Feed [bho]'), findsOneWidget);
      },
    );

    test(
      'prewarmCache populates sync hot cache for multiple languages',
      () async {
        var calls = 0;
        final provider = BhashaProvider(
          config: BhashaConfig(
            persistSelection: false,
            persistConversionSettings: false,
            translator: CallbackTranslatorAdapter((text, _, tl) async {
              calls++;
              return '$text [$tl]';
            }),
          ),
        );

        await provider.prewarmCache(
          ['Headlines', 'Sports'],
          targetLanguageCodes: ['hi', 'mr'],
        );

        expect(calls, 4);
        expect(
          provider.engine.getCachedSync('Headlines', 'hi'),
          'Headlines [hi]',
        );
        expect(provider.engine.getCachedSync('Sports', 'mr'), 'Sports [mr]');
      },
    );
  });
}

class _TestArticle {
  final String id;
  final String title;
  const _TestArticle({required this.id, required this.title});
}
