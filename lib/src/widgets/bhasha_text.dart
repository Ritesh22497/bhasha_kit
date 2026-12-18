import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/bhasha_typography.dart';
import '../provider/bhasha_provider.dart';
import '../translation/text_sanitizer.dart';
import '../translation/translation_engine.dart';

/// Builder for custom rendering of translated text inside [BhashaText].
typedef BhashaTextBuilder =
    Widget Function(
      BuildContext context,
      String translatedText,
      bool isTranslating,
    );

/// Resolver to customize [TextStyle] based on the active language code.
typedef BhashaStyleResolver =
    TextStyle? Function(
      BuildContext context,
      String languageCode,
      TextStyle? baseStyle,
    );

/// Builder shown while dynamic translation is in progress.
typedef BhashaTextLoadingBuilder =
    Widget Function(BuildContext context, String placeholderText);

/// A localization-aware [Text] widget backed by [BhashaProvider].
///
/// Resolution order:
/// 1. Static dictionary lookup (`provider.config.dictionary` / `tr`)
/// 2. Instant hot-cache hit (`getCachedSync`) to avoid visual flicker
/// 3. Dynamic async translation when [translateDynamic] is `true`
///
/// Supports full customization via [style], [styleResolver], [typography],
/// [loadingBuilder], and [builder].
class BhashaText extends StatefulWidget {
  /// Dictionary key or source string to display and optionally translate.
  final String text;

  /// Optional placeholder substitutions applied as `{key}` -> `value`.
  final Map<String, String>? params;

  /// Base text style before language typography tuning.
  final TextStyle? style;

  /// Optional per-widget typography override.
  final BhashaTypography? typography;

  /// Optional hook to adjust [style] dynamically per language code.
  final BhashaStyleResolver? styleResolver;

  /// Optional custom widget builder replacing the default [Text] output.
  final BhashaTextBuilder? builder;

  /// Optional widget builder displayed while awaiting dynamic translation.
  final BhashaTextLoadingBuilder? loadingBuilder;

  /// Whether to invoke dynamic translation if [text] is absent from the
  /// static dictionary. Defaults to `true`.
  final bool translateDynamic;

  /// Whether to sanitize punctuation word-wrap spacing (e.g. Hindi danda `।`).
  final bool sanitizeSpacing;

  /// Standard [Text.textAlign] override.
  final TextAlign? textAlign;

  /// Standard [Text.maxLines].
  final int? maxLines;

  /// Standard [Text.overflow].
  final TextOverflow? overflow;

  /// Standard [Text.softWrap].
  final bool? softWrap;

  /// Standard [Text.textDirection].
  final TextDirection? textDirection;

  /// Standard [Text.strutStyle].
  final StrutStyle? strutStyle;

  /// Standard [Text.semanticsLabel].
  final String? semanticsLabel;

  /// Standard [Text.textScaler].
  final TextScaler? textScaler;

  /// Standard [Text.locale].
  final Locale? locale;

  /// When `true`, renders a copy-pasteable [SelectableText] instead of [Text].
  final bool selectable;

  /// Creates a customizable localized text widget.
  const BhashaText(
    this.text, {
    super.key,
    this.params,
    this.style,
    this.typography,
    this.styleResolver,
    this.builder,
    this.loadingBuilder,
    this.translateDynamic = true,
    this.sanitizeSpacing = true,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.softWrap,
    this.textDirection,
    this.strutStyle,
    this.semanticsLabel,
    this.textScaler,
    this.locale,
    this.selectable = false,
  });

  @override
  State<BhashaText> createState() => _BhashaTextState();
}

class _BhashaTextState extends State<BhashaText> {
  Future<String>? _pendingFuture;
  String? _lastCacheKey;

  String _applySanitizer(String value, String languageCode) {
    return widget.sanitizeSpacing
        ? BhashaTextSanitizer.sanitizeForLanguage(value, languageCode)
        : value;
  }

  TextStyle? _resolveStyle(
    BuildContext context,
    BhashaProvider provider,
    String sample,
  ) {
    final resolvedBase =
        widget.styleResolver != null
            ? widget.styleResolver!(
              context,
              provider.currentLanguageCode,
              widget.style,
            )
            : widget.style;

    final effectiveTypography = widget.typography ?? provider.currentTypography;
    return BhashaTypographyHelper.tuneTextStyle(
      resolvedBase,
      languageCode: provider.currentLanguageCode,
      override: effectiveTypography,
      sampleText: sample,
      applyLineHeight: true,
    );
  }

  TextDirection? _resolveDirection(BhashaProvider provider) {
    if (widget.textDirection != null) return widget.textDirection;
    return provider.isRtl ? TextDirection.rtl : null;
  }

  Widget _buildContent(
    BuildContext context,
    BhashaProvider provider,
    String value, {
    required bool isTranslating,
  }) {
    final formatted = _applySanitizer(value, provider.currentLanguageCode);

    if (widget.builder != null) {
      return widget.builder!(context, formatted, isTranslating);
    }

    if (isTranslating && widget.loadingBuilder != null) {
      return widget.loadingBuilder!(context, formatted);
    }

    final tunedStyle = _resolveStyle(context, provider, formatted);
    final typography = BhashaTypographyHelper.resolve(
      languageCode: provider.currentLanguageCode,
      override: widget.typography ?? provider.currentTypography,
      sampleText: formatted,
    );

    final effectiveAlign = widget.textAlign ?? typography?.defaultTextAlign;
    final effectiveDirection = _resolveDirection(provider);

    if (widget.selectable) {
      return SelectableText(
        formatted,
        style: tunedStyle,
        textAlign: effectiveAlign,
        maxLines: widget.maxLines,
        textDirection: effectiveDirection,
        strutStyle: widget.strutStyle,
        semanticsLabel: widget.semanticsLabel,
        textScaler: widget.textScaler,
      );
    }

    return Text(
      formatted,
      style: tunedStyle,
      textAlign: effectiveAlign,
      maxLines: widget.maxLines,
      overflow: widget.overflow,
      softWrap: widget.softWrap,
      textDirection: effectiveDirection,
      strutStyle: widget.strutStyle,
      semanticsLabel: widget.semanticsLabel,
      textScaler: widget.textScaler,
      locale: widget.locale ?? provider.currentLocale,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<BhashaProvider>(
      builder: (context, provider, _) {
        final langCode = provider.currentLanguageCode;
        final dictMatch = provider.engine.lookupDictionary(
          widget.text,
          langCode,
          params: widget.params,
        );
        if (dictMatch != null) {
          return _buildContent(
            context,
            provider,
            dictMatch,
            isTranslating: false,
          );
        }

        if (!widget.translateDynamic ||
            !provider.isConversionEnabledFor(langCode) ||
            widget.text.trim().isEmpty) {
          final raw = provider.tr(widget.text, params: widget.params);
          return _buildContent(context, provider, raw, isTranslating: false);
        }

        final cached = provider.engine.getCachedSync(widget.text, langCode);
        if (cached != null) {
          final formatted = BhashaTranslationEngine.applyParams(
            cached,
            widget.params,
          );
          return _buildContent(
            context,
            provider,
            formatted,
            isTranslating: false,
          );
        }

        final cacheKey =
            '$langCode::${provider.conversionVersion}::${widget.text}';
        if (_lastCacheKey != cacheKey || _pendingFuture == null) {
          _lastCacheKey = cacheKey;
          _pendingFuture = provider.translate(
            widget.text,
            targetLanguageCode: langCode,
          );
        }

        return FutureBuilder<String>(
          future: _pendingFuture,
          builder: (context, snapshot) {
            final isWaiting =
                snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData;
            final template = snapshot.data ?? widget.text;
            final display = BhashaTranslationEngine.applyParams(
              template,
              widget.params,
            );
            return _buildContent(
              context,
              provider,
              display,
              isTranslating: isWaiting,
            );
          },
        );
      },
    );
  }
}
