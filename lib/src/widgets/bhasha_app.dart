import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../config/bhasha_config.dart';
import '../config/bhasha_language.dart';
import '../provider/bhasha_provider.dart';
import '../provider/bhasha_scope.dart';
import '../translation/translator_adapter.dart';

/// Zero-boilerplate drop-in replacement for `MaterialApp` that sets up
/// `BhashaScope`, persistent caching, `GlobalMaterialLocalizations`, script-aware
/// typography, RTL directionality, and language switching automatically.
///
/// Beginner quick start:
/// ```dart
/// void main() {
///   runApp(const BhashaApp(home: HomeScreen()));
/// }
/// ```
class BhashaApp extends StatelessWidget {
  /// Default Material/Cupertino/Widgets localization delegates supporting all
  /// 12 Indian presets (`en`, `hi`, `mr`, `ur`, `ta`, `te`, `gu`, `bn`, `pa`,
  /// `kn`, `ml`, `or`).
  static const List<LocalizationsDelegate<dynamic>>
  defaultLocalizationsDelegates = GlobalMaterialLocalizations.delegates;

  /// Resolves a [Locale] safely for Flutter's Material/Cupertino delegates,
  /// falling back to `en` for custom dialects not bundled with Flutter SDK
  /// while keeping `BhashaProvider.currentLanguage` untouched.
  static Locale resolveMaterialLocale(
    Locale? locale,
    Iterable<Locale> supportedLocales,
  ) {
    if (locale != null &&
        GlobalMaterialLocalizations.delegate.isSupported(locale) &&
        GlobalCupertinoLocalizations.delegate.isSupported(locale)) {
      return locale;
    }
    if (locale != null) {
      final base = Locale(locale.languageCode);
      if (GlobalMaterialLocalizations.delegate.isSupported(base) &&
          GlobalCupertinoLocalizations.delegate.isSupported(base)) {
        return base;
      }
    }
    for (final candidate in supportedLocales) {
      if (GlobalMaterialLocalizations.delegate.isSupported(candidate) &&
          GlobalCupertinoLocalizations.delegate.isSupported(candidate)) {
        return candidate;
      }
    }
    return const Locale('en');
  }

  /// Optional full configuration (overrides the beginner convenience options below).
  final BhashaConfig? config;

  /// Optional pre-constructed [BhashaProvider] instance.
  final BhashaProvider? provider;

  /// Initial / fallback language code (defaults to `'en'`).
  final String defaultLanguageCode;

  /// Base source language code of your strings/API data (defaults to `'en'`).
  final String sourceLanguageCode;

  /// Full list of supported languages (defaults to 12 [BhashaLanguage.indianPresets]).
  final List<BhashaLanguage> languages;

  /// Optional subset of language codes to expose (e.g., `['en', 'hi', 'mr']`).
  final List<String>? enabledLanguageCodes;

  /// Language codes whose dynamic conversion starts OFF by default.
  final List<String> disabledConversionCodes;

  /// Optional static dictionary: `{ 'hi': { 'home': 'होम' } }`.
  final Map<String, Map<String, String>> dictionary;

  /// Brand names, handles, or terms that should never be translated.
  final List<String> protectedTerms;

  /// Custom translator adapter (defaults to `GoogleTranslatorAdapter`).
  final TranslatorAdapter? translator;

  /// Whether to cache dynamic translations on disk via `SharedPreferences`.
  final bool enablePersistentCache;

  /// Master switch for dynamic translation (defaults to `true`).
  final bool enableDynamicTranslation;

  /// Standard [MaterialApp.title].
  final String title;

  /// Standard [MaterialApp.home].
  final Widget? home;

  /// Standard [MaterialApp.routes].
  final Map<String, WidgetBuilder> routes;

  /// Standard [MaterialApp.initialRoute].
  final String? initialRoute;

  /// Standard [MaterialApp.onGenerateRoute].
  final RouteFactory? onGenerateRoute;

  /// Standard [MaterialApp.navigatorKey].
  final GlobalKey<NavigatorState>? navigatorKey;

  /// Standard [MaterialApp.theme] (automatically tuned for Indic/RTL scripts).
  final ThemeData? theme;

  /// Standard [MaterialApp.darkTheme] (automatically tuned for Indic/RTL scripts).
  final ThemeData? darkTheme;

  /// Standard [MaterialApp.themeMode].
  final ThemeMode? themeMode;

  /// Standard [MaterialApp.debugShowCheckedModeBanner].
  final bool debugShowCheckedModeBanner;

  /// Standard [MaterialApp.localizationsDelegates] (defaults to [defaultLocalizationsDelegates]).
  final Iterable<LocalizationsDelegate<dynamic>>? localizationsDelegates;

  /// Standard [MaterialApp.supportedLocales].
  final Iterable<Locale>? supportedLocales;

  /// Standard [MaterialApp.localeResolutionCallback] (defaults to [resolveMaterialLocale]).
  final LocaleResolutionCallback? localeResolutionCallback;

  /// Optional inner [MaterialApp.builder] hook.
  final TransitionBuilder? builder;

  const BhashaApp({
    super.key,
    this.config,
    this.provider,
    this.defaultLanguageCode = 'en',
    this.sourceLanguageCode = 'en',
    this.languages = BhashaLanguage.indianPresets,
    this.enabledLanguageCodes,
    this.disabledConversionCodes = const [],
    this.dictionary = const {},
    this.protectedTerms = const [],
    this.translator,
    this.enablePersistentCache = true,
    this.enableDynamicTranslation = true,
    this.title = '',
    this.home,
    this.routes = const <String, WidgetBuilder>{},
    this.initialRoute,
    this.onGenerateRoute,
    this.navigatorKey,
    this.theme,
    this.darkTheme,
    this.themeMode,
    this.debugShowCheckedModeBanner = true,
    this.localizationsDelegates,
    this.supportedLocales,
    this.localeResolutionCallback,
    this.builder,
  });

  BhashaConfig _resolveConfig() {
    if (config != null) return config!;
    return BhashaConfig.easy(
      languages: languages,
      enabledLanguageCodes: enabledLanguageCodes,
      defaultLanguageCode: defaultLanguageCode,
      sourceLanguageCode: sourceLanguageCode,
      dictionary: dictionary,
      protectedTerms: protectedTerms,
      translator: translator,
      enablePersistentCache: enablePersistentCache,
      enableDynamicTranslation: enableDynamicTranslation,
      disabledConversionCodes: disabledConversionCodes,
    );
  }

  @override
  Widget build(BuildContext context) {
    return BhashaScope(
      provider: provider,
      config: provider == null ? _resolveConfig() : null,
      builder: (ctx, bhasha) {
        final lightTheme = bhasha.applyTheme(theme ?? ThemeData.light());
        final resolvedDarkTheme =
            darkTheme != null ? bhasha.applyTheme(darkTheme!) : null;
        final resolvedSupportedLocales = (supportedLocales ??
                bhasha.supportedLanguages.map((l) => l.locale))
            .where(
              (l) =>
                  GlobalMaterialLocalizations.delegate.isSupported(l) &&
                  GlobalCupertinoLocalizations.delegate.isSupported(l),
            )
            .toList(growable: false);

        return MaterialApp(
          navigatorKey: navigatorKey,
          debugShowCheckedModeBanner: debugShowCheckedModeBanner,
          title: title,
          locale: bhasha.currentLocale,
          supportedLocales:
              resolvedSupportedLocales.isNotEmpty
                  ? resolvedSupportedLocales
                  : const [Locale('en')],
          localizationsDelegates:
              localizationsDelegates ?? defaultLocalizationsDelegates,
          localeResolutionCallback:
              localeResolutionCallback ?? resolveMaterialLocale,
          theme: lightTheme,
          darkTheme: resolvedDarkTheme,
          themeMode: themeMode,
          home: home,
          routes: routes,
          initialRoute: initialRoute,
          onGenerateRoute: onGenerateRoute,
          builder: (appContext, child) {
            final wrapped = Directionality(
              textDirection: bhasha.textDirection,
              child: child ?? const SizedBox.shrink(),
            );
            return builder != null ? builder!(appContext, wrapped) : wrapped;
          },
        );
      },
    );
  }
}
