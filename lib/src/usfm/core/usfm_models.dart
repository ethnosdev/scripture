// ARCHITECTURE BOUNDARY: Pure-Dart USFM models.
// This file may import ../../core/models.dart and paragraph_format.dart,
// and MUST NOT import Flutter, material_ui, dart:ui, or src/flutter/.

import '../../core/models.dart';
import 'paragraph_format.dart';

/// A styled sub-run inside a single [UsfmWord] when inline USFM markers
/// (`\add`, `\wj`, etc.) start or end mid-token.
class UsfmWordSegment {
  final String text;
  final bool isAdded;
  final bool isWordsOfJesus;

  const UsfmWordSegment({
    required this.text,
    this.isAdded = false,
    this.isWordsOfJesus = false,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UsfmWordSegment &&
          runtimeType == other.runtimeType &&
          text == other.text &&
          isAdded == other.isAdded &&
          isWordsOfJesus == other.isWordsOfJesus;

  @override
  int get hashCode => Object.hash(text, isAdded, isWordsOfJesus);

  @override
  String toString() =>
      'UsfmWordSegment(text: $text, isAdded: $isAdded, isWordsOfJesus: $isWordsOfJesus)';
}

/// A [Word] enriched with USFM inline marker metadata.
///
/// Extends [Word] so downstream consumers and general selection/ID logic
/// can treat every token uniformly via `Word.text` and `Word.id`.
/// When all characters in the word share identical marker flags, [segments]
/// is `null` and [isAdded] / [isWordsOfJesus] describe the whole word.
/// When styling varies mid-word, [segments] holds the coalesced runs.
class UsfmWord extends Word {
  final bool isAdded;
  final bool isWordsOfJesus;
  final List<UsfmWordSegment>? segments;

  UsfmWord({
    required super.text,
    required super.id,
    this.isAdded = false,
    this.isWordsOfJesus = false,
    this.segments,
  });

  bool get hasWordsOfJesus =>
      isWordsOfJesus || (segments?.any((s) => s.isWordsOfJesus) ?? false);

  bool get hasAdded =>
      isAdded || (segments?.any((s) => s.isAdded) ?? false);
}

class UsfmParagraph extends PassageElement {
  final List<ParagraphElement> content;
  final ParagraphFormat format;

  UsfmParagraph({
    required this.content,
    required this.format,
  });

  /// Convenience view of `BBCCCVVVWWW` word IDs in this paragraph that belong
  /// to a `\wj ... \wj*` span (excluding `id == -1` non-numbered words).
  Set<int> get wordsOfJesusIds => {
        for (final element in content)
          if (element is UsfmWord && element.id >= 0 && element.hasWordsOfJesus)
            element.id,
      };
}

class UsfmPassage {
  final List<UsfmParagraph> paragraphs;
  UsfmPassage(this.paragraphs);

  Set<int> get wordsOfJesusIds => {
        for (final p in paragraphs) ...p.wordsOfJesusIds,
      };

  bool _isAppending = false;

  void append(
    List<ParagraphElement> elements,
    ParagraphFormat format,
  ) {
    if (!_isAppending ||
        paragraphs.isEmpty ||
        paragraphs.last.format != format) {
      paragraphs.add(
        UsfmParagraph(
          content: elements,
          format: format,
        ),
      );
    } else {
      paragraphs.last.content.addAll(elements);
    }
    _isAppending = true;
  }

  void commit([
    List<ParagraphElement>? elements,
    ParagraphFormat? format,
  ]) {
    assert(
      (elements != null && format != null) ||
          (elements == null && format == null),
    );
    _isAppending = false;
    if (elements != null && format != null) {
      append(elements, format);
    }
  }
}
