import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/bhasha_language.dart';
import '../provider/bhasha_provider.dart';
import 'bhasha_picker.dart';

/// Builder for customizing rows inside [BhashaLanguageSettingsView].
typedef BhashaSettingsItemBuilder =
    Widget Function(
      BuildContext context,
      BhashaLanguage language,
      bool isSelected,
      bool isConversionEnabled,
      VoidCallback onSelect,
      ValueChanged<bool> onToggleConversion,
    );

/// Full-featured, TEN-inspired Language & Conversion Control view with:
/// - Live search across English name, native script name, and ISO code
/// - Active language summary card
/// - Master "Dynamic Conversion" ON/OFF switch
/// - Per-language selection + individual Conversion ON/OFF toggle switches
class BhashaLanguageSettingsView extends StatefulWidget {
  /// Optional screen title when [showAppBar] is `true`.
  final String title;

  /// Whether to wrap the body in a [Scaffold] with an [AppBar].
  final bool showAppBar;

  /// Placeholder hint in the search input.
  final String searchHint;

  /// Whether to render the live language filter bar.
  final bool showSearch;

  /// Whether to show the active language summary card above the list.
  final bool showActiveCard;

  /// Whether to show the master dynamic conversion ON/OFF switch card.
  final bool showMasterToggle;

  /// Whether to show an individual ON/OFF switch on each language tile.
  final bool showConversionToggles;

  /// Whether to show flag emojis.
  final bool showFlags;

  /// Whether to append uppercase ISO code after the English name.
  final bool showLanguageCode;

  /// Label for the master dynamic conversion switch.
  final String masterToggleTitle;

  /// Subtitle for the master dynamic conversion switch.
  final String masterToggleSubtitle;

  /// Visual style overrides shared with `BhashaPickerSheet`.
  final BhashaPickerStyle style;

  /// Optional callback invoked after switching active language.
  final ValueChanged<BhashaLanguage>? onLanguageChanged;

  /// Optional custom row builder replacing the default language tile.
  final BhashaSettingsItemBuilder? itemBuilder;

  const BhashaLanguageSettingsView({
    super.key,
    this.title = 'Language & Translation',
    this.showAppBar = true,
    this.searchHint = 'Search language...',
    this.showSearch = true,
    this.showActiveCard = true,
    this.showMasterToggle = true,
    this.showConversionToggles = true,
    this.showFlags = true,
    this.showLanguageCode = true,
    this.masterToggleTitle = 'Dynamic Content Conversion',
    this.masterToggleSubtitle =
        'Automatically convert API feeds, articles, and HTML',
    this.style = const BhashaPickerStyle(),
    this.onLanguageChanged,
    this.itemBuilder,
  });

  @override
  State<BhashaLanguageSettingsView> createState() =>
      _BhashaLanguageSettingsViewState();
}

class _BhashaLanguageSettingsViewState
    extends State<BhashaLanguageSettingsView> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _selectLanguage(
    BhashaProvider provider,
    BhashaLanguage lang,
  ) async {
    await provider.changeLanguage(lang.code);
    widget.onLanguageChanged?.call(lang);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = widget.style.accentColor ?? theme.colorScheme.primary;
    final itemRadius =
        widget.style.itemBorderRadius ?? BorderRadius.circular(14);

    final body = Consumer<BhashaProvider>(
      builder: (context, provider, _) {
        final current = provider.currentLanguage;
        final q = _query.trim().toLowerCase();
        final filtered = provider.supportedLanguages
            .where((lang) {
              if (q.isEmpty) return true;
              return lang.name.toLowerCase().contains(q) ||
                  lang.nativeName.toLowerCase().contains(q) ||
                  lang.code.toLowerCase().contains(q);
            })
            .toList(growable: false);

        return Column(
          children: [
            if (widget.showSearch)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                child: TextField(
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
              ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                children: [
                  if (widget.showActiveCard && q.isEmpty) ...[
                    _ActiveLanguageCard(
                      language: current,
                      conversionEnabled: provider.isConversionEnabledFor(
                        current.code,
                      ),
                      accent: accent,
                      radius: itemRadius,
                      showFlag: widget.showFlags,
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (widget.showMasterToggle && q.isEmpty) ...[
                    Material(
                      color: theme.colorScheme.surfaceContainerLowest,
                      shape: RoundedRectangleBorder(
                        borderRadius: itemRadius,
                        side: BorderSide(
                          color: theme.dividerColor.withValues(alpha: 0.5),
                        ),
                      ),
                      child: SwitchListTile.adaptive(
                        shape: RoundedRectangleBorder(borderRadius: itemRadius),
                        secondary: Icon(
                          Icons.auto_awesome_rounded,
                          color: accent,
                        ),
                        title: Text(
                          widget.masterToggleTitle,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          widget.masterToggleSubtitle,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.hintColor,
                          ),
                        ),
                        value: provider.isDynamicTranslationEnabled,
                        onChanged:
                            (value) =>
                                provider.setDynamicTranslationEnabled(value),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (filtered.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 32),
                      child: Center(
                        child: Text(
                          'No matching languages',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.hintColor,
                          ),
                        ),
                      ),
                    )
                  else
                    for (var i = 0; i < filtered.length; i++) ...[
                      if (i > 0) const SizedBox(height: 8),
                      _buildLanguageTile(
                        context,
                        provider,
                        filtered[i],
                        accent,
                        itemRadius,
                      ),
                    ],
                ],
              ),
            ),
          ],
        );
      },
    );

    if (!widget.showAppBar) return body;

    return Scaffold(
      backgroundColor: widget.style.backgroundColor,
      appBar: AppBar(title: Text(widget.title)),
      body: body,
    );
  }

  Widget _buildLanguageTile(
    BuildContext context,
    BhashaProvider provider,
    BhashaLanguage lang,
    Color accent,
    BorderRadius itemRadius,
  ) {
    final isSelected = lang.code == provider.currentLanguageCode;
    final flagEnabled = provider.isLanguageConversionFlagEnabled(lang.code);
    final masterEnabled = provider.isDynamicTranslationEnabled;

    if (widget.itemBuilder != null) {
      return widget.itemBuilder!(
        context,
        lang,
        isSelected,
        masterEnabled && flagEnabled,
        () => _selectLanguage(provider, lang),
        (val) => provider.setLanguageConversionEnabled(lang.code, val),
      );
    }

    final theme = Theme.of(context);
    return Material(
      color:
          isSelected
              ? accent.withValues(alpha: 0.1)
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
        onTap: () => _selectLanguage(provider, lang),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              if (widget.showFlags && lang.flag.isNotEmpty) ...[
                Text(lang.flag, style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            lang.nativeName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: (widget.style.titleStyle ??
                                    theme.textTheme.bodyLarge)
                                ?.copyWith(
                                  fontWeight:
                                      isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                ),
                          ),
                        ),
                        if (isSelected) ...[
                          const SizedBox(width: 6),
                          Icon(
                            Icons.check_circle_rounded,
                            color: accent,
                            size: 16,
                          ),
                        ],
                      ],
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
              if (widget.showConversionToggles)
                Semantics(
                  label: 'Toggle dynamic conversion for ${lang.name}',
                  child: Switch.adaptive(
                    value: flagEnabled,
                    onChanged:
                        masterEnabled
                            ? (val) => provider.setLanguageConversionEnabled(
                              lang.code,
                              val,
                            )
                            : null,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActiveLanguageCard extends StatelessWidget {
  final BhashaLanguage language;
  final bool conversionEnabled;
  final Color accent;
  final BorderRadius radius;
  final bool showFlag;

  const _ActiveLanguageCard({
    required this.language,
    required this.conversionEnabled,
    required this.accent,
    required this.radius,
    required this.showFlag,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: radius,
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          if (showFlag && language.flag.isNotEmpty) ...[
            CircleAvatar(
              radius: 22,
              backgroundColor: theme.colorScheme.surface,
              child: Text(language.flag, style: const TextStyle(fontSize: 22)),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      language.nativeName,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'Active',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${language.name} • Conversion ${conversionEnabled ? 'ON' : 'OFF'}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.hintColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
