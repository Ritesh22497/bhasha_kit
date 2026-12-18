import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/bhasha_language.dart';
import '../provider/bhasha_provider.dart';

/// Compact Material dropdown language switcher backed by [BhashaProvider].
///
/// Ideal for onboarding screens, forms, or settings headers when a simple
/// inline dropdown is preferred over a modal sheet or dialog.
class BhashaDropdown extends StatelessWidget {
  /// Whether to show language flag emojis inside dropdown items.
  final bool showFlags;

  /// Whether to display [BhashaLanguage.nativeName] instead of English name.
  final bool showNativeName;

  /// Whether to append uppercase ISO code (e.g. `(HI)`).
  final bool showCode;

  /// Optional [InputDecoration] when used inside a form layout.
  final InputDecoration? decoration;

  /// Optional custom text style for selected and menu items.
  final TextStyle? textStyle;

  /// Optional callback invoked after switching language.
  final ValueChanged<BhashaLanguage>? onChanged;

  const BhashaDropdown({
    super.key,
    this.showFlags = true,
    this.showNativeName = true,
    this.showCode = false,
    this.decoration,
    this.textStyle,
    this.onChanged,
  });

  String _label(BhashaLanguage lang) {
    final name = showNativeName ? lang.nativeName : lang.name;
    return showCode ? '$name (${lang.code.toUpperCase()})' : name;
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<BhashaProvider>(
      builder: (context, provider, _) {
        final items = provider.supportedLanguages
            .map(
              (lang) => DropdownMenuItem<String>(
                value: lang.code,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (showFlags && lang.flag.isNotEmpty) ...[
                      Text(lang.flag, style: const TextStyle(fontSize: 18)),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: Text(
                        _label(lang),
                        overflow: TextOverflow.ellipsis,
                        style: textStyle,
                      ),
                    ),
                  ],
                ),
              ),
            )
            .toList(growable: false);

        return DropdownButtonFormField<String>(
          value: provider.currentLanguageCode,
          isExpanded: true,
          decoration:
              decoration ??
              const InputDecoration(
                labelText: 'Language',
                prefixIcon: Icon(Icons.translate_rounded),
                border: OutlineInputBorder(),
                isDense: true,
              ),
          items: items,
          onChanged: (code) async {
            if (code == null) return;
            await provider.changeLanguage(code);
            onChanged?.call(provider.currentLanguage);
          },
        );
      },
    );
  }
}
