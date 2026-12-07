import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Per-language / per-script typography settings used to keep Indic and Latin
/// scripts crisp, readable, and properly spaced.
@immutable
class BhashaTypography {
  /// Optional custom font family name (e.g., from bundled assets or `google_fonts`).
  final String? fontFamily;

  /// Fallback font list applied when the primary font misses script glyphs.
  final List<String>? fontFamilyFallback;

  /// Extra gap between words; essential for Devanagari/Indic *shirorekha* clarity.
  final double? wordSpacing;

  /// Minimum safe letter spacing; negative values are clamped when Indic script is active.
  final double? letterSpacing;

  /// Line height multiplier applied in body text and HTML views.
  final double? lineHeight;

  /// Default paragraph alignment for this language (e.g., `TextAlign.start` for Indic).
  final TextAlign? defaultTextAlign;

  /// If true, negative `letterSpacing` on incoming widget styles is clamped to >= 0.
  final bool preventNegativeLetterSpacing;

  const BhashaTypography({
    this.fontFamily,
    this.fontFamilyFallback,
    this.wordSpacing,
    this.letterSpacing,
    this.lineHeight,
    this.defaultTextAlign,
    this.preventNegativeLetterSpacing = true,
  });

  /// Preset tuned for Devanagari scripts (Hindi, Marathi, Sanskrit, Nepali).
  /// Keeps `letterSpacing` at `0.0` so the connecting *shirorekha* bar stays intact.
  static const BhashaTypography devanagariDefault = BhashaTypography(
    fontFamilyFallback: [
      'Noto Sans Devanagari',
      'Kohinoor Devanagari',
      'Roboto',
      'sans-serif',
    ],
    wordSpacing: 2.4,
    letterSpacing: 0.0,
    lineHeight: 1.7,
    defaultTextAlign: TextAlign.start,
    preventNegativeLetterSpacing: true,
  );

  /// Preset tuned for non-Devanagari Indic scripts (Tamil, Telugu, Gujarati, Bengali, etc.).
  static const BhashaTypography indicDefault = BhashaTypography(
    fontFamilyFallback: ['Roboto', 'sans-serif'],
    wordSpacing: 1.6,
    letterSpacing: 0.0,
    lineHeight: 1.65,
    defaultTextAlign: TextAlign.start,
    preventNegativeLetterSpacing: true,
  );

  BhashaTypography copyWith({
    String? fontFamily,
    List<String>? fontFamilyFallback,
    double? wordSpacing,
    double? letterSpacing,
    double? lineHeight,
    TextAlign? defaultTextAlign,
    bool? preventNegativeLetterSpacing,
  }) {
    return BhashaTypography(
      fontFamily: fontFamily ?? this.fontFamily,
      fontFamilyFallback: fontFamilyFallback ?? this.fontFamilyFallback,
      wordSpacing: wordSpacing ?? this.wordSpacing,
      letterSpacing: letterSpacing ?? this.letterSpacing,
      lineHeight: lineHeight ?? this.lineHeight,
      defaultTextAlign: defaultTextAlign ?? this.defaultTextAlign,
      preventNegativeLetterSpacing:
          preventNegativeLetterSpacing ?? this.preventNegativeLetterSpacing,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is BhashaTypography &&
        other.fontFamily == fontFamily &&
        listEquals(other.fontFamilyFallback, fontFamilyFallback) &&
        other.wordSpacing == wordSpacing &&
        other.letterSpacing == letterSpacing &&
        other.lineHeight == lineHeight &&
        other.defaultTextAlign == defaultTextAlign &&
        other.preventNegativeLetterSpacing == preventNegativeLetterSpacing;
  }

  @override
  int get hashCode => Object.hash(
        fontFamily,
        fontFamilyFallback == null ? null : Object.hashAll(fontFamilyFallback!),
        wordSpacing,
        letterSpacing,
        lineHeight,
        defaultTextAlign,
        preventNegativeLetterSpacing,
      );

  @override
  String toString() =>
      'BhashaTypography(fontFamily: $fontFamily, wordSpacing: $wordSpacing, '
      'letterSpacing: $letterSpacing, lineHeight: $lineHeight)';
}

/// Utilities to resolve script-specific typography and apply it cleanly across
/// widgets and Material `ThemeData`.
class BhashaTypographyHelper {
  static const Set<String> devanagariCodes = {
    'hi',
    'mr',
    'ne',
    'sa',
    'kok',
    'mai',
    'bho',
    'doi',
  };
  static const Set<String> indicCodes = {
    'hi',
    'mr',
    'ne',
    'sa',
    'kok',
    'mai',
    'bho',
    'doi',
    'ta',
    'ml',
    'kn',
    'te',
    'gu',
    'bn',
    'pa',
    'or',
    'as',
  };

  static final RegExp _devanagariRegex = RegExp(r'[\u0900-\u097F]');
  static final RegExp _indicRegex = RegExp(r'[\u0900-\u0D7F]');

  static bool isDevanagariCode(String code) =>
      devanagariCodes.contains(code.toLowerCase());

  static bool isIndicCode(String code) =>
      indicCodes.contains(code.toLowerCase());

  static bool hasDevanagariScript(String text) =>
      text.isNotEmpty && _devanagariRegex.hasMatch(text);

  static bool hasIndicScript(String text) =>
      text.isNotEmpty && _indicRegex.hasMatch(text);

  /// Resolves effective typography by checking explicit override first, then
  /// Devanagari / Indic script defaults.
  static BhashaTypography? resolve({
    required String languageCode,
    BhashaTypography? override,
    String sampleText = '',
  }) {
    if (override != null) return override;
    if (isDevanagariCode(languageCode) || hasDevanagariScript(sampleText)) {
      return BhashaTypography.devanagariDefault;
    }
    if (isIndicCode(languageCode) || hasIndicScript(sampleText)) {
      return BhashaTypography.indicDefault;
    }
    return null;
  }

  /// Merges [typography] safely onto an arbitrary [TextStyle], clamping negative
  /// letter-spacing and ensuring minimum word-spacing when configured.
  static TextStyle? tuneTextStyle(
    TextStyle? style, {
    required String languageCode,
    BhashaTypography? override,
    String sampleText = '',
    bool applyLineHeight = false,
  }) {
    final effective = resolve(
      languageCode: languageCode,
      override: override,
      sampleText: sampleText,
    );
    if (effective == null) return style;

    final base = style ?? const TextStyle();
    final double? wordSpacing =
        effective.wordSpacing == null
            ? base.wordSpacing
            : ((base.wordSpacing == null ||
                    base.wordSpacing! < effective.wordSpacing!)
                ? effective.wordSpacing!
                : base.wordSpacing!);

    final double? letterSpacing =
        (effective.preventNegativeLetterSpacing &&
                (base.letterSpacing == null || base.letterSpacing! < 0))
            ? ((effective.letterSpacing != null &&
                    effective.letterSpacing! >= 0)
                ? effective.letterSpacing!
                : 0.0)
            : (base.letterSpacing ?? effective.letterSpacing);

    final double? height =
        applyLineHeight ? (base.height ?? effective.lineHeight) : base.height;

    return base.copyWith(
      fontFamily: effective.fontFamily ?? base.fontFamily,
      fontFamilyFallback:
          effective.fontFamilyFallback ?? base.fontFamilyFallback,
      wordSpacing: wordSpacing,
      letterSpacing: letterSpacing,
      height: height,
    );
  }

  /// Applies active language typography across a Material [TextTheme].
  static TextTheme applyToTextTheme(
    TextTheme base, {
    required String languageCode,
    BhashaTypography? override,
  }) {
    TextStyle? tune(TextStyle? s, {bool withLineHeight = false}) =>
        s == null
            ? null
            : tuneTextStyle(
              s,
              languageCode: languageCode,
              override: override,
              applyLineHeight: withLineHeight,
            );

    return base.copyWith(
      displayLarge: tune(base.displayLarge),
      displayMedium: tune(base.displayMedium),
      displaySmall: tune(base.displaySmall),
      headlineLarge: tune(base.headlineLarge),
      headlineMedium: tune(base.headlineMedium),
      headlineSmall: tune(base.headlineSmall),
      titleLarge: tune(base.titleLarge),
      titleMedium: tune(base.titleMedium),
      titleSmall: tune(base.titleSmall),
      bodyLarge: tune(base.bodyLarge, withLineHeight: true),
      bodyMedium: tune(base.bodyMedium, withLineHeight: true),
      bodySmall: tune(base.bodySmall, withLineHeight: true),
      labelLarge: tune(base.labelLarge),
      labelMedium: tune(base.labelMedium),
      labelSmall: tune(base.labelSmall),
    );
  }

  /// Applies active language typography to an entire [ThemeData].
  static ThemeData applyToTheme(
    ThemeData theme, {
    required String languageCode,
    BhashaTypography? override,
  }) {
    final tunedTextTheme = applyToTextTheme(
      theme.textTheme,
      languageCode: languageCode,
      override: override,
    );
    final tunedPrimaryTextTheme = applyToTextTheme(
      theme.primaryTextTheme,
      languageCode: languageCode,
      override: override,
    );
    return theme.copyWith(
      textTheme: tunedTextTheme,
      primaryTextTheme: tunedPrimaryTextTheme,
      appBarTheme: theme.appBarTheme.copyWith(
        titleTextStyle: tuneTextStyle(
          theme.appBarTheme.titleTextStyle,
          languageCode: languageCode,
          override: override,
        ),
      ),
    );
  }
}
