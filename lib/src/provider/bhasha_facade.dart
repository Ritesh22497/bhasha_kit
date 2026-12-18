import 'package:flutter/material.dart';

import '../config/bhasha_language.dart';
import '../widgets/bhasha_picker.dart';
import '../widgets/bhasha_settings_view.dart';
import 'bhasha_provider.dart';

/// Beginner-friendly static facade exposing all common `bhasha_kit` actions
/// via concise one-liners (`Bhasha.changeLanguage`, `Bhasha.openPicker`,
/// `Bhasha.translateMap`, `Bhasha.setConversion`, etc.).
abstract final class Bhasha {
  /// Watches [BhashaProvider] from [context] (rebuilds when language/toggles change).
  static BhashaProvider of(BuildContext context) => context.bhasha;

  /// Reads [BhashaProvider] without listening (safe inside `onPressed` callbacks).
  static BhashaProvider read(BuildContext context) => context.bhashaRead;

  /// Synchronous dictionary lookup with optional `{param}` substitution.
  static String tr(
    BuildContext context,
    String keyOrText, {
    Map<String, String>? params,
  }) => context.bhasha.tr(keyOrText, params: params);

  /// Synchronous pluralized dictionary lookup (`_zero`, `_one`, `_other`).
  static String trPlural(
    BuildContext context,
    String key,
    int count, {
    Map<String, String>? params,
  }) => context.bhasha.trPlural(key, count, params: params);

  /// Synchronous static localization lookup across multiple languages.
  static Map<String, String> trMultiple(
    BuildContext context,
    String keyOrText, {
    List<String>? languageCodes,
    Map<String, String>? params,
  }) => context.bhashaRead.trMultiple(
    keyOrText,
    languageCodes: languageCodes,
    params: params,
  );

  /// Dynamic async text translation into the active (or specified) language.
  static Future<String> translate(
    BuildContext context,
    String text, {
    String? targetLanguageCode,
    Map<String, String>? params,
  }) => context.bhashaRead.translate(
    text,
    targetLanguageCode: targetLanguageCode,
    params: params,
  );

  /// Translates [text] into multiple languages at once.
  static Future<Map<String, String>> translateToMultiple(
    BuildContext context,
    String text, {
    List<String>? targetLanguageCodes,
    Map<String, String>? params,
    bool onlyEnabled = true,
  }) => context.bhashaRead.translateToMultiple(
    text,
    targetLanguageCodes: targetLanguageCodes,
    params: params,
    onlyEnabled: onlyEnabled,
  );

  /// Dynamic async HTML translation keeping tags & sentence grammar intact.
  static Future<String> translateHtml(
    BuildContext context,
    String html, {
    String? targetLanguageCode,
  }) => context.bhashaRead.translateHtml(
    html,
    targetLanguageCode: targetLanguageCode,
  );

  /// Converts an API JSON `Map<String, dynamic>` into the active (or specified) language.
  static Future<Map<String, dynamic>> translateMap(
    BuildContext context,
    Map<String, dynamic> data, {
    String? targetLanguageCode,
    Set<String>? fields,
    Set<String>? htmlFields,
    Set<String>? excludeFields,
    bool deep = true,
    bool autoDetectHtml = false,
  }) => context.bhashaRead.translateMap(
    data,
    targetLanguageCode: targetLanguageCode,
    fields: fields,
    htmlFields: htmlFields,
    excludeFields: excludeFields,
    deep: deep,
    autoDetectHtml: autoDetectHtml,
  );

  /// Converts a list of API JSON maps into the active (or specified) language.
  static Future<List<Map<String, dynamic>>> translateList(
    BuildContext context,
    List<Map<String, dynamic>> items, {
    String? targetLanguageCode,
    Set<String>? fields,
    Set<String>? htmlFields,
    Set<String>? excludeFields,
    bool deep = true,
    bool autoDetectHtml = false,
  }) => context.bhashaRead.translateList(
    items,
    targetLanguageCode: targetLanguageCode,
    fields: fields,
    htmlFields: htmlFields,
    excludeFields: excludeFields,
    deep: deep,
    autoDetectHtml: autoDetectHtml,
  );

  /// Converts an API JSON `Map` into multiple languages simultaneously.
  static Future<Map<String, Map<String, dynamic>>> translateMapToMultiple(
    BuildContext context,
    Map<String, dynamic> data, {
    List<String>? targetLanguageCodes,
    Set<String>? fields,
    Set<String>? htmlFields,
    Set<String>? excludeFields,
    bool deep = true,
    bool autoDetectHtml = false,
    bool onlyEnabled = true,
  }) => context.bhashaRead.translateMapToMultiple(
    data,
    targetLanguageCodes: targetLanguageCodes,
    fields: fields,
    htmlFields: htmlFields,
    excludeFields: excludeFields,
    deep: deep,
    autoDetectHtml: autoDetectHtml,
    onlyEnabled: onlyEnabled,
  );

  /// Pre-warms the translation cache for [texts] in the background.
  static Future<void> prewarmCache(
    BuildContext context,
    List<String> texts, {
    List<String>? targetLanguageCodes,
    bool isHtml = false,
  }) => context.bhashaRead.prewarmCache(
    texts,
    targetLanguageCodes: targetLanguageCodes,
    isHtml: isHtml,
  );

  /// Switches the active app language by ISO code (e.g., `'hi'`, `'mr'`, `'or'`).
  static Future<void> changeLanguage(BuildContext context, String code) =>
      context.bhashaRead.changeLanguage(code);

  /// Turns master dynamic conversion ON or OFF globally.
  static Future<void> setDynamicConversion(
    BuildContext context,
    bool enabled,
  ) => context.bhashaRead.setDynamicTranslationEnabled(enabled);

  /// Turns dynamic conversion ON or OFF for a specific language code.
  static Future<void> setConversion(
    BuildContext context,
    String languageCode,
    bool enabled,
  ) => context.bhashaRead.setLanguageConversionEnabled(languageCode, enabled);

  /// Toggles dynamic conversion ON/OFF for [languageCode] and returns the new value.
  static Future<bool> toggleConversion(
    BuildContext context,
    String languageCode,
  ) => context.bhashaRead.toggleLanguageConversion(languageCode);

  /// Opens the modal bottom-sheet language picker.
  static Future<BhashaLanguage?> openPicker(
    BuildContext context, {
    BhashaPickerLayout layout = BhashaPickerLayout.list,
    bool showLanguageCode = true,
    bool showConversionToggles = false,
    bool showMasterToggle = false,
  }) => BhashaPickerSheet.show(
    context,
    layout: layout,
    showLanguageCode: showLanguageCode,
    showConversionToggles: showConversionToggles,
    showMasterToggle: showMasterToggle,
  );

  /// Opens the modal dialog language picker.
  static Future<BhashaLanguage?> openDialogPicker(
    BuildContext context, {
    BhashaPickerLayout layout = BhashaPickerLayout.grid,
    bool showLanguageCode = true,
    bool showConversionToggles = false,
    bool showMasterToggle = false,
  }) => BhashaPickerDialog.show(
    context,
    layout: layout,
    showLanguageCode: showLanguageCode,
    showConversionToggles: showConversionToggles,
    showMasterToggle: showMasterToggle,
  );

  /// Pushes the built-in [BhashaLanguageSettingsView] page.
  static Future<void> openSettings(
    BuildContext context, {
    String title = 'Language & Translation',
    bool showMasterToggle = true,
    bool showConversionToggles = true,
  }) => Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder:
          (_) => BhashaLanguageSettingsView(
            title: title,
            showMasterToggle: showMasterToggle,
            showConversionToggles: showConversionToggles,
          ),
    ),
  );
}

/// Beginner-friendly `BuildContext` shortcuts for navigation, conversion,
/// and language switching without importing `provider` directly.
extension BhashaQuickContextX on BuildContext {
  /// Switches the active language cleanly from callbacks.
  Future<void> changeLanguage(String code) => bhashaRead.changeLanguage(code);

  /// Translates [text] dynamically using the active language.
  Future<String> translateText(
    String text, {
    String? targetLanguageCode,
    Map<String, String>? params,
  }) => bhashaRead.translate(
    text,
    targetLanguageCode: targetLanguageCode,
    params: params,
  );

  /// Translates a JSON API map using the active language.
  Future<Map<String, dynamic>> translateMap(
    Map<String, dynamic> data, {
    String? targetLanguageCode,
    Set<String>? fields,
    Set<String>? htmlFields,
    Set<String>? excludeFields,
  }) => bhashaRead.translateMap(
    data,
    targetLanguageCode: targetLanguageCode,
    fields: fields,
    htmlFields: htmlFields,
    excludeFields: excludeFields,
  );

  /// Opens [BhashaPickerSheet] directly from any `BuildContext`.
  Future<BhashaLanguage?> openLanguagePicker({
    bool showConversionToggles = false,
    bool showMasterToggle = false,
  }) => Bhasha.openPicker(
    this,
    showConversionToggles: showConversionToggles,
    showMasterToggle: showMasterToggle,
  );

  /// Opens [BhashaLanguageSettingsView] directly from any `BuildContext`.
  Future<void> openLanguageSettings() => Bhasha.openSettings(this);
}
