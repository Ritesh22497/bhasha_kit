import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/bhasha_language.dart';
import '../provider/bhasha_provider.dart';

/// Layout variants for [BhashaPickerSheet] and [BhashaPickerDialog].
enum BhashaPickerLayout {
  /// Vertical list of language tiles.
  list,

  /// Two-column (or responsive) grid of language cards.
  grid,
}

/// Visual customization style for language pickers in `bhasha_kit`.
class BhashaPickerStyle {
  /// Sheet or dialog surface color.
  final Color? backgroundColor;

  /// Selected item highlight and check icon accent color.
  final Color? accentColor;

  /// Primary text style for native language name.
  final TextStyle? titleStyle;

  /// Secondary text style for English language name / code.
  final TextStyle? subtitleStyle;

  /// Corner radius for sheet/dialog container.
  final BorderRadius? borderRadius;

  /// Border radius for individual language tiles/cards.
  final BorderRadius? itemBorderRadius;

  /// Input decoration override for the search field.
  final InputDecoration? searchDecoration;

  /// Content padding around picker body.
  final EdgeInsetsGeometry padding;

  /// Grid column count when layout is [BhashaPickerLayout.grid].
  final int gridCrossAxisCount;

  /// Fixed main-axis height for grid cards (prevents overflow with large text scaling).
  final double gridItemHeight;

  /// Creates visual styling configuration for language pickers.
  const BhashaPickerStyle({
    this.backgroundColor,
    this.accentColor,
    this.titleStyle,
    this.subtitleStyle,
    this.borderRadius,
    this.itemBorderRadius,
    this.searchDecoration,
    this.padding = const EdgeInsets.fromLTRB(16, 12, 16, 20),
    this.gridCrossAxisCount = 2,
    this.gridItemHeight = 76,
  });
}

/// Builder for fully customizing each language option tile.
typedef BhashaPickerItemBuilder =
    Widget Function(
      BuildContext context,
      BhashaLanguage language,
      bool isSelected,
      VoidCallback onTap,
    );

/// Builder for customizing the picker header above the search bar/list.
typedef BhashaPickerHeaderBuilder =
    Widget Function(BuildContext context, BhashaLanguage currentLanguage);

/// Shared picker body supporting search, list/grid layouts, and custom builders.
class _BhashaPickerContent extends StatefulWidget {
  final BhashaPickerLayout layout;
  final BhashaPickerStyle style;
  final String title;
  final String searchHint;
  final String emptyText;
  final bool showSearch;
  final bool showFlags;
  final bool showLanguageCode;
  final bool closeOnSelect;
  final bool showConversionToggles;
  final bool showMasterToggle;
  final BhashaPickerHeaderBuilder? headerBuilder;
  final BhashaPickerItemBuilder? itemBuilder;
  final WidgetBuilder? emptyBuilder;
  final ValueChanged<BhashaLanguage>? onLanguageSelected;

  const _BhashaPickerContent({
    required this.layout,
    required this.style,
    required this.title,
    required this.searchHint,
    required this.emptyText,
    required this.showSearch,
    required this.showFlags,
    required this.showLanguageCode,
    required this.closeOnSelect,
    this.showConversionToggles = false,
    this.showMasterToggle = false,
    this.headerBuilder,
    this.itemBuilder,
    this.emptyBuilder,
    this.onLanguageSelected,
  });

  @override
  State<_BhashaPickerContent> createState() => _BhashaPickerContentState();
}

class _BhashaPickerContentState extends State<_BhashaPickerContent> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _selectLanguage(
    BuildContext context,
    BhashaProvider provider,
    BhashaLanguage language,
  ) async {
    await provider.changeLanguage(language.code);
    widget.onLanguageSelected?.call(language);
    if (widget.closeOnSelect && context.mounted) {
      Navigator.of(context).pop(language);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = widget.style.accentColor ?? theme.colorScheme.primary;
    final itemRadius =
        widget.style.itemBorderRadius ?? BorderRadius.circular(12);

    return Consumer<BhashaProvider>(
      builder: (context, provider, _) {
        final q = _query.trim().toLowerCase();
        final filtered = provider.supportedLanguages
            .where((lang) {
              if (q.isEmpty) return true;
              return lang.name.toLowerCase().contains(q) ||
                  lang.nativeName.toLowerCase().contains(q) ||
                  lang.code.toLowerCase().contains(q) ||
                  (lang.countryCode?.toLowerCase().contains(q) ?? false);
            })
            .toList(growable: false);

        return Padding(
          padding: widget.style.padding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.headerBuilder != null)
                widget.headerBuilder!(context, provider.currentLanguage)
              else
                Row(
                  children: [
                    Icon(Icons.translate_rounded, color: accent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        widget.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  ],
                ),
              if (widget.showSearch) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _query = value),
                  decoration:
                      widget.style.searchDecoration ??
                      InputDecoration(
                        hintText: widget.searchHint,
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon:
                            _query.isNotEmpty
                                ? IconButton(
                                  icon: const Icon(Icons.clear_rounded),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _query = '');
                                  },
                                )
                                : null,
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: itemRadius),
                      ),
                ),
              ],
              if (widget.showMasterToggle) ...[
                const SizedBox(height: 8),
                SwitchListTile.adaptive(
                  dense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  title: Text(
                    'Dynamic Conversion',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    provider.isDynamicTranslationEnabled
                        ? 'Auto-translating dynamic text & API data'
                        : 'Paused (using static dictionary only)',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.hintColor,
                    ),
                  ),
                  value: provider.isDynamicTranslationEnabled,
                  onChanged:
                      (val) => provider.setDynamicTranslationEnabled(val),
                ),
              ],
              const SizedBox(height: 12),
              Flexible(
                child:
                    filtered.isEmpty
                        ? (widget.emptyBuilder != null
                            ? widget.emptyBuilder!(context)
                            : Padding(
                              padding: const EdgeInsets.symmetric(vertical: 24),
                              child: Center(
                                child: Text(
                                  widget.emptyText,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: theme.hintColor,
                                  ),
                                ),
                              ),
                            ))
                        : widget.layout == BhashaPickerLayout.grid
                        ? GridView.builder(
                          shrinkWrap: true,
                          itemCount: filtered.length,
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: widget.style.gridCrossAxisCount,
                                mainAxisSpacing: 8,
                                crossAxisSpacing: 8,
                                mainAxisExtent: widget.style.gridItemHeight,
                              ),
                          itemBuilder:
                              (context, index) => _buildItem(
                                context,
                                provider,
                                filtered[index],
                                accent,
                                itemRadius,
                              ),
                        )
                        : ListView.separated(
                          shrinkWrap: true,
                          itemCount: filtered.length,
                          separatorBuilder:
                              (_, __) => const SizedBox(height: 6),
                          itemBuilder:
                              (context, index) => _buildItem(
                                context,
                                provider,
                                filtered[index],
                                accent,
                                itemRadius,
                              ),
                        ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildItem(
    BuildContext context,
    BhashaProvider provider,
    BhashaLanguage lang,
    Color accent,
    BorderRadius itemRadius,
  ) {
    final isSelected = lang.code == provider.currentLanguageCode;
    void handleTap() => _selectLanguage(context, provider, lang);

    if (widget.itemBuilder != null) {
      return widget.itemBuilder!(context, lang, isSelected, handleTap);
    }

    final theme = Theme.of(context);
    return Material(
      color:
          isSelected
              ? accent.withValues(alpha: 0.12)
              : theme.colorScheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: itemRadius,
        side: BorderSide(
          color:
              isSelected ? accent : theme.dividerColor.withValues(alpha: 0.5),
          width: isSelected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: itemRadius,
        onTap: handleTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              if (widget.showFlags && lang.flag.isNotEmpty) ...[
                Text(lang.flag, style: const TextStyle(fontSize: 20)),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lang.nativeName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: (widget.style.titleStyle ??
                              theme.textTheme.bodyLarge)
                          ?.copyWith(
                            fontWeight:
                                isSelected ? FontWeight.w700 : FontWeight.w500,
                          ),
                    ),
                    Text(
                      widget.showLanguageCode
                          ? '${lang.name} (${lang.code.toUpperCase()})'
                          : lang.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          widget.style.subtitleStyle ??
                          theme.textTheme.bodySmall?.copyWith(
                            color: theme.hintColor,
                          ),
                    ),
                  ],
                ),
              ),
              if (widget.showConversionToggles &&
                  widget.layout == BhashaPickerLayout.list) ...[
                Switch.adaptive(
                  value: provider.isLanguageConversionFlagEnabled(lang.code),
                  onChanged:
                      provider.isDynamicTranslationEnabled
                          ? (val) => provider.setLanguageConversionEnabled(
                            lang.code,
                            val,
                          )
                          : null,
                ),
              ] else if (isSelected)
                Icon(Icons.check_circle_rounded, color: accent, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

/// Customizable modal bottom-sheet language picker backed by [BhashaProvider].
class BhashaPickerSheet extends StatelessWidget {
  /// Sheet title when [headerBuilder] is not supplied.
  final String title;

  /// Placeholder hint in the search input.
  final String searchHint;

  /// Message displayed when search yields no matching languages.
  final String emptyText;

  /// Layout mode (`list` or `grid`).
  final BhashaPickerLayout layout;

  /// Visual theme overrides for the sheet.
  final BhashaPickerStyle style;

  /// Whether to render the live language filter bar.
  final bool showSearch;

  /// Whether to show language flag/glyph chips.
  final bool showFlags;

  /// Whether to append uppercase ISO code after the English name.
  final bool showLanguageCode;

  /// Whether selecting a language pops the sheet automatically.
  final bool closeOnSelect;

  /// Whether to render per-language conversion ON/OFF switches in list layout.
  final bool showConversionToggles;

  /// Whether to render the global dynamic conversion ON/OFF switch.
  final bool showMasterToggle;

  /// Optional custom header widget builder.
  final BhashaPickerHeaderBuilder? headerBuilder;

  /// Optional custom tile builder.
  final BhashaPickerItemBuilder? itemBuilder;

  /// Optional custom empty-state builder when search matches nothing.
  final WidgetBuilder? emptyBuilder;

  /// Optional callback fired after language change completes.
  final ValueChanged<BhashaLanguage>? onLanguageSelected;

  /// Creates a customizable language picker bottom sheet widget.
  const BhashaPickerSheet({
    super.key,
    this.title = 'Choose Language',
    this.searchHint = 'Search language...',
    this.emptyText = 'No matching languages',
    this.layout = BhashaPickerLayout.list,
    this.style = const BhashaPickerStyle(),
    this.showSearch = true,
    this.showFlags = true,
    this.showLanguageCode = false,
    this.closeOnSelect = true,
    this.showConversionToggles = false,
    this.showMasterToggle = false,
    this.headerBuilder,
    this.itemBuilder,
    this.emptyBuilder,
    this.onLanguageSelected,
  });

  /// Opens [BhashaPickerSheet] as a modal bottom sheet and returns the selected
  /// [BhashaLanguage] if the user picks one.
  static Future<BhashaLanguage?> show(
    BuildContext context, {
    String title = 'Choose Language',
    String searchHint = 'Search language...',
    String emptyText = 'No matching languages',
    BhashaPickerLayout layout = BhashaPickerLayout.list,
    BhashaPickerStyle style = const BhashaPickerStyle(),
    bool showSearch = true,
    bool showFlags = true,
    bool showLanguageCode = false,
    bool closeOnSelect = true,
    bool useRootNavigator = false,
    bool showConversionToggles = false,
    bool showMasterToggle = false,
    BhashaPickerHeaderBuilder? headerBuilder,
    BhashaPickerItemBuilder? itemBuilder,
    WidgetBuilder? emptyBuilder,
    ValueChanged<BhashaLanguage>? onLanguageSelected,
  }) {
    final radius =
        style.borderRadius ??
        const BorderRadius.vertical(top: Radius.circular(20));

    return showModalBottomSheet<BhashaLanguage>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: useRootNavigator,
      backgroundColor: style.backgroundColor,
      shape: RoundedRectangleBorder(borderRadius: radius),
      builder: (sheetContext) {
        final bottomInset = MediaQuery.viewInsetsOf(sheetContext).bottom;
        return Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.78,
              ),
              child: BhashaPickerSheet(
                title: title,
                searchHint: searchHint,
                emptyText: emptyText,
                layout: layout,
                style: style,
                showSearch: showSearch,
                showFlags: showFlags,
                showLanguageCode: showLanguageCode,
                closeOnSelect: closeOnSelect,
                showConversionToggles: showConversionToggles,
                showMasterToggle: showMasterToggle,
                headerBuilder: headerBuilder,
                itemBuilder: itemBuilder,
                emptyBuilder: emptyBuilder,
                onLanguageSelected: onLanguageSelected,
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return _BhashaPickerContent(
      layout: layout,
      style: style,
      title: title,
      searchHint: searchHint,
      emptyText: emptyText,
      showSearch: showSearch,
      showFlags: showFlags,
      showLanguageCode: showLanguageCode,
      closeOnSelect: closeOnSelect,
      showConversionToggles: showConversionToggles,
      showMasterToggle: showMasterToggle,
      headerBuilder: headerBuilder,
      itemBuilder: itemBuilder,
      emptyBuilder: emptyBuilder,
      onLanguageSelected: onLanguageSelected,
    );
  }
}

/// Customizable modal dialog language picker backed by [BhashaProvider].
class BhashaPickerDialog extends StatelessWidget {
  /// Dialog title when [headerBuilder] is not supplied.
  final String title;

  /// Placeholder hint in the search input.
  final String searchHint;

  /// Message displayed when search yields no matching languages.
  final String emptyText;

  /// Layout mode (`list` or `grid`).
  final BhashaPickerLayout layout;

  /// Visual theme overrides for the dialog.
  final BhashaPickerStyle style;

  /// Whether to render the live language filter bar.
  final bool showSearch;

  /// Whether to show language flag/glyph chips.
  final bool showFlags;

  /// Whether to append uppercase ISO code after the English name.
  final bool showLanguageCode;

  /// Whether selecting a language pops the dialog automatically.
  final bool closeOnSelect;

  /// Whether to render per-language conversion ON/OFF switches in list layout.
  final bool showConversionToggles;

  /// Whether to render the global dynamic conversion ON/OFF switch.
  final bool showMasterToggle;

  /// Optional custom header widget builder.
  final BhashaPickerHeaderBuilder? headerBuilder;

  /// Optional custom tile builder.
  final BhashaPickerItemBuilder? itemBuilder;

  /// Optional custom empty-state builder when search matches nothing.
  final WidgetBuilder? emptyBuilder;

  /// Optional callback fired after language change completes.
  final ValueChanged<BhashaLanguage>? onLanguageSelected;

  /// Creates a customizable language picker dialog widget.
  const BhashaPickerDialog({
    super.key,
    this.title = 'Choose Language',
    this.searchHint = 'Search language...',
    this.emptyText = 'No matching languages',
    this.layout = BhashaPickerLayout.list,
    this.style = const BhashaPickerStyle(),
    this.showSearch = true,
    this.showFlags = true,
    this.showLanguageCode = false,
    this.closeOnSelect = true,
    this.showConversionToggles = false,
    this.showMasterToggle = false,
    this.headerBuilder,
    this.itemBuilder,
    this.emptyBuilder,
    this.onLanguageSelected,
  });

  /// Opens [BhashaPickerDialog] as an animated dialog and returns the selected
  /// [BhashaLanguage] if the user picks one.
  static Future<BhashaLanguage?> show(
    BuildContext context, {
    String title = 'Choose Language',
    String searchHint = 'Search language...',
    String emptyText = 'No matching languages',
    BhashaPickerLayout layout = BhashaPickerLayout.list,
    BhashaPickerStyle style = const BhashaPickerStyle(),
    bool showSearch = true,
    bool showFlags = true,
    bool showLanguageCode = false,
    bool closeOnSelect = true,
    bool useRootNavigator = true,
    bool showConversionToggles = false,
    bool showMasterToggle = false,
    BhashaPickerHeaderBuilder? headerBuilder,
    BhashaPickerItemBuilder? itemBuilder,
    WidgetBuilder? emptyBuilder,
    ValueChanged<BhashaLanguage>? onLanguageSelected,
  }) {
    final radius = style.borderRadius ?? BorderRadius.circular(20);

    return showDialog<BhashaLanguage>(
      context: context,
      useRootNavigator: useRootNavigator,
      builder:
          (dialogContext) => Dialog(
            backgroundColor: style.backgroundColor,
            shape: RoundedRectangleBorder(borderRadius: radius),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 440,
                maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.72,
              ),
              child: BhashaPickerDialog(
                title: title,
                searchHint: searchHint,
                emptyText: emptyText,
                layout: layout,
                style: style,
                showSearch: showSearch,
                showFlags: showFlags,
                showLanguageCode: showLanguageCode,
                closeOnSelect: closeOnSelect,
                showConversionToggles: showConversionToggles,
                showMasterToggle: showMasterToggle,
                headerBuilder: headerBuilder,
                itemBuilder: itemBuilder,
                emptyBuilder: emptyBuilder,
                onLanguageSelected: onLanguageSelected,
              ),
            ),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _BhashaPickerContent(
      layout: layout,
      style: style,
      title: title,
      searchHint: searchHint,
      emptyText: emptyText,
      showSearch: showSearch,
      showFlags: showFlags,
      showLanguageCode: showLanguageCode,
      closeOnSelect: closeOnSelect,
      showConversionToggles: showConversionToggles,
      showMasterToggle: showMasterToggle,
      headerBuilder: headerBuilder,
      itemBuilder: itemBuilder,
      emptyBuilder: emptyBuilder,
      onLanguageSelected: onLanguageSelected,
    );
  }
}
