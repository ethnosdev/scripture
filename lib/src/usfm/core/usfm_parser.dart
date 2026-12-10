import '../../core/models.dart';
import 'paragraph_format.dart';
import 'usfm_line.dart';
import 'usfm_models.dart';

class _InlineMarkerState {
  bool inWj = false;
  bool inAdd = false;
}

/// Handles parsing USFM lines into a structured [UsfmPassage] model.
class UsfmParser {
  /// Tokenizes lines into a [UsfmPassage].
  static UsfmPassage parse(
    List<UsfmLine> verseLines, {
    bool showHeadings = true,
  }) {
    final passage = UsfmPassage([]);
    int currentVerseNum = -1;
    int lastEmittedVerseNum = -1;
    int currentWordOffset = 0;
    final inlineState = _InlineMarkerState();

    for (final line in verseLines) {
      switch (line.format) {
        case ParagraphFormat.b:
          passage.commit([], line.format);
        case ParagraphFormat.r:
          if (passage.paragraphs.isNotEmpty &&
              passage.paragraphs.last.content.isNotEmpty) {
            final footnote = Footnote(line.text);
            passage.paragraphs.last.content.add(footnote);
          }
        case ParagraphFormat.p:
        case ParagraphFormat.pi1:
        case ParagraphFormat.m:
        case ParagraphFormat.mi:
        case ParagraphFormat.pmo:
          if (line.verse != currentVerseNum) {
            currentVerseNum = line.verse;
            currentWordOffset = 0;
          }
          if (line.verse > 0 && line.verse != lastEmittedVerseNum) {
            passage.append([VerseNumber(line.verse.toString())], line.format);
            lastEmittedVerseNum = line.verse;
          }
          final words = _getWords(line, currentWordOffset, inlineState);
          currentWordOffset += words.whereType<Word>().length;
          passage.append(words, line.format);
        case ParagraphFormat.q1:
        case ParagraphFormat.q2:
        case ParagraphFormat.li1:
        case ParagraphFormat.li2:
        case ParagraphFormat.qr:
        case ParagraphFormat.pc:
          if (line.verse != currentVerseNum) {
            currentVerseNum = line.verse;
            currentWordOffset = 0;
          }
          if (line.verse > 0 && line.verse != lastEmittedVerseNum) {
            passage.append([VerseNumber(line.verse.toString())], line.format);
            lastEmittedVerseNum = line.verse;
          }
          final words = _getWords(line, currentWordOffset, inlineState);
          currentWordOffset += words.whereType<Word>().length;
          passage.append(words, line.format);
          passage.commit();
        case ParagraphFormat.d:
          if (line.verse != currentVerseNum) {
            currentVerseNum = line.verse;
            currentWordOffset = 0;
          }
          final words = _getWords(line, currentWordOffset, inlineState);
          currentWordOffset += words.whereType<Word>().length;
          passage.commit(words, line.format);
        case ParagraphFormat.s1:
        case ParagraphFormat.s2:
        case ParagraphFormat.ms:
        case ParagraphFormat.ms1:
        case ParagraphFormat.ms2:
        case ParagraphFormat.mr:
        case ParagraphFormat.qa:
        case ParagraphFormat.sp:
          if (!showHeadings) {
            passage.commit();
            continue;
          }
          // Headings use an isolated marker state so unclosed biblical spans
          // never bleed across section headers (and vice versa).
          final words = _getWords(line, 0, _InlineMarkerState());
          passage.commit(words, line.format);
      }
    }
    passage.commit();
    return passage;
  }

  static final _outerTokenizer = RegExp(
    r'(\\f.+?\\f\*)|(\s+)|((?:\\(?:wj|add)(?:\*|(?![*a-zA-Z])\s?)|(?!\\f(?![a-zA-Z]))[^\s])+)',
  );

  static final _chunkScanner = RegExp(
    r'(\\wj\*)|(\\wj(?![*a-zA-Z])\s?)|(\\add\*)|(\\add(?![*a-zA-Z])\s?)|([^\\]+|\\)',
  );

  static List<ParagraphElement> getWords(
    UsfmLine line,
    int startOffset, {
    Set<int>? wordsOfJesusIds,
  }) {
    return _getWords(
      line,
      startOffset,
      _InlineMarkerState(),
      wordsOfJesusIds: wordsOfJesusIds,
    );
  }

  static List<ParagraphElement> _getWords(
    UsfmLine line,
    int startOffset,
    _InlineMarkerState state, {
    Set<int>? wordsOfJesusIds,
  }) {
    final text = line.text;
    final id = line.bookChapterVerse;
    final list = <ParagraphElement>[];
    final bool isBiblicalVerse = line.format.isBiblicalText && line.verse > 0;
    int wordId = isBiblicalVerse ? (id * 1000) + startOffset : -1;

    final matches = _outerTokenizer.allMatches(text);

    for (final match in matches) {
      final fullMatch = match.group(0)!;
      if (match.group(1) != null) {
        final cleanText = _extractUsfmFootnoteText(fullMatch);
        if (cleanText.isNotEmpty) list.add(Footnote(cleanText));
      } else if (match.group(3) != null) {
        final segments = <UsfmWordSegment>[];

        for (final part in _chunkScanner.allMatches(fullMatch)) {
          if (part.group(1) != null) {
            state.inWj = false;
          } else if (part.group(2) != null) {
            state.inWj = true;
          } else if (part.group(3) != null) {
            state.inAdd = false;
          } else if (part.group(4) != null) {
            state.inAdd = true;
          } else if (part.group(5) != null) {
            final run = part.group(5)!;
            if (run.isEmpty) continue;
            if (segments.isNotEmpty &&
                segments.last.isAdded == state.inAdd &&
                segments.last.isWordsOfJesus == state.inWj) {
              segments.last = UsfmWordSegment(
                text: '${segments.last.text}$run',
                isAdded: state.inAdd,
                isWordsOfJesus: state.inWj,
              );
            } else {
              segments.add(
                UsfmWordSegment(
                  text: run,
                  isAdded: state.inAdd,
                  isWordsOfJesus: state.inWj,
                ),
              );
            }
          }
        }

        if (segments.isEmpty) continue;

        final currentId = isBiblicalVerse ? wordId++ : -1;
        final hasWjText = segments.any((s) => s.isWordsOfJesus);
        if (hasWjText && currentId != -1) {
          wordsOfJesusIds?.add(currentId);
        }

        if (segments.length == 1) {
          final only = segments.first;
          list.add(
            UsfmWord(
              text: only.text,
              id: currentId,
              isAdded: only.isAdded,
              isWordsOfJesus: only.isWordsOfJesus,
            ),
          );
        } else {
          list.add(
            UsfmWord(
              text: segments.map((s) => s.text).join(),
              id: currentId,
              segments: List.unmodifiable(segments),
            ),
          );
        }
      }
    }
    return list;
  }

  static String _extractUsfmFootnoteText(String rawUsfm) {
    var content = rawUsfm.replaceAll(RegExp(r'^\\f\s*[+-]?\s*|\\f\*$'), '');
    content = content.replaceAll(RegExp(r'\\fr\s*[^\\\\]*'), '');

    // Remove the machine-readable reference part after the pipe (e.g., |2CO 4:6)
    // This looks for a pipe and grabs everything up until the \ref* tag.
    content = content.replaceAll(RegExp(r'\|[^\\]*(?=\\ref\*)'), '');

    // Wrap \fqa text with explicit \fqa ...\fqa* so downstream renderers can italicize it
    content = content.replaceAllMapped(
      RegExp(r'\\fqa\s*(.*?)(?=\\[a-z0-9*]+|$)'),
      (m) => '\\fqa ${m[1]!.trim()}\\fqa* ',
    );

    // Strip other tags (like \ft, \ref, \ref*, \add, \add*) but preserve \fqa and \fqa*
    content = content.replaceAll(RegExp(r'\\(?!fqa\*?)[a-z0-9]+\*?'), '');

    // Normalize whitespace around punctuation
    content = content.replaceAllMapped(RegExp(r'\s+([,.:;?!])'), (m) => m[1]!);
    content = content.replaceAllMapped(
      RegExp(r'\\fqa\*\s+([,.:;?!])'),
      (m) => '\\fqa*${m[1]!}',
    );
    return content.replaceAll(RegExp(r'\s+'), ' ').trim();
  }
}
