import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/bhasha_language.dart';
import '../provider/bhasha_provider.dart';
import 'bhasha_picker.dart';

/// Custom builder for completely replacing [BhashaBadge]'s rendered chip.
typedef BhashaBadgeBuilder =
    Widget Function(
      BuildContext context,
      BhashaLanguage currentLanguage,
      VoidCallback openPicker,
    );

/// Visual styling options for [BhashaBadge].
class BhashaBadgeStyle {
  /// Chip background fill color.
  final Color? backgroundColor;

  /// Border color of the chip.
  final Color? borderColor;

  /// Foreground color for icon and label text.
  final Color? foregroundColor;

  /// Optional custom label text style.
  final TextStyle? textStyle;

  /// Inner padding around badge contents.
  final EdgeInsetsGeometry padding;

  /// Corner radius of the badge chip.
  final BorderRadius borderRadius;

  /// Optional leading icon widget override (shown when flag is hidden or empty).
  final IconData? icon;

  /// Creates styling options for [BhashaBadge].
  const BhashaBadgeStyle({
    this.backgroundColor,
    this.borderColor,
    this.foregroundColor,
    this.textStyle,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    this.borderRadius = const BorderRadius.all(Radius.circular(20)),
    this.icon = Icons.translate_rounded,
  });
}

/// Compact interactive badge displaying the active language and opening a
/// language picker when tapped.
class BhashaBadge extends StatelessWidget {
  /// Whether to show the language flag/script badge when available.
  final bool showFlag;

  /// Whether to show [BhashaLanguage.nativeName] instead of [BhashaLanguage.name].
  final bool showNativeName;

  /// Whether to display the uppercase ISO code (e.g. `HI`, `EN`).
  final bool showCode;

  /// Whether to show a trailing dropdown chevron icon.
  final bool showChevron;

  /// Opens [BhashaPickerDialog] instead of [BhashaPickerSheet] when tapped.
  final bool useDialog;

  /// Whether the opened picker displays per-language conversion ON/OFF toggles.
  final bool showConversionToggles;

  /// Whether the opened picker displays the master dynamic conversion switch.
  final bool showMasterToggle;

  /// Optional tooltip shown on long press / hover.
  final String? tooltip;

  /// Styling options for the default pill chip.
  final BhashaBadgeStyle style;

  /// Optional custom tap callback. Defaults to opening [BhashaPickerSheet.show].
  final VoidCallback? onTap;

  /// Optional full custom widget builder replacing the default pill UI.
  final BhashaBadgeBuilder? builder;

  /// Creates a customizable language status/switcher badge.
  const BhashaBadge({
    super.key,
    this.showFlag = true,
    this.showNativeName = true,
    this.showCode = false,
    this.showChevron = true,
    this.useDialog = false,
    this.showConversionToggles = false,
    this.showMasterToggle = false,
    this.tooltip,
    this.style = const BhashaBadgeStyle(),
    this.onTap,
    this.builder,
  });

  String _formatLabel(BhashaLanguage lang) {
    final name = showNativeName ? lang.nativeName : lang.name;
    if (showCode) return '$name (${lang.code.toUpperCase()})';
    return name;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Consumer<BhashaProvider>(
      builder: (context, provider, _) {
        final lang = provider.currentLanguage;
        final action =
            onTap ??
            () =>
                useDialog
                    ? BhashaPickerDialog.show(
                      context,
                      showConversionToggles: showConversionToggles,
                      showMasterToggle: showMasterToggle,
                    )
                    : BhashaPickerSheet.show(
                      context,
                      showConversionToggles: showConversionToggles,
                      showMasterToggle: showMasterToggle,
                    );

        if (builder != null) {
          return builder!(context, lang, action);
        }

        final fg = style.foregroundColor ?? theme.colorScheme.onSurface;
        final bg =
            style.backgroundColor ?? theme.colorScheme.surfaceContainerHighest;
        final border =
            style.borderColor ?? theme.dividerColor.withValues(alpha: 0.6);

        final chip = Semantics(
          button: true,
          label: 'Change language, current language: ${lang.name}',
          child: Material(
            color: bg,
            shape: RoundedRectangleBorder(
              borderRadius: style.borderRadius,
              side: BorderSide(color: border),
            ),
            child: InkWell(
              borderRadius: style.borderRadius,
              onTap: action,
              child: Padding(
                padding: style.padding,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (showFlag && lang.flag.isNotEmpty) ...[
                      Text(lang.flag, style: const TextStyle(fontSize: 15)),
                      const SizedBox(width: 6),
                    ] else if (style.icon != null) ...[
                      Icon(style.icon, size: 16, color: fg),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      _formatLabel(lang),
                      style: (style.textStyle ?? theme.textTheme.labelLarge)
                          ?.copyWith(color: fg, fontWeight: FontWeight.w600),
                    ),
                    if (showChevron) ...[
                      const SizedBox(width: 2),
                      Icon(Icons.arrow_drop_down_rounded, size: 18, color: fg),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );

        if (tooltip != null && tooltip!.isNotEmpty) {
          return Tooltip(message: tooltip!, child: chip);
        }
        return chip;
      },
    );
  }
}
