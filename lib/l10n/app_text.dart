import 'package:flutter/material.dart' as material;
import 'package:flutter/widgets.dart' hide Text;

import 'app_translations.dart';

/// Drop-in replacement for Flutter's `Text` that translates the French source
/// string at render time (see `app_translations.dart`).
///
/// UI files import it explicitly:
/// ```dart
/// import 'package:flutter/material.dart' hide Text;
/// import '../l10n/app_text.dart';
/// ```
/// so every `Text('…')` in the app goes through the active locale, including
/// const widgets. Set `localize: false` for data that must never be mapped
/// (proper nouns, language names).
class Text extends StatelessWidget {
  const Text(
    this.data, {
    super.key,
    this.style,
    this.strutStyle,
    this.textAlign,
    this.textDirection,
    this.locale,
    this.softWrap,
    this.overflow,
    this.textScaler,
    this.maxLines,
    this.semanticsLabel,
    this.textWidthBasis,
    this.textHeightBehavior,
    this.selectionColor,
    this.localize = true,
  }) : textSpan = null;

  const Text.rich(
    InlineSpan this.textSpan, {
    super.key,
    this.style,
    this.strutStyle,
    this.textAlign,
    this.textDirection,
    this.locale,
    this.softWrap,
    this.overflow,
    this.textScaler,
    this.maxLines,
    this.semanticsLabel,
    this.textWidthBasis,
    this.textHeightBehavior,
    this.selectionColor,
    this.localize = true,
  }) : data = null;

  final String? data;
  final InlineSpan? textSpan;
  final TextStyle? style;
  final StrutStyle? strutStyle;
  final TextAlign? textAlign;
  final TextDirection? textDirection;
  final Locale? locale;
  final bool? softWrap;
  final TextOverflow? overflow;
  final TextScaler? textScaler;
  final int? maxLines;
  final String? semanticsLabel;
  final TextWidthBasis? textWidthBasis;
  final TextHeightBehavior? textHeightBehavior;
  final Color? selectionColor;
  final bool localize;

  @override
  Widget build(BuildContext context) {
    final languageCode = Localizations.localeOf(context).languageCode;
    if (textSpan != null) {
      return material.Text.rich(
        localize ? _translateSpan(textSpan!, languageCode) : textSpan!,
        style: style,
        strutStyle: strutStyle,
        textAlign: textAlign,
        textDirection: textDirection,
        locale: locale,
        softWrap: softWrap,
        overflow: overflow,
        textScaler: textScaler,
        maxLines: maxLines,
        semanticsLabel: semanticsLabel,
        textWidthBasis: textWidthBasis,
        textHeightBehavior: textHeightBehavior,
        selectionColor: selectionColor,
      );
    }
    final value = localize ? translate(data!, languageCode) : data!;
    return material.Text(
      value,
      style: style,
      strutStyle: strutStyle,
      textAlign: textAlign,
      textDirection: textDirection,
      locale: locale,
      softWrap: softWrap,
      overflow: overflow,
      textScaler: textScaler,
      maxLines: maxLines,
      semanticsLabel: semanticsLabel,
      textWidthBasis: textWidthBasis,
      textHeightBehavior: textHeightBehavior,
      selectionColor: selectionColor,
    );
  }

  static InlineSpan _translateSpan(InlineSpan span, String languageCode) {
    if (span is! TextSpan) return span;
    final text = span.text;
    return TextSpan(
      text: text == null ? null : translate(text, languageCode),
      style: span.style,
      children: span.children
          ?.map((child) => _translateSpan(child, languageCode))
          .toList(),
      recognizer: span.recognizer,
      semanticsLabel: span.semanticsLabel,
    );
  }
}

/// Translates [source] for the locale of [context].
String tr(BuildContext context, String source) =>
    translate(source, Localizations.localeOf(context).languageCode);

extension TranslateContext on BuildContext {
  /// `context.tr('Réserver')` — convenience for strings that are not rendered
  /// by [Text] (input labels, hints, validators, tooltips…).
  String tr(String source) =>
      translate(source, Localizations.localeOf(this).languageCode);
}
