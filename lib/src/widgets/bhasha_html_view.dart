import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:flutter_html_table/flutter_html_table.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/bhasha_typography.dart';
import '../provider/bhasha_provider.dart';
import '../translation/text_sanitizer.dart';

/// Callback for anchor clicks inside [BhashaHtmlView].
typedef BhashaHtmlLinkTapCallback =
    void Function(String? url, Map<String, String> attributes);

/// Callback for image clicks inside [BhashaHtmlView].
typedef BhashaHtmlImageTapCallback =
    void Function(BuildContext context, String imageUrl);

/// Custom builder for inline HTML `<img>` elements.
typedef BhashaHtmlImageBuilder =
    Widget Function(BuildContext context, String imageUrl, VoidCallback? onTap);

/// Custom wrapper builder for HTML `<table>` elements.
typedef BhashaHtmlTableWrapperBuilder =
    Widget Function(BuildContext context, Widget tableChild);

/// Loading placeholder builder shown while HTML is being dynamically translated.
typedef BhashaHtmlLoadingBuilder =
    Widget Function(BuildContext context, String rawHtml);

/// A localized, customizable HTML rendering widget powered by `flutter_html`
/// and `BhashaProvider`.
///
/// Features:
/// - Tag-aware dynamic HTML translation via [BhashaProvider.translateHtml]
/// - Instant hot-cache preview via `getCachedSync(..., isHtml: true)`
/// - Automatic Indic/Devanagari word-spacing, letter-spacing, and line-height
///   tuning via [BhashaTypographyHelper]
/// - Automatic RTL `Directionality` support for RTL languages
/// - Full customization via [customStyles], [imageBuilder],
///   [tableWrapperBuilder], [customExtensions], [onAnchorTap], [onImageTap],
///   and [loadingBuilder]
/// - Built-in full-screen interactive image preview fallback when [onImageTap]
///   is omitted and [enableDefaultImageViewer] is `true`
class BhashaHtmlView extends StatefulWidget {
  /// Raw HTML markup to display and optionally translate.
  final String html;

  /// Base font size in logical pixels.
  final double fontSize;

  /// Base text color. Falls back to `Theme.of(context).textTheme.bodyMedium?.color`.
  final Color? textColor;

  /// Line height multiplier. Falls back to resolved [BhashaTypography.lineHeight] or `1.6`.
  final double? lineHeight;

  /// Paragraph alignment override.
  final TextAlign? textAlign;

  /// Optional per-widget typography override.
  final BhashaTypography? typography;

  /// Whether to translate HTML text segments to the active language.
  final bool translateDynamic;

  /// Whether to sanitize punctuation word-wrap spacing (e.g. Hindi danda `।`).
  final bool sanitizeSpacing;

  /// Whether tapping images opens a built-in full-screen viewer when [onImageTap] is null.
  final bool enableDefaultImageViewer;

  /// Optional CSS-tag style overrides merged on top of default styles.
  final Map<String, Style>? customStyles;

  /// Optional custom handler for tapping links (`<a href="...">`).
  /// When omitted, opens `http`/`https`/`mailto`/`tel`/`sms` URIs externally via `url_launcher`.
  final BhashaHtmlLinkTapCallback? onAnchorTap;

  /// Optional custom handler for tapping inline images.
  final BhashaHtmlImageTapCallback? onImageTap;

  /// Optional custom renderer for `<img>` tags.
  final BhashaHtmlImageBuilder? imageBuilder;

  /// Optional custom scroll/container wrapper around `<table>` tags.
  final BhashaHtmlTableWrapperBuilder? tableWrapperBuilder;

  /// Additional `flutter_html` extensions appended alongside built-in extensions.
  final List<HtmlExtension> customExtensions;

  /// Optional loading widget shown while dynamic HTML translation awaits response.
  final BhashaHtmlLoadingBuilder? loadingBuilder;

  /// Whether HTML rendering should shrink-wrap vertically (useful in lists).
  final bool shrinkWrap;

  /// Creates a customizable localized HTML viewer widget.
  const BhashaHtmlView({
    super.key,
    required this.html,
    this.fontSize = 15,
    this.textColor,
    this.lineHeight,
    this.textAlign,
    this.typography,
    this.translateDynamic = true,
    this.sanitizeSpacing = true,
    this.enableDefaultImageViewer = true,
    this.customStyles,
    this.onAnchorTap,
    this.onImageTap,
    this.imageBuilder,
    this.tableWrapperBuilder,
    this.customExtensions = const [],
    this.loadingBuilder,
    this.shrinkWrap = true,
  });

  @override
  State<BhashaHtmlView> createState() => _BhashaHtmlViewState();
}

class _BhashaHtmlViewState extends State<BhashaHtmlView> {
  static const Set<String> _allowedUrlSchemes = {
    'http',
    'https',
    'mailto',
    'tel',
    'sms',
  };

  Future<String>? _pendingFuture;
  String? _lastKey;

  Future<void> _defaultLaunchUrl(String? url) async {
    if (url == null || url.trim().isEmpty) return;
    final uri = Uri.tryParse(url.trim());
    if (uri == null || !_allowedUrlSchemes.contains(uri.scheme.toLowerCase())) {
      return;
    }
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      debugPrint('BhashaKit URL launch error: $e');
    }
  }

  void _openDefaultImageViewer(BuildContext context, String imageUrl) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _BhashaFullScreenImagePage(imageUrl: imageUrl),
      ),
    );
  }

  Map<String, Style> _buildStyles(
    BuildContext context,
    BhashaProvider provider,
    String htmlSample,
  ) {
    final theme = Theme.of(context);
    final resolvedTextColor =
        widget.textColor ?? theme.textTheme.bodyMedium?.color ?? Colors.black87;

    final resolvedTypography = BhashaTypographyHelper.resolve(
      languageCode: provider.currentLanguageCode,
      override: widget.typography ?? provider.currentTypography,
      sampleText: htmlSample,
    );

    final baseWordSpacing = resolvedTypography?.wordSpacing;
    final baseLetterSpacing = resolvedTypography?.letterSpacing;
    final baseLineHeight =
        widget.lineHeight ?? resolvedTypography?.lineHeight ?? 1.6;
    final baseAlign = widget.textAlign ?? resolvedTypography?.defaultTextAlign;
    final fontFamily = resolvedTypography?.fontFamily;
    final fontFamilyFallback = resolvedTypography?.fontFamilyFallback;

    final bodyStyle = Style(
      fontSize: FontSize(widget.fontSize),
      color: resolvedTextColor,
      lineHeight: LineHeight(baseLineHeight),
      fontFamily: fontFamily,
      fontFamilyFallback: fontFamilyFallback,
      wordSpacing: baseWordSpacing,
      letterSpacing: baseLetterSpacing,
      textAlign: baseAlign,
      margin: Margins.zero,
      padding: HtmlPaddings.zero,
    );

    final defaults = <String, Style>{
      'body': bodyStyle,
      'p': Style(
        fontSize: FontSize(widget.fontSize),
        color: resolvedTextColor,
        lineHeight: LineHeight(baseLineHeight),
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
        wordSpacing: baseWordSpacing,
        letterSpacing: baseLetterSpacing,
        textAlign: baseAlign,
        margin: Margins.only(bottom: 10),
      ),
      'li': Style(
        fontSize: FontSize(widget.fontSize),
        color: resolvedTextColor,
        lineHeight: LineHeight(baseLineHeight),
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
        wordSpacing: baseWordSpacing,
        letterSpacing: baseLetterSpacing,
        margin: Margins.only(bottom: 4),
      ),
      'h1': Style(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
        wordSpacing: baseWordSpacing,
        letterSpacing: baseLetterSpacing,
      ),
      'h2': Style(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
        wordSpacing: baseWordSpacing,
        letterSpacing: baseLetterSpacing,
      ),
      'h3': Style(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
        wordSpacing: baseWordSpacing,
        letterSpacing: baseLetterSpacing,
      ),
      'a': Style(
        color: theme.colorScheme.primary,
        textDecoration: TextDecoration.underline,
      ),
      'blockquote': Style(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
        wordSpacing: baseWordSpacing,
        letterSpacing: baseLetterSpacing,
        border: Border(
          left: BorderSide(color: theme.colorScheme.primary, width: 3),
        ),
        padding: HtmlPaddings.only(left: 12, top: 6, bottom: 6),
        margin: Margins.symmetric(vertical: 8),
        backgroundColor: theme.colorScheme.surfaceContainerHighest.withValues(
          alpha: 0.4,
        ),
      ),
      'table': Style(
        border: Border.all(color: theme.dividerColor),
        margin: Margins.symmetric(vertical: 8),
      ),
      'th': Style(
        padding: HtmlPaddings.all(8),
        backgroundColor: theme.colorScheme.surfaceContainerHighest,
        fontWeight: FontWeight.w600,
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
        wordSpacing: baseWordSpacing,
        border: Border.all(color: theme.dividerColor),
      ),
      'td': Style(
        padding: HtmlPaddings.all(8),
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
        wordSpacing: baseWordSpacing,
        border: Border.all(color: theme.dividerColor),
      ),
    };

    if (widget.customStyles != null) {
      widget.customStyles!.forEach((selector, overrideStyle) {
        final existing = defaults[selector];
        defaults[selector] =
            existing != null ? existing.merge(overrideStyle) : overrideStyle;
      });
    }

    return defaults;
  }

  List<HtmlExtension> _buildExtensions(BuildContext context) {
    final list = <HtmlExtension>[
      const TableHtmlExtension(),
      TagExtension(
        tagsToExtend: {'img'},
        builder: (extensionContext) {
          final src = extensionContext.attributes['src'] ?? '';
          if (src.isEmpty) return const SizedBox.shrink();

          VoidCallback? handleTap;
          if (widget.onImageTap != null) {
            handleTap = () => widget.onImageTap!(context, src);
          } else if (widget.enableDefaultImageViewer) {
            handleTap = () => _openDefaultImageViewer(context, src);
          }

          if (widget.imageBuilder != null) {
            return widget.imageBuilder!(context, src, handleTap);
          }

          return GestureDetector(
            onTap: handleTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.network(
                  src,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            ),
          );
        },
      ),
    ];

    if (widget.tableWrapperBuilder != null) {
      list.add(
        TagWrapExtension(
          tagsToWrap: {'table'},
          builder: (child) => widget.tableWrapperBuilder!(context, child),
        ),
      );
    } else {
      list.add(
        TagWrapExtension(
          tagsToWrap: {'table'},
          builder:
              (child) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: child,
              ),
        ),
      );
    }

    list.addAll(widget.customExtensions);
    return list;
  }

  Widget _renderHtml(
    BuildContext context,
    BhashaProvider provider,
    String htmlData,
  ) {
    final sanitized =
        widget.sanitizeSpacing
            ? BhashaTextSanitizer.sanitizeForLanguage(
              htmlData,
              provider.currentLanguageCode,
            )
            : htmlData;

    final htmlWidget = Html(
      data: sanitized,
      shrinkWrap: widget.shrinkWrap,
      style: _buildStyles(context, provider, sanitized),
      extensions: _buildExtensions(context),
      onLinkTap: (url, attributes, _) {
        if (widget.onAnchorTap != null) {
          widget.onAnchorTap!(url, attributes);
        } else {
          _defaultLaunchUrl(url);
        }
      },
    );

    if (provider.isRtl) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: htmlWidget,
      );
    }
    return htmlWidget;
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<BhashaProvider>(
      builder: (context, provider, _) {
        final langCode = provider.currentLanguageCode;
        if (!widget.translateDynamic ||
            !provider.isConversionEnabledFor(langCode) ||
            widget.html.trim().isEmpty) {
          return _renderHtml(context, provider, widget.html);
        }

        final cached = provider.engine.getCachedSync(
          widget.html,
          langCode,
          isHtml: true,
        );
        if (cached != null) {
          return _renderHtml(context, provider, cached);
        }

        final key = '$langCode::${provider.conversionVersion}::${widget.html}';
        if (_lastKey != key || _pendingFuture == null) {
          _lastKey = key;
          _pendingFuture = provider.translateHtml(
            widget.html,
            targetLanguageCode: langCode,
          );
        }

        return FutureBuilder<String>(
          future: _pendingFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData &&
                widget.loadingBuilder != null) {
              return widget.loadingBuilder!(context, widget.html);
            }
            return _renderHtml(context, provider, snapshot.data ?? widget.html);
          },
        );
      },
    );
  }
}

class _BhashaFullScreenImagePage extends StatelessWidget {
  final String imageUrl;

  const _BhashaFullScreenImagePage({required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Center(
        child: InteractiveViewer(
          minScale: 0.5,
          maxScale: 4.0,
          child: Image.network(
            imageUrl,
            fit: BoxFit.contain,
            loadingBuilder: (context, child, loadingProgress) {
              if (loadingProgress == null) return child;
              return const Center(
                child: CircularProgressIndicator(color: Colors.white),
              );
            },
            errorBuilder:
                (_, __, ___) => const Icon(
                  Icons.broken_image_outlined,
                  color: Colors.white54,
                  size: 48,
                ),
          ),
        ),
      ),
    );
  }
}
