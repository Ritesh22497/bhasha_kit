import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Per-language / per-script typography settings used to keep Indic, RTL, and
/// Latin scripts crisp, readable, and properly spaced.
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
    lineHeight: 1.75,
    defaultTextAlign: TextAlign.start,
    preventNegativeLetterSpacing: true,
  );

  /// Preset tuned for Odia script (`or`).
  static const BhashaTypography odiaDefault = BhashaTypography(
    fontFamilyFallback: [
      'Noto Sans Oriya',
      'Kalinga',
      'Oriya Sangam MN',
      'Roboto',
      'sans-serif',
    ],
    wordSpacing: 2.4,
    letterSpacing: 0.0,
    lineHeight: 1.75,
    defaultTextAlign: TextAlign.start,
    preventNegativeLetterSpacing: true,
  );

  /// Preset tuned for Punjabi Gurmukhi script (`pa`).
  static const BhashaTypography gurmukhiDefault = BhashaTypography(
    fontFamilyFallback: ['Noto Sans Gurmukhi', 'Roboto', 'sans-serif'],
    wordSpacing: 2.4,
    letterSpacing: 0.0,
    lineHeight: 1.75,
    defaultTextAlign: TextAlign.start,
    preventNegativeLetterSpacing: true,
  );

  /// Preset tuned for Urdu/Arabic RTL scripts (`ur`, `ar`, `fa`).
  static const BhashaTypography urduDefault = BhashaTypography(
    fontFamilyFallback: [
      'Noto Nastaliq Urdu',
      'Noto Sans Arabic',
      'Arial',
      'sans-serif',
    ],
    wordSpacing: 1.5,
    letterSpacing: 0.0,
    lineHeight: 1.85,
    defaultTextAlign: TextAlign.right,
    preventNegativeLetterSpacing: true,
  );

  /// Preset tuned for Bengali/Assamese script (`bn`, `as`).
  static const BhashaTypography bengaliDefault = BhashaTypography(
    fontFamilyFallback: ['Noto Sans Bengali', 'Roboto', 'sans-serif'],
    wordSpacing: 1.8,
    letterSpacing: 0.0,
    lineHeight: 1.75,
    defaultTextAlign: TextAlign.start,
    preventNegativeLetterSpacing: true,
  );

  /// Preset tuned for Tamil script (`ta`).
  static const BhashaTypography tamilDefault = BhashaTypography(
    fontFamilyFallback: ['Noto Sans Tamil', 'Roboto', 'sans-serif'],
    wordSpacing: 1.8,
    letterSpacing: 0.0,
    lineHeight: 1.7,
    defaultTextAlign: TextAlign.start,
    preventNegativeLetterSpacing: true,
  );

  /// Preset tuned for Telugu script (`te`).
  static const BhashaTypography teluguDefault = BhashaTypography(
    fontFamilyFallback: ['Noto Sans Telugu', 'Roboto', 'sans-serif'],
    wordSpacing: 1.8,
    letterSpacing: 0.0,
    lineHeight: 1.7,
    defaultTextAlign: TextAlign.start,
    preventNegativeLetterSpacing: true,
  );

  /// Preset tuned for Kannada script (`kn`).
  static const BhashaTypography kannadaDefault = BhashaTypography(
    fontFamilyFallback: ['Noto Sans Kannada', 'Roboto', 'sans-serif'],
    wordSpacing: 1.8,
    letterSpacing: 0.0,
    lineHeight: 1.7,
    defaultTextAlign: TextAlign.start,
    preventNegativeLetterSpacing: true,
  );

  /// Preset tuned for Malayalam script (`ml`).
  static const BhashaTypography malayalamDefault = BhashaTypography(
    fontFamilyFallback: ['Noto Sans Malayalam', 'Roboto', 'sans-serif'],
    wordSpacing: 1.8,
    letterSpacing: 0.0,
    lineHeight: 1.75,
    defaultTextAlign: TextAlign.start,
    preventNegativeLetterSpacing: true,
  );

  /// Preset tuned for Gujarati script (`gu`).
  static const BhashaTypography gujaratiDefault = BhashaTypography(
    fontFamilyFallback: ['Noto Sans Gujarati', 'Roboto', 'sans-serif'],
    wordSpacing: 1.8,
    letterSpacing: 0.0,
    lineHeight: 1.7,
    defaultTextAlign: TextAlign.start,
    preventNegativeLetterSpacing: true,
  );

  /// General fallback preset tuned for other Indic scripts.
  static const BhashaTypography indicDefault = BhashaTypography(
    fontFamilyFallback: ['Roboto', 'sans-serif'],
    wordSpacing: 1.8,
    letterSpacing: 0.0,
    lineHeight: 1.7,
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
  static const Set<String> rtlCodes = {'ur', 'ar', 'fa', 'ps', 'sd'};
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
    'ur',
  };

  static final RegExp _devanagariRegex = RegExp(r'[\u0900-\u097F]');
  static final RegExp _bengaliRegex = RegExp(r'[\u0980-\u09FF]');
  static final RegExp _gurmukhiRegex = RegExp(r'[\u0A00-\u0A7F]');
  static final RegExp _gujaratiRegex = RegExp(r'[\u0A80-\u0AFF]');
  static final RegExp _odiaRegex = RegExp(r'[\u0B00-\u0B7F]');
  static final RegExp _tamilRegex = RegExp(r'[\u0B80-\u0BFF]');
  static final RegExp _teluguRegex = RegExp(r'[\u0C00-\u0C7F]');
  static final RegExp _kannadaRegex = RegExp(r'[\u0C80-\u0CFF]');
  static final RegExp _malayalamRegex = RegExp(r'[\u0D00-\u0D7F]');
  static final RegExp _arabicUrduRegex = RegExp(
    r'[\u0600-\u06FF\u0750-\u077F\uFB50-\uFDFF\uFE70-\uFEFF]',
  );
  static final RegExp _indicRegex = RegExp(r'[\u0900-\u0D7F]');

  static bool isDevanagariCode(String code) =>
      devanagariCodes.contains(code.toLowerCase());

  static bool isIndicCode(String code) =>
      indicCodes.contains(code.toLowerCase());

  static bool isRtlCode(String code) => rtlCodes.contains(code.toLowerCase());

  static bool hasDevanagariScript(String text) =>
      text.isNotEmpty && _devanagariRegex.hasMatch(text);

  static bool hasIndicScript(String text) =>
      text.isNotEmpty && _indicRegex.hasMatch(text);

  static bool hasRtlScript(String text) =>
      text.isNotEmpty && _arabicUrduRegex.hasMatch(text);

  /// Resolves effective typography by checking explicit override first, then
  /// script-matched defaults from [languageCode] or Unicode ranges in [sampleText].
  static BhashaTypography? resolve({
    required String languageCode,
    BhashaTypography? override,
    String sampleText = '',
  }) {
    if (override != null) return override;
    final code = languageCode.toLowerCase();

    if (isDevanagariCode(code)) return BhashaTypography.devanagariDefault;
    if (code == 'or') return BhashaTypography.odiaDefault;
    if (code == 'pa') return BhashaTypography.gurmukhiDefault;
    if (isRtlCode(code)) return BhashaTypography.urduDefault;
    if (code == 'bn' || code == 'as') return BhashaTypography.bengaliDefault;
    if (code == 'ta') return BhashaTypography.tamilDefault;
    if (code == 'te') return BhashaTypography.teluguDefault;
    if (code == 'kn') return BhashaTypography.kannadaDefault;
    if (code == 'ml') return BhashaTypography.malayalamDefault;
    if (code == 'gu') return BhashaTypography.gujaratiDefault;

    if (sampleText.isNotEmpty) {
      if (hasDevanagariScript(sampleText)) {
        return BhashaTypography.devanagariDefault;
      }
      if (_odiaRegex.hasMatch(sampleText)) return BhashaTypography.odiaDefault;
      if (_gurmukhiRegex.hasMatch(sampleText)) {
        return BhashaTypography.gurmukhiDefault;
      }
      if (_arabicUrduRegex.hasMatch(sampleText)) {
        return BhashaTypography.urduDefault;
      }
      if (_bengaliRegex.hasMatch(sampleText)) {
        return BhashaTypography.bengaliDefault;
      }
      if (_tamilRegex.hasMatch(sampleText)) {
        return BhashaTypography.tamilDefault;
      }
      if (_teluguRegex.hasMatch(sampleText)) {
        return BhashaTypography.teluguDefault;
      }
      if (_kannadaRegex.hasMatch(sampleText)) {
        return BhashaTypography.kannadaDefault;
      }
      if (_malayalamRegex.hasMatch(sampleText)) {
        return BhashaTypography.malayalamDefault;
      }
      if (_gujaratiRegex.hasMatch(sampleText)) {
        return BhashaTypography.gujaratiDefault;
      }
    }

    if (isIndicCode(code)) {
      return BhashaTypography.indicDefault;
    }
    return null;
  }

  /// Merges resolved [BhashaTypography] (or [override]) safely onto an arbitrary
  /// [TextStyle], clamping negative letter-spacing and ensuring minimum word-spacing.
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
