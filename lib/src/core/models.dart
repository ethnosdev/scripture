// ARCHITECTURE BOUNDARY: General core models only.
// Do NOT add USFM-specific fields, enums, or classes here (such as ParagraphFormat,
// isAdded, isWordsOfJesus, UsfmParagraph, or UsfmPassage). Put USFM models in
// lib/src/usfm/core/usfm_models.dart.

class ParagraphElement {}

class Word extends ParagraphElement {
  final String text;
  final int id;

  Word({
    required this.text,
    required this.id,
  });
}

class VerseNumber extends ParagraphElement {
  final String number;
  VerseNumber(this.number);
}

class Footnote extends ParagraphElement {
  final String text;
  Footnote(this.text);
}

class PassageElement {}
