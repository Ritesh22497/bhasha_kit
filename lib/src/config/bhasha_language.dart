import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'bhasha_typography.dart';

/// Represents a configurable language entry supported by `BhashaProvider`.
@immutable
class BhashaLanguage {
  /// ISO 639-1 code (e.g. `'en'`, `'hi'`, `'mr'`, `'ur'`, `'or'`).
  final String code;

  /// Optional ISO 3166-1 country code for [Locale].
  final String? countryCode;

  /// Display name in English (e.g. `'Hindi'`).
  final String name;

  /// Native script name (e.g. `'हिन्दी'`).
  final String nativeName;

  /// Optional emoji flag or symbol shown in pickers/badges.
  final String flag;

  /// True for right-to-left languages such as Urdu or Arabic.
  final bool isRtl;

  /// Whether dynamic API/text conversion is enabled by default for this language.
  final bool defaultConversionEnabled;

  /// Optional custom typography overrides for this specific language.
  final BhashaTypography? typography;

  /// Arbitrary extra metadata (e.g., server language ID, voice code).
  final Map<String, Object?> metadata;

  const BhashaLanguage({
    required this.code,
    this.countryCode,
    required this.name,
    required this.nativeName,
    this.flag = '',
    this.isRtl = false,
    this.defaultConversionEnabled = true,
    this.typography,
    this.metadata = const {},
  });

  /// Flutter [Locale] built from [code] and optional [countryCode].
  Locale get locale => Locale(code, countryCode);

  /// Normalized tag such as `'hi'` or `'en-IN'`.
  String get languageTag =>
      (countryCode != null && countryCode!.isNotEmpty)
          ? '${code.toLowerCase()}-${countryCode!.toUpperCase()}'
          : code.toLowerCase();

  BhashaLanguage copyWith({
    String? code,
    String? countryCode,
    String? name,
    String? nativeName,
    String? flag,
    bool? isRtl,
    bool? defaultConversionEnabled,
    BhashaTypography? typography,
    Map<String, Object?>? metadata,
  }) {
    return BhashaLanguage(
      code: code ?? this.code,
      countryCode: countryCode ?? this.countryCode,
      name: name ?? this.name,
      nativeName: nativeName ?? this.nativeName,
      flag: flag ?? this.flag,
      isRtl: isRtl ?? this.isRtl,
      defaultConversionEnabled:
          defaultConversionEnabled ?? this.defaultConversionEnabled,
      typography: typography ?? this.typography,
      metadata: metadata ?? this.metadata,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is BhashaLanguage &&
        other.code == code &&
        other.countryCode == countryCode &&
        other.name == name &&
        other.nativeName == nativeName &&
        other.flag == flag &&
        other.isRtl == isRtl &&
        other.defaultConversionEnabled == defaultConversionEnabled &&
        other.typography == typography &&
        mapEquals(other.metadata, metadata);
  }

  @override
  int get hashCode => Object.hash(
    code,
    countryCode,
    name,
    nativeName,
    flag,
    isRtl,
    defaultConversionEnabled,
    typography,
    Object.hashAllUnordered(
      metadata.entries.map((e) => Object.hash(e.key, e.value)),
    ),
  );

  @override
  String toString() =>
      'BhashaLanguage(code: $code, name: $name, nativeName: $nativeName, '
      'isRtl: $isRtl, conversion: $defaultConversionEnabled)';

  /// Ready-to-use default set of English + 11 Indian languages (12 total).
  static const List<BhashaLanguage> indianPresets = [
    BhashaLanguage(
      code: 'en',
      name: 'English',
      nativeName: 'English',
      flag: '🇺🇸',
    ),
    BhashaLanguage(
      code: 'hi',
      name: 'Hindi',
      nativeName: 'हिन्दी',
      flag: '🇮🇳',
      typography: BhashaTypography.devanagariDefault,
    ),
    BhashaLanguage(
      code: 'mr',
      name: 'Marathi',
      nativeName: 'मराठी',
      flag: '🇮🇳',
      typography: BhashaTypography.devanagariDefault,
    ),
    BhashaLanguage(
      code: 'ur',
      name: 'Urdu',
      nativeName: 'اردو',
      flag: '🇮🇳',
      isRtl: true,
      typography: BhashaTypography.urduDefault,
    ),
    BhashaLanguage(
      code: 'ta',
      name: 'Tamil',
      nativeName: 'தமிழ்',
      flag: '🇮🇳',
      typography: BhashaTypography.tamilDefault,
    ),
    BhashaLanguage(
      code: 'te',
      name: 'Telugu',
      nativeName: 'తెలుగు',
      flag: '🇮🇳',
      typography: BhashaTypography.teluguDefault,
    ),
    BhashaLanguage(
      code: 'gu',
      name: 'Gujarati',
      nativeName: 'ગુજરાતી',
      flag: '🇮🇳',
      typography: BhashaTypography.gujaratiDefault,
    ),
    BhashaLanguage(
      code: 'bn',
      name: 'Bengali',
      nativeName: 'বাংলা',
      flag: '🇮🇳',
      typography: BhashaTypography.bengaliDefault,
    ),
    BhashaLanguage(
      code: 'pa',
      name: 'Punjabi',
      nativeName: 'ਪੰਜਾਬੀ',
      flag: '🇮🇳',
      typography: BhashaTypography.gurmukhiDefault,
    ),
    BhashaLanguage(
      code: 'kn',
      name: 'Kannada',
      nativeName: 'ಕನ್ನಡ',
      flag: '🇮🇳',
      typography: BhashaTypography.kannadaDefault,
    ),
    BhashaLanguage(
      code: 'ml',
      name: 'Malayalam',
      nativeName: 'മലയാളം',
      flag: '🇮🇳',
      typography: BhashaTypography.malayalamDefault,
    ),
    BhashaLanguage(
      code: 'or',
      name: 'Odia',
      nativeName: 'ଓଡ଼ିଆ',
      flag: '🇮🇳',
      typography: BhashaTypography.odiaDefault,
    ),
  ];

  /// Attempts to find a language matching [code] (either `'hi'` or `'en-IN'` / `'en_IN'`).
  /// Returns `null` when no match exists.
  static BhashaLanguage? tryFindByCode(
    List<BhashaLanguage> languages,
    String code,
  ) {
    if (languages.isEmpty) return null;
    final normalized = code.trim().toLowerCase().replaceAll('_', '-');
    if (normalized.isEmpty) return null;

    // Exact tag match first (e.g. 'en-in')
    for (final lang in languages) {
      if (lang.languageTag.toLowerCase() == normalized) {
        return lang;
      }
    }

    // Exact language code match (e.g. 'hi')
    for (final lang in languages) {
      if (lang.code.toLowerCase() == normalized) {
        return lang;
      }
    }

    // Base language prefix fallback (e.g. 'hi-IN' -> 'hi')
    final dashIndex = normalized.indexOf('-');
    if (dashIndex > 0) {
      final base = normalized.substring(0, dashIndex);
      for (final lang in languages) {
        if (lang.code.toLowerCase() == base) {
          return lang;
        }
      }
    }
    return null;
  }

  /// Finds a matching language by [code], falling back to `languages.first`.
  /// Throws [ArgumentError] if [languages] is empty.
  static BhashaLanguage findByCode(
    List<BhashaLanguage> languages,
    String code,
  ) {
    if (languages.isEmpty) {
      throw ArgumentError.value(
        languages,
        'languages',
        'languages list cannot be empty',
      );
    }
    return tryFindByCode(languages, code) ?? languages.first;
  }
}
