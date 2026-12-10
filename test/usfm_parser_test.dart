import 'package:flutter_test/flutter_test.dart';
import 'package:scripture/scripture.dart';
import 'package:scripture/usfm.dart';

void main() {
  group('UsfmParser Footnote Extraction', () {
    test('Strips standard USFM tags and asterisk cleanly', () {
      final line = UsfmLine(
        bookChapterVerse: 1001003,
        text:
            r'Let there be light,\f + \fr 1:3 \ft Cited in \ref 2 Corinthians 4:6\ref*\f*',
        format: ParagraphFormat.p,
      );

      final elements = UsfmParser.getWords(line, 0);

      // Find the footnote element
      final footnote = elements.whereType<Footnote>().first;

      // Ensure the '\ref*' asterisk was removed and standard text remains
      expect(footnote.text, equals('Cited in 2 Corinthians 4:6'));
    });

    test('Strips machine-readable pipe references (BibleHub fix)', () {
      final line = UsfmLine(
        bookChapterVerse: 1001003,
        text:
            r'Let there be light,\f + \fr 1:3 \ft Cited in \ref 2 Corinthians 4:6|2CO 4:6\ref*\f*',
        format: ParagraphFormat.p,
      );

      final elements = UsfmParser.getWords(line, 0);

      // Find the footnote element
      final footnote = elements.whereType<Footnote>().first;

      // Ensure BOTH the '|2CO 4:6' and the '\ref*' were removed entirely
      expect(footnote.text, equals('Cited in 2 Corinthians 4:6'));
    });

    test('Leaves normal asterisks alone if not part of a tag', () {
      final line = UsfmLine(
        bookChapterVerse: 1001003,
        text: r'Test footnote\f + \ft See note * below\f*',
        format: ParagraphFormat.p,
      );

      final elements = UsfmParser.getWords(line, 0);
      final footnote = elements.whereType<Footnote>().first;

      // Ensure an asterisk used as normal text isn't accidentally destroyed
      expect(footnote.text, equals('See note * below'));
    });

    test('Preserves and wraps fqa tags cleanly', () {
      final line = UsfmLine(
        bookChapterVerse: 19112001,
        text:
            r'Hallelujah!\f + \fr 112:1 \ft Or \fqa Hallelu YAH\ft , meaning \fqa Praise the LORD\ft . This psalm is an acrostic poem.\f*',
        format: ParagraphFormat.q1,
      );

      final elements = UsfmParser.getWords(line, 0);
      final footnote = elements.whereType<Footnote>().first;

      expect(
        footnote.text,
        equals(
          r'Or \fqa Hallelu YAH\fqa*, meaning \fqa Praise the LORD\fqa*. This psalm is an acrostic poem.',
        ),
      );
    });

    test('Preserves fqa with word following fqa*', () {
      final line = UsfmLine(
        bookChapterVerse: 19003002,
        text:
            r'Selah\f + \fr 3:2 \fqa Selah \ft or \fqa Interlude \ft is probably a musical or literary term; here and throughout the Psalms.\f*',
        format: ParagraphFormat.p,
      );

      final elements = UsfmParser.getWords(line, 0);
      final footnote = elements.whereType<Footnote>().first;

      expect(
        footnote.text,
        equals(
          r'\fqa Selah\fqa* or \fqa Interlude\fqa* is probably a musical or literary term; here and throughout the Psalms.',
        ),
      );
    });

    test('isPunctuation regex matches various punctuation strings', () {
      final punctRegex = RegExp(r'^[\p{P}\p{S}]+$', unicode: true);
      expect(punctRegex.hasMatch('?”'), isTrue);
      expect(punctRegex.hasMatch('”'), isTrue);
      expect(punctRegex.hasMatch('?'), isTrue);
      expect(punctRegex.hasMatch('—'), isTrue);
      expect(punctRegex.hasMatch(','), isTrue);
      expect(punctRegex.hasMatch('.'), isTrue);
      expect(punctRegex.hasMatch('),'), isTrue);
      expect(punctRegex.hasMatch(').'), isTrue);
      expect(punctRegex.hasMatch('’'), isTrue);
      expect(punctRegex.hasMatch('[’’]'), isTrue);
      expect(punctRegex.hasMatch('word'), isFalse);
      expect(punctRegex.hasMatch('saying,'), isFalse);
      expect(punctRegex.hasMatch(''), isFalse);
      expect(punctRegex.hasMatch(' '), isFalse);
    });
  });

  group(r'UsfmParser \add Tag Parsing', () {
    test(r'Parses uniform \add words without emitting literal tag tokens', () {
      final line = UsfmLine(
        bookChapterVerse: 1001002,
        text: r'And \add it was\add* good.',
        format: ParagraphFormat.p,
      );

      final words =
          UsfmParser.getWords(line, 0).whereType<UsfmWord>().toList();
      expect(words.map((w) => w.text).toList(), equals(['And', 'it', 'was', 'good.']));
      expect(words[0].isAdded, isFalse);
      expect(words[0].segments, isNull);
      expect(words[1].isAdded, isTrue);
      expect(words[1].segments, isNull);
      expect(words[2].isAdded, isTrue);
      expect(words[2].segments, isNull);
      expect(words[3].isAdded, isFalse);
      expect(words[3].segments, isNull);
    });

    test(r'Keeps trailing punctuation attached to \add* word with matching IDs', () {
      const tagged = r'\add Noah\add*. And \add their enemies\add*, and';
      const untagged = 'Noah. And their enemies, and';

      final taggedLine = UsfmLine(
        bookChapterVerse: 1006009,
        text: tagged,
        format: ParagraphFormat.p,
      );
      final untaggedLine = UsfmLine(
        bookChapterVerse: 1006009,
        text: untagged,
        format: ParagraphFormat.p,
      );

      final taggedWords =
          UsfmParser.getWords(taggedLine, 0).whereType<UsfmWord>().toList();
      final untaggedWords =
          UsfmParser.getWords(untaggedLine, 0).whereType<UsfmWord>().toList();

      expect(taggedWords.length, equals(untaggedWords.length));
      for (int i = 0; i < taggedWords.length; i++) {
        expect(taggedWords[i].id, equals(untaggedWords[i].id));
        expect(taggedWords[i].text, equals(untaggedWords[i].text));
      }

      expect(taggedWords[0].text, equals('Noah.'));
      expect(taggedWords[0].isAdded, isFalse);
      expect(
        taggedWords[0].segments,
        equals(const [
          UsfmWordSegment(text: 'Noah', isAdded: true),
          UsfmWordSegment(text: '.', isAdded: false),
        ]),
      );

      expect(taggedWords[3].text, equals('enemies,'));
      expect(
        taggedWords[3].segments,
        equals(const [
          UsfmWordSegment(text: 'enemies', isAdded: true),
          UsfmWordSegment(text: ',', isAdded: false),
        ]),
      );
    });

    test(r'Keeps leading punctuation attached to \add word and preserves selection text', () {
      const tagged = r'“\add Is\add* not (\add I,\add*';
      const untagged = '“Is not (I,';

      final taggedWords = UsfmParser.getWords(
        UsfmLine(bookChapterVerse: 1001001, text: tagged, format: ParagraphFormat.p),
        0,
      ).whereType<UsfmWord>().toList();
      final untaggedWords = UsfmParser.getWords(
        UsfmLine(bookChapterVerse: 1001001, text: untagged, format: ParagraphFormat.p),
        0,
      ).whereType<UsfmWord>().toList();

      expect(taggedWords.length, equals(untaggedWords.length));
      for (int i = 0; i < taggedWords.length; i++) {
        expect(taggedWords[i].id, equals(untaggedWords[i].id));
        expect(taggedWords[i].text, equals(untaggedWords[i].text));
      }

      expect(taggedWords[0].text, equals('“Is'));
      expect(
        taggedWords[0].segments,
        equals(const [
          UsfmWordSegment(text: '“', isAdded: false),
          UsfmWordSegment(text: 'Is', isAdded: true),
        ]),
      );

      expect(taggedWords[2].text, equals('(I,'));
      expect(
        taggedWords[2].segments,
        equals(const [
          UsfmWordSegment(text: '(', isAdded: false),
          UsfmWordSegment(text: 'I,', isAdded: true),
        ]),
      );

      final controller = ScriptureSelectionController();
      controller.setWordCache({
        for (final w in taggedWords) w.id: w.text,
      });
      controller.selectRange(taggedWords[0].id, taggedWords[1].id);
      expect(controller.getSelectedText(), equals('“Is not'));
    });

    test(r'Handles mid-word \add split (forty-two)', () {
      final line = UsfmLine(
        bookChapterVerse: 9013001,
        text: r'\add forty-\add*two',
        format: ParagraphFormat.p,
      );

      final words =
          UsfmParser.getWords(line, 0).whereType<UsfmWord>().toList();
      expect(words.length, equals(1));
      expect(words.first.text, equals('forty-two'));
      expect(words.first.isAdded, isFalse);
      expect(
        words.first.segments,
        equals(const [
          UsfmWordSegment(text: 'forty-', isAdded: true),
          UsfmWordSegment(text: 'two', isAdded: false),
        ]),
      );
    });

    test(r'Tracks \add nested inside \wj ... \wj*', () {
      final line = UsfmLine(
        bookChapterVerse: 40005015,
        text: r'\wj Neither do \add people\add* light a lamp\wj*).',
        format: ParagraphFormat.p,
      );

      final wjIds = <int>{};
      final words = UsfmParser.getWords(
        line,
        0,
        wordsOfJesusIds: wjIds,
      ).whereType<UsfmWord>().toList();

      expect(words.map((w) => w.text).toList(), equals([
        'Neither',
        'do',
        'people',
        'light',
        'a',
        'lamp).',
      ]));

      for (final word in words) {
        expect(wjIds.contains(word.id), isTrue);
      }
      expect(words[2].isAdded, isTrue);
      expect(words[2].isWordsOfJesus, isTrue);
      expect(words[2].segments, isNull);
      expect(
        words[5].segments,
        equals(const [
          UsfmWordSegment(text: 'lamp', isAdded: false, isWordsOfJesus: true),
          UsfmWordSegment(text: ').', isAdded: false, isWordsOfJesus: false),
        ]),
      );
    });

    test(r'Skips standalone tags next to spaces and preserves BBCCCVVVWWW IDs', () {
      const tagged = r'\add  word \add* \add\f + \ft \add inner\add* note\f*\add* next';
      const untagged = r'word \f + \ft inner note\f* next';

      final taggedElements = UsfmParser.getWords(
        UsfmLine(bookChapterVerse: 1001005, text: tagged, format: ParagraphFormat.p),
        0,
      );
      final untaggedElements = UsfmParser.getWords(
        UsfmLine(bookChapterVerse: 1001005, text: untagged, format: ParagraphFormat.p),
        0,
      );

      final taggedWords = taggedElements.whereType<UsfmWord>().toList();
      final untaggedWords = untaggedElements.whereType<UsfmWord>().toList();

      expect(taggedWords.map((w) => w.text).toList(), equals(['word', 'next']));
      expect(taggedWords.length, equals(untaggedWords.length));
      for (int i = 0; i < taggedWords.length; i++) {
        expect(taggedWords[i].id, equals(untaggedWords[i].id));
      }
      expect(taggedWords[0].isAdded, isTrue);
      expect(taggedWords[1].isAdded, isFalse);

      final footnote = taggedElements.whereType<Footnote>().single;
      expect(footnote.text, equals('inner note'));
    });

    test(r'Parses localized British spelling inside \add identically', () {
      final gbWords = UsfmParser.getWords(
        UsfmLine(
          bookChapterVerse: 42001030,
          text: r'You have found \add favour\add* with God.',
          format: ParagraphFormat.p,
        ),
        0,
      ).whereType<UsfmWord>().toList();

      final usWords = UsfmParser.getWords(
        UsfmLine(
          bookChapterVerse: 42001030,
          text: r'You have found \add favor\add* with God.',
          format: ParagraphFormat.p,
        ),
        0,
      ).whereType<UsfmWord>().toList();

      expect(gbWords.map((w) => w.id).toList(), equals(usWords.map((w) => w.id).toList()));
      expect(gbWords[3].text, equals('favour'));
      expect(gbWords[3].isAdded, isTrue);
    });

    test(r'Preserves \wj and \add on verse == 0 (id == -1) lines', () {
      final line = UsfmLine(
        bookChapterVerse: 40005000,
        text: r'\wj Spoken \add here\add*\wj* outside',
        format: ParagraphFormat.p,
      );

      final wjIds = <int>{};
      final words = UsfmParser.getWords(
        line,
        0,
        wordsOfJesusIds: wjIds,
      ).whereType<UsfmWord>().toList();

      expect(wjIds, isEmpty);
      expect(words.every((w) => w.id == -1), isTrue);
      expect(words[0].isWordsOfJesus, isTrue);
      expect(words[0].isAdded, isFalse);
      expect(words[1].isWordsOfJesus, isTrue);
      expect(words[1].isAdded, isTrue);
      expect(words[2].isWordsOfJesus, isFalse);
      expect(words[2].isAdded, isFalse);
    });

    test(r'Threads \wj and \add across consecutive biblical lines including \b, isolating headings', () {
      final lines = [
        UsfmLine(
          bookChapterVerse: 40005003,
          text: r'\wj Blessed \add are',
          format: ParagraphFormat.q1,
        ),
        UsfmLine(
          bookChapterVerse: 40005003,
          text: '',
          format: ParagraphFormat.b,
        ),
        UsfmLine(
          bookChapterVerse: 40005003,
          text: r'the\add* poor\wj*',
          format: ParagraphFormat.q2,
        ),
        UsfmLine(
          bookChapterVerse: 40005004,
          text: r'\wj Still open',
          format: ParagraphFormat.q1,
        ),
        UsfmLine(
          bookChapterVerse: 40005004,
          text: 'Heading Between',
          format: ParagraphFormat.s1,
        ),
        UsfmLine(
          bookChapterVerse: 40005004,
          text: r'continues\wj*',
          format: ParagraphFormat.q2,
        ),
      ];

      final passage = UsfmParser.parse(lines);

      final q1Words = passage.paragraphs[0].content.whereType<UsfmWord>().toList();
      expect(q1Words[0].isWordsOfJesus, isTrue);
      expect(q1Words[0].isAdded, isFalse);
      expect(q1Words[1].isWordsOfJesus, isTrue);
      expect(q1Words[1].isAdded, isTrue);

      // Paragraph 1 is \b
      expect(passage.paragraphs[1].format, equals(ParagraphFormat.b));

      // Paragraph 2 is q2 continuing both \wj and \add across \b
      final q2Words = passage.paragraphs[2].content.whereType<UsfmWord>().toList();
      expect(q2Words[0].text, equals('the'));
      expect(q2Words[0].isWordsOfJesus, isTrue);
      expect(q2Words[0].isAdded, isTrue);
      expect(q2Words[1].text, equals('poor'));
      expect(q2Words[1].isWordsOfJesus, isTrue);
      expect(q2Words[1].isAdded, isFalse);

      // Heading s1 does NOT inherit open \wj
      final s1Words = passage.paragraphs[4].content.whereType<UsfmWord>().toList();
      expect(s1Words.every((w) => !w.isWordsOfJesus && !w.isAdded), isTrue);

      // Following q2 still inherits biblical \wj until \wj*
      final finalQ2Words = passage.paragraphs[5].content.whereType<UsfmWord>().toList();
      expect(finalQ2Words.single.isWordsOfJesus, isTrue);
    });

    test(r'Handles trimmed playlist slice starting mid-\wj / mid-\add cleanly', () {
      final trimmedLines = [
        UsfmLine(
          bookChapterVerse: 40005000,
          text: r'continued \add added\add* text\wj* after',
          format: ParagraphFormat.p,
        ),
      ];

      final passage = UsfmParser.parse(trimmedLines);
      final words = passage.paragraphs.single.content.whereType<UsfmWord>().toList();
      expect(
        words.map((w) => w.text).toList(),
        equals(['continued', 'added', 'text', 'after']),
      );
      expect(words.every((w) => w.id == -1), isTrue);
      expect(words[1].isAdded, isTrue);
      expect(words[2].isAdded, isFalse);
    });
  });
}
