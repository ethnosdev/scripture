import 'package:flutter/widgets.dart';
import 'package:scripture/scripture_core.dart'; // for ParagraphFormat

class UsfmParagraphStyle {
  final TextStyle textStyle;
  final TextStyle verseNumberStyle;
  final TextStyle? wordsOfJesusStyle;

  /// Optional style merged onto added (`\add`) words and segments.
  ///
  /// Leave `color` unset if added words nested inside `\wj` should inherit
  /// [wordsOfJesusStyle]'s color. When `null`, added words toggle between
  /// `FontStyle.italic` and `FontStyle.normal`.
  final TextStyle? addedWordStyle;
  final TextAlign textAlign;
  final double firstLineIndent;
  final double subsequentLinesIndent;
  final bool selectable;

  const UsfmParagraphStyle({
    required this.textStyle,
    TextStyle? verseNumberStyle,
    this.wordsOfJesusStyle,
    this.addedWordStyle,
    this.textAlign = TextAlign.start,
    this.firstLineIndent = 0.0,
    this.subsequentLinesIndent = 0.0,
    this.selectable = true,
  }) : verseNumberStyle = verseNumberStyle ?? textStyle;

  /// Creates a style based on standard USFM layout rules.
  ///
  /// [baseStyle] is the font/color you want to use for standard text.
  factory UsfmParagraphStyle.usfmDefaults({
    required ParagraphFormat format,
    required TextStyle baseStyle,
    TextStyle? wordsOfJesusStyle,
    TextStyle? addedWordStyle,
  }) {
    // 1. Derive Font Styles
    TextStyle style = baseStyle;
    TextStyle verseStyle = baseStyle.copyWith(
      color: baseStyle.color?.withValues(alpha: 0.6),
      fontSize: baseStyle.fontSize,
    );

    bool isSelectable = true;

    switch (format) {
      case ParagraphFormat.qr:
      case ParagraphFormat.d:
      case ParagraphFormat.r:
      case ParagraphFormat.s2:
      case ParagraphFormat.sp:
        style = baseStyle.copyWith(fontStyle: FontStyle.italic);
      case ParagraphFormat.qa:
        style = baseStyle.copyWith(
          fontWeight: FontWeight.bold,
          fontSize: (baseStyle.fontSize ?? 14) * 1.3,
        );
      case ParagraphFormat.s1:
        style = baseStyle.copyWith(fontWeight: FontWeight.bold);
      case ParagraphFormat.ms:
      case ParagraphFormat.ms1:
        style = baseStyle.copyWith(
          fontSize: (baseStyle.fontSize ?? 14) * 1.5,
          fontWeight: FontWeight.bold,
        );
      case ParagraphFormat.ms2:
        style = baseStyle.copyWith(
          fontSize: (baseStyle.fontSize ?? 14) * 1.2,
          fontWeight: FontWeight.bold,
        );
      case ParagraphFormat.mr:
        style = baseStyle.copyWith(
          fontSize: (baseStyle.fontSize ?? 14) * 1.2,
          fontStyle: FontStyle.italic,
          color: baseStyle.color?.withValues(alpha: 0.6),
        );
      case ParagraphFormat.p:
      case ParagraphFormat.pi1:
      case ParagraphFormat.m:
      case ParagraphFormat.mi:
      case ParagraphFormat.b:
      case ParagraphFormat.q1:
      case ParagraphFormat.q2:
      case ParagraphFormat.pmo:
      case ParagraphFormat.li1:
      case ParagraphFormat.li2:
      case ParagraphFormat.pc:
        // use base style
        break;
    }

    if (!format.isBiblicalText) {
      isSelectable = false;
    }

    // 2. Derive Layout (Alignment & Indents)
    TextAlign align = TextAlign.start;
    double indent1 = 0.0;
    double indent2 = 0.0;

    switch (format) {
      case ParagraphFormat.pc:
      case ParagraphFormat.d:
      case ParagraphFormat.r:
      case ParagraphFormat.mr:
      case ParagraphFormat.ms:
      case ParagraphFormat.ms1:
      case ParagraphFormat.ms2:
      case ParagraphFormat.qa:
        align = TextAlign.center;
      case ParagraphFormat.qr:
        align = TextAlign.right;
      case ParagraphFormat.pmo:
      case ParagraphFormat.mi:
        indent1 = 20.0;
        indent2 = 20.0;
      case ParagraphFormat.q1:
      case ParagraphFormat.li1:
        indent1 = 20.0;
        indent2 = 100.0;
      case ParagraphFormat.q2:
      case ParagraphFormat.li2:
        indent1 = 60.0;
        indent2 = 100.0;
      case ParagraphFormat.p:
        indent1 = 20.0;
      case ParagraphFormat.pi1:
        indent1 = 40.0;
        indent2 = 20.0;
      case ParagraphFormat.m:
      case ParagraphFormat.b:
      case ParagraphFormat.s1:
      case ParagraphFormat.s2:
      case ParagraphFormat.sp:
        // use default alignment and indents
        break;
    }

    return UsfmParagraphStyle(
      textStyle: style,
      verseNumberStyle: verseStyle,
      wordsOfJesusStyle: wordsOfJesusStyle,
      addedWordStyle: addedWordStyle,
      textAlign: align,
      firstLineIndent: indent1,
      subsequentLinesIndent: indent2,
      selectable: isSelectable,
    );
  }

  UsfmParagraphStyle copyWith({
    TextStyle? textStyle,
    TextStyle? verseNumberStyle,
    TextStyle? wordsOfJesusStyle,
    TextStyle? addedWordStyle,
    TextAlign? textAlign,
    double? firstLineIndent,
    double? subsequentLinesIndent,
    bool? selectable,
  }) {
    return UsfmParagraphStyle(
      textStyle: textStyle ?? this.textStyle,
      verseNumberStyle: verseNumberStyle ?? this.verseNumberStyle,
      wordsOfJesusStyle: wordsOfJesusStyle ?? this.wordsOfJesusStyle,
      addedWordStyle: addedWordStyle ?? this.addedWordStyle,
      textAlign: textAlign ?? this.textAlign,
      firstLineIndent: firstLineIndent ?? this.firstLineIndent,
      subsequentLinesIndent:
          subsequentLinesIndent ?? this.subsequentLinesIndent,
      selectable: selectable ?? this.selectable,
    );
  }
}
