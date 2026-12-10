import 'paragraph_format.dart';

class ParagraphElement {}

class WordSegment {
  final String text;
  final bool isAdded;

  const WordSegment({
    required this.text,
    this.isAdded = false,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WordSegment &&
          runtimeType == other.runtimeType &&
          text == other.text &&
          isAdded == other.isAdded;

  @override
  int get hashCode => Object.hash(text, isAdded);
}

class Word extends ParagraphElement {
  final String text;
  final int id;
  final bool isAdded;
  final List<WordSegment>? segments;

  Word({
    required this.text,
    required this.id,
    this.isAdded = false,
    this.segments,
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

class UsfmParagraph extends PassageElement {
  final List<ParagraphElement> content;
  final ParagraphFormat format;
  final Set<int> wordsOfJesusIds;

  UsfmParagraph({
    required this.content,
    required this.format,
    Set<int>? wordsOfJesusIds,
  }) : wordsOfJesusIds = wordsOfJesusIds ?? <int>{};
}

// class Passage {
//   final List<PassageElement> paragraphs;
//   Passage(this.paragraphs);
// }

class UsfmPassage {
  final List<UsfmParagraph> paragraphs;
  UsfmPassage(this.paragraphs);

  Set<int> get wordsOfJesusIds => {
        for (final p in paragraphs) ...p.wordsOfJesusIds,
      };

  bool _isAppending = false;

  void append(
    List<ParagraphElement> elements,
    ParagraphFormat format, {
    Set<int>? wordsOfJesusIds,
  }) {
    if (!_isAppending ||
        paragraphs.isEmpty ||
        paragraphs.last.format != format) {
      paragraphs.add(
        UsfmParagraph(
          content: elements,
          format: format,
          wordsOfJesusIds:
              wordsOfJesusIds != null ? Set.of(wordsOfJesusIds) : null,
        ),
      );
    } else {
      paragraphs.last.content.addAll(elements);
      if (wordsOfJesusIds != null) {
        paragraphs.last.wordsOfJesusIds.addAll(wordsOfJesusIds);
      }
    }
    _isAppending = true;
  }

  void commit([
    List<ParagraphElement>? elements,
    ParagraphFormat? format,
    Set<int>? wordsOfJesusIds,
  ]) {
    assert(
      (elements != null && format != null) ||
          (elements == null && format == null),
    );
    _isAppending = false;
    if (elements != null && format != null) {
      append(elements, format, wordsOfJesusIds: wordsOfJesusIds);
    }
  }
}
