import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../provider/bhasha_provider.dart';

/// Builder invoked by [BhashaApiBuilder] with the converted API data and loading state.
typedef BhashaApiWidgetBuilder<T> =
    Widget Function(BuildContext context, T data, bool isTranslating);

/// Custom conversion callback used by [BhashaApiBuilder] for arbitrary model types.
typedef BhashaApiConverter<T> =
    Future<T> Function(
      BhashaProvider provider,
      T sourceData,
      String targetLanguageCode,
    );

/// Reactive widget that converts structured API responses (`Map<String, dynamic>`,
/// `List<Map<String, dynamic>>`, or typed models) whenever the active language or
/// conversion ON/OFF toggles change.
class BhashaApiBuilder<T> extends StatefulWidget {
  /// Raw API payload or model returned by your backend.
  final T data;

  /// Async converter producing the localized/translated version of [data].
  final BhashaApiConverter<T> converter;

  /// Builder receiving the converted [T] (or [data] while translating) and
  /// `isTranslating` status.
  final BhashaApiWidgetBuilder<T> builder;

  /// Optional loading placeholder shown during initial conversion.
  final Widget Function(BuildContext context, T rawData)? loadingBuilder;

  /// Optional cache identity key (useful when [data] is mutated or paginated).
  final Object? cacheKey;

  const BhashaApiBuilder({
    super.key,
    required this.data,
    required this.converter,
    required this.builder,
    this.loadingBuilder,
    this.cacheKey,
  });

  /// Convenience builder for converting a single JSON API `Map<String, dynamic>`.
  static BhashaApiBuilder<Map<String, dynamic>> map({
    Key? key,
    required Map<String, dynamic> data,
    required BhashaApiWidgetBuilder<Map<String, dynamic>> builder,
    Set<String>? fields,
    Set<String>? htmlFields,
    Set<String>? excludeFields,
    bool deep = true,
    bool autoDetectHtml = false,
    Widget Function(BuildContext context, Map<String, dynamic> rawData)?
    loadingBuilder,
    Object? cacheKey,
  }) {
    return BhashaApiBuilder<Map<String, dynamic>>(
      key: key,
      data: data,
      cacheKey: cacheKey ?? data,
      loadingBuilder: loadingBuilder,
      converter:
          (provider, source, langCode) => provider.translateMap(
            source,
            targetLanguageCode: langCode,
            fields: fields,
            htmlFields: htmlFields,
            excludeFields: excludeFields,
            deep: deep,
            autoDetectHtml: autoDetectHtml,
          ),
      builder: builder,
    );
  }

  /// Convenience builder for converting a feed/list of JSON API maps.
  static BhashaApiBuilder<List<Map<String, dynamic>>> list({
    Key? key,
    required List<Map<String, dynamic>> data,
    required BhashaApiWidgetBuilder<List<Map<String, dynamic>>> builder,
    Set<String>? fields,
    Set<String>? htmlFields,
    Set<String>? excludeFields,
    bool deep = true,
    bool autoDetectHtml = false,
    Widget Function(BuildContext context, List<Map<String, dynamic>> rawData)?
    loadingBuilder,
    Object? cacheKey,
  }) {
    return BhashaApiBuilder<List<Map<String, dynamic>>>(
      key: key,
      data: data,
      cacheKey: cacheKey ?? data,
      loadingBuilder: loadingBuilder,
      converter:
          (provider, source, langCode) => provider.translateList(
            source,
            targetLanguageCode: langCode,
            fields: fields,
            htmlFields: htmlFields,
            excludeFields: excludeFields,
            deep: deep,
            autoDetectHtml: autoDetectHtml,
          ),
      builder: builder,
    );
  }

  @override
  State<BhashaApiBuilder<T>> createState() => _BhashaApiBuilderState<T>();
}

class _BhashaApiBuilderState<T> extends State<BhashaApiBuilder<T>> {
  Future<T>? _pendingFuture;
  String? _lastKey;
  T? _lastResolved;

  @override
  Widget build(BuildContext context) {
    return Consumer<BhashaProvider>(
      builder: (context, provider, _) {
        final langCode = provider.currentLanguageCode;
        final identity = widget.cacheKey ?? widget.data;
        final key =
            '$langCode::${provider.conversionVersion}::${identity.hashCode}';

        if (_lastKey != key || _pendingFuture == null) {
          _lastKey = key;
          _pendingFuture = widget
              .converter(provider, widget.data, langCode)
              .then((value) {
                _lastResolved = value;
                return value;
              });
        }

        return FutureBuilder<T>(
          future: _pendingFuture,
          builder: (context, snapshot) {
            final isWaiting =
                snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData;
            if (isWaiting && widget.loadingBuilder != null) {
              return widget.loadingBuilder!(context, widget.data);
            }
            final displayData = snapshot.data ?? _lastResolved ?? widget.data;
            return widget.builder(context, displayData, isWaiting);
          },
        );
      },
    );
  }
}
