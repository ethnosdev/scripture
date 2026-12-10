import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scripture/scripture.dart';
import 'package:scripture/usfm.dart';

void main() {
  group('UsfmParser Words of Jesus (wj) Tokenization', () {
    test('Correctly identifies words inside \\wj ... \\wj*', () {
      final line = UsfmLine(
        bookChapterVerse: 40003015,
        text:
            r'\wj “Let it be so now,”\wj* Jesus replied. \wj “It is fitting for us to fulfill all righteousness in this way.”\wj* Then John permitted Him.',
        format: ParagraphFormat.p,
      );

      final wjIds = <int>{};
      final elements = UsfmParser.getWords(line, 0, wordsOfJesusIds: wjIds);
      final words = elements.whereType<Word>().toList();

      // Words inside first wj span
      expect(words[0].text, equals('“Let'));
      expect(wjIds.contains(words[0].id), isTrue);
      expect(words[1].text, equals('it'));
      expect(wjIds.contains(words[1].id), isTrue);
      expect(words[2].text, equals('be'));
      expect(wjIds.contains(words[2].id), isTrue);
      expect(words[3].text, equals('so'));
      expect(wjIds.contains(words[3].id), isTrue);
      expect(words[4].text, equals('now,”'));
      expect(wjIds.contains(words[4].id), isTrue);

      // Words between wj spans
      expect(words[5].text, equals('Jesus'));
      expect(wjIds.contains(words[5].id), isFalse);
      expect(words[6].text, equals('replied.'));
      expect(wjIds.contains(words[6].id), isFalse);

      // Words inside second wj span
      expect(words[7].text, equals('“It'));
      expect(wjIds.contains(words[7].id), isTrue);
      expect(words[18].text, equals('way.”'));
      expect(wjIds.contains(words[18].id), isTrue);

      // Words after second wj span
      expect(words[19].text, equals('Then'));
      expect(wjIds.contains(words[19].id), isFalse);
      expect(words[20].text, equals('John'));
      expect(wjIds.contains(words[20].id), isFalse);
      expect(words[21].text, equals('permitted'));
      expect(wjIds.contains(words[21].id), isFalse);
      expect(words[22].text, equals('Him.'));
      expect(wjIds.contains(words[22].id), isFalse);

      // Also verify via UsfmParser.parse
      final passage = UsfmParser.parse([line]);
      expect(passage.wordsOfJesusIds, equals(wjIds));
      expect(passage.paragraphs.first.wordsOfJesusIds, equals(wjIds));
    });

    test('Word IDs and word count are identical with or without wj tags', () {
      const rawText =
          r'\wj “Let it be so now,”\wj* Jesus replied. \wj “It is fitting for us to fulfill all righteousness in this way.”\wj* Then John permitted Him.';
      final strippedText = rawText
          .replaceAll(r'\wj*', '')
          .replaceAll(RegExp(r'\\wj\s*'), '');

      final lineWithWj = UsfmLine(
        bookChapterVerse: 40003015,
        text: rawText,
        format: ParagraphFormat.p,
      );
      final lineWithoutWj = UsfmLine(
        bookChapterVerse: 40003015,
        text: strippedText,
        format: ParagraphFormat.p,
      );

      final wordsWithWj =
          UsfmParser.getWords(lineWithWj, 0).whereType<Word>().toList();
      final wordsWithoutWj =
          UsfmParser.getWords(lineWithoutWj, 0).whereType<Word>().toList();

      expect(wordsWithWj.length, equals(wordsWithoutWj.length));
      for (int i = 0; i < wordsWithWj.length; i++) {
        expect(wordsWithWj[i].id, equals(wordsWithoutWj[i].id));
        expect(wordsWithWj[i].text, equals(wordsWithoutWj[i].text));
      }
    });

    test('Footnotes inside wj span preserve wordsOfJesus across footnote', () {
      final line = UsfmLine(
        bookChapterVerse: 44001004,
        text:
            r'He commanded them: \wj “Do not leave Jerusalem,\f + \fr 1:4 \ft Footnote text\f* but wait for the gift.”\wj*',
        format: ParagraphFormat.p,
      );

      final wjIds = <int>{};
      final elements = UsfmParser.getWords(line, 0, wordsOfJesusIds: wjIds);
      final words = elements.whereType<Word>().toList();

      expect(words[0].text, equals('He'));
      expect(wjIds.contains(words[0].id), isFalse);
      expect(words[1].text, equals('commanded'));
      expect(wjIds.contains(words[1].id), isFalse);
      expect(words[2].text, equals('them:'));
      expect(wjIds.contains(words[2].id), isFalse);

      expect(words[3].text, equals('“Do'));
      expect(wjIds.contains(words[3].id), isTrue);
      expect(words[4].text, equals('not'));
      expect(wjIds.contains(words[4].id), isTrue);
      expect(words[5].text, equals('leave'));
      expect(wjIds.contains(words[5].id), isTrue);
      expect(words[6].text, equals('Jerusalem,'));
      expect(wjIds.contains(words[6].id), isTrue);

      // Footnote exists
      expect(elements.whereType<Footnote>().length, equals(1));

      // After footnote, words remain marked as Words of Jesus
      expect(words[7].text, equals('but'));
      expect(wjIds.contains(words[7].id), isTrue);
      expect(words[8].text, equals('wait'));
      expect(wjIds.contains(words[8].id), isTrue);
      expect(words[9].text, equals('for'));
      expect(wjIds.contains(words[9].id), isTrue);
      expect(words[10].text, equals('the'));
      expect(wjIds.contains(words[10].id), isTrue);
      expect(words[11].text, equals('gift.”'));
      expect(wjIds.contains(words[11].id), isTrue);
    });
  });

  group('UsfmWidget Words of Jesus Rendering', () {
    testWidgets('Renders wordsOfJesusStyle when provided and word is in wordsOfJesusIds', (tester) async {
      const wjRed = Color(0xFFB71C1C);
      const normalBlack = Color(0xFF000000);

      final lines = [
        UsfmLine(
          bookChapterVerse: 40003015,
          text: r'Jesus said, \wj “Follow Me.”\wj*',
          format: ParagraphFormat.p,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: UsfmWidget(
              verseLines: lines,
              selectionController: ScriptureSelectionController(),
              styleBuilder: (format) {
                return UsfmParagraphStyle.usfmDefaults(
                  format: format,
                  baseStyle: const TextStyle(color: normalBlack, fontSize: 16),
                  wordsOfJesusStyle: const TextStyle(color: wjRed, fontSize: 16),
                );
              },
            ),
          ),
        ),
      );

      final wordWidgets = tester.widgetList<WordWidget>(find.byType(WordWidget)).toList();
      expect(wordWidgets.length, equals(4));

      // "Jesus" -> normalBlack
      expect(wordWidgets[0].text, equals('Jesus'));
      expect(wordWidgets[0].style.color, equals(normalBlack));

      // "said," -> normalBlack
      expect(wordWidgets[1].text, equals('said,'));
      expect(wordWidgets[1].style.color, equals(normalBlack));

      // "“Follow" -> wjRed
      expect(wordWidgets[2].text, equals('“Follow'));
      expect(wordWidgets[2].style.color, equals(wjRed));

      // "Me.”" -> wjRed
      expect(wordWidgets[3].text, equals('Me.”'));
      expect(wordWidgets[3].style.color, equals(wjRed));
    });

    testWidgets('Renders baseStyle for all words when wordsOfJesusStyle is null', (tester) async {
      const normalBlack = Color(0xFF000000);

      final lines = [
        UsfmLine(
          bookChapterVerse: 40003015,
          text: r'Jesus said, \wj “Follow Me.”\wj*',
          format: ParagraphFormat.p,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: UsfmWidget(
              verseLines: lines,
              selectionController: ScriptureSelectionController(),
              styleBuilder: (format) {
                return UsfmParagraphStyle.usfmDefaults(
                  format: format,
                  baseStyle: const TextStyle(color: normalBlack, fontSize: 16),
                  // wordsOfJesusStyle is null (default)
                );
              },
            ),
          ),
        ),
      );

      final wordWidgets = tester.widgetList<WordWidget>(find.byType(WordWidget)).toList();
      for (final w in wordWidgets) {
        expect(w.style.color, equals(normalBlack));
      }
    });

    testWidgets(
      r'Composes \wj and \add styles with wordsOfJesusStyle on and off, collapsing uniform spans',
      (tester) async {
        const wjRed = Color(0xFFB71C1C);
        const normalBlack = Color(0xFF000000);
        final lines = [
          UsfmLine(
            bookChapterVerse: 40005015,
            text: r'\wj Neither \add do\add* \add forty-\add*two lamp\wj*).',
            format: ParagraphFormat.p,
          ),
        ];

        // 1. With wordsOfJesusStyle provided (red + italic for \add, red + upright for \wj)
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: UsfmWidget(
                verseLines: lines,
                selectionController: ScriptureSelectionController(),
                styleBuilder: (format) {
                  return UsfmParagraphStyle.usfmDefaults(
                    format: format,
                    baseStyle: const TextStyle(color: normalBlack, fontSize: 16),
                    wordsOfJesusStyle: const TextStyle(color: wjRed, fontSize: 16),
                  );
                },
              ),
            ),
          ),
        );

        var wordWidgets =
            tester.widgetList<WordWidget>(find.byType(WordWidget)).toList();
        expect(wordWidgets.map((w) => w.text).toList(), [
          'Neither',
          'do',
          'forty-two',
          'lamp).',
        ]);

        // "Neither" -> wjRed, upright
        expect(wordWidgets[0].style.color, equals(wjRed));
        expect(wordWidgets[0].style.fontStyle, isNot(FontStyle.italic));
        expect(wordWidgets[0].spans, isNull);

        // "do" -> wjRed + italic
        expect(wordWidgets[1].style.color, equals(wjRed));
        expect(wordWidgets[1].style.fontStyle, equals(FontStyle.italic));
        expect(wordWidgets[1].spans, isNull);

        // "forty-two" -> mixed spans: 'forty-' red+italic, 'two' red+upright
        expect(wordWidgets[2].spans, isNotNull);
        expect(wordWidgets[2].spans![0].text, equals('forty-'));
        expect(wordWidgets[2].spans![0].style?.color, equals(wjRed));
        expect(wordWidgets[2].spans![0].style?.fontStyle, equals(FontStyle.italic));
        expect(wordWidgets[2].spans![1].text, equals('two'));
        expect(wordWidgets[2].spans![1].style?.color, equals(wjRed));
        expect(wordWidgets[2].spans![1].style?.fontStyle, isNot(FontStyle.italic));

        // "lamp)." -> mixed spans: 'lamp' wjRed, ').' normalBlack
        expect(wordWidgets[3].spans, isNotNull);
        expect(wordWidgets[3].spans![0].text, equals('lamp'));
        expect(wordWidgets[3].spans![0].style?.color, equals(wjRed));
        expect(wordWidgets[3].spans![1].text, equals(').'));
        expect(wordWidgets[3].spans![1].style?.color, equals(normalBlack));

        // 2. With wordsOfJesusStyle == null: \add still italic with normalBlack,
        // and "lamp)." collapses to a single uniform WordWidget (spans == null)!
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: UsfmWidget(
                verseLines: lines,
                selectionController: ScriptureSelectionController(),
                styleBuilder: (format) {
                  return UsfmParagraphStyle.usfmDefaults(
                    format: format,
                    baseStyle: const TextStyle(color: normalBlack, fontSize: 16),
                    wordsOfJesusStyle: null,
                  );
                },
              ),
            ),
          ),
        );

        wordWidgets =
            tester.widgetList<WordWidget>(find.byType(WordWidget)).toList();
        expect(wordWidgets[0].style.color, equals(normalBlack));
        expect(wordWidgets[0].style.fontStyle, isNot(FontStyle.italic));

        // "do" -> normalBlack + italic
        expect(wordWidgets[1].style.color, equals(normalBlack));
        expect(wordWidgets[1].style.fontStyle, equals(FontStyle.italic));

        // "forty-two" -> still has spans because 'forty-' is italic and 'two' is upright
        expect(wordWidgets[2].spans, isNotNull);
        expect(wordWidgets[2].spans![0].style?.color, equals(normalBlack));
        expect(wordWidgets[2].spans![0].style?.fontStyle, equals(FontStyle.italic));
        expect(wordWidgets[2].spans![1].style?.color, equals(normalBlack));
        expect(wordWidgets[2].spans![1].style?.fontStyle, isNot(FontStyle.italic));

        // "lamp)." -> collapses to uniform WordWidget because both segments have identical style
        expect(wordWidgets[3].spans, isNull);
        expect(wordWidgets[3].style.color, equals(normalBlack));
        expect(wordWidgets[3].style.fontStyle, isNot(FontStyle.italic));
      },
    );

    testWidgets(
      r'Renders verse == 0 lines with both \wj and \add accurately without ID collision',
      (tester) async {
        const wjRed = Color(0xFFB71C1C);
        const normalBlack = Color(0xFF000000);
        final lines = [
          UsfmLine(
            bookChapterVerse: 40005000,
            text: r'Narration \wj Jesus \add added\add*\wj*',
            format: ParagraphFormat.p,
          ),
          UsfmLine(
            bookChapterVerse: 40005000,
            text: r'\add Outside\add* normal',
            format: ParagraphFormat.p,
          ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: UsfmWidget(
                verseLines: lines,
                selectionController: ScriptureSelectionController(),
                styleBuilder: (format) {
                  return UsfmParagraphStyle.usfmDefaults(
                    format: format,
                    baseStyle: const TextStyle(color: normalBlack, fontSize: 16),
                    wordsOfJesusStyle: const TextStyle(color: wjRed, fontSize: 16),
                  );
                },
              ),
            ),
          ),
        );

        final wordWidgets =
            tester.widgetList<WordWidget>(find.byType(WordWidget)).toList();
        expect(wordWidgets.every((w) => w.id == -1), isTrue);
        expect(wordWidgets.map((w) => w.text).toList(), [
          'Narration',
          'Jesus',
          'added',
          'Outside',
          'normal',
        ]);

        expect(wordWidgets[0].style.color, equals(normalBlack));
        expect(wordWidgets[0].style.fontStyle, isNot(FontStyle.italic));

        expect(wordWidgets[1].style.color, equals(wjRed));
        expect(wordWidgets[1].style.fontStyle, isNot(FontStyle.italic));

        expect(wordWidgets[2].style.color, equals(wjRed));
        expect(wordWidgets[2].style.fontStyle, equals(FontStyle.italic));

        expect(wordWidgets[3].style.color, equals(normalBlack));
        expect(wordWidgets[3].style.fontStyle, equals(FontStyle.italic));

        expect(wordWidgets[4].style.color, equals(normalBlack));
        expect(wordWidgets[4].style.fontStyle, isNot(FontStyle.italic));
      },
    );

    testWidgets(
      r'Renders multi-line \wj and \add across \b without bleeding into headings',
      (tester) async {
        const wjRed = Color(0xFFB71C1C);
        const normalBlack = Color(0xFF000000);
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
            text: r'they\add* now\wj*',
            format: ParagraphFormat.q2,
          ),
          UsfmLine(
            bookChapterVerse: 40005004,
            text: r'\wj Open',
            format: ParagraphFormat.q1,
          ),
          UsfmLine(
            bookChapterVerse: 40005004,
            text: 'Section Heading',
            format: ParagraphFormat.s1,
          ),
          UsfmLine(
            bookChapterVerse: 40005004,
            text: r'closed\wj*',
            format: ParagraphFormat.q2,
          ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: UsfmWidget(
                verseLines: lines,
                selectionController: ScriptureSelectionController(),
                styleBuilder: (format) {
                  return UsfmParagraphStyle.usfmDefaults(
                    format: format,
                    baseStyle: const TextStyle(color: normalBlack, fontSize: 16),
                    wordsOfJesusStyle: const TextStyle(color: wjRed, fontSize: 16),
                  );
                },
              ),
            ),
          ),
        );

        final wordWidgets =
            tester.widgetList<WordWidget>(find.byType(WordWidget)).toList();

        WordWidget byText(String text) =>
            wordWidgets.firstWhere((w) => w.text == text);

        expect(byText('Blessed').style.color, equals(wjRed));
        expect(byText('are').style.color, equals(wjRed));
        expect(byText('are').style.fontStyle, equals(FontStyle.italic));
        expect(byText('they').style.color, equals(wjRed));
        expect(byText('they').style.fontStyle, equals(FontStyle.italic));
        expect(byText('now').style.color, equals(wjRed));
        expect(byText('now').style.fontStyle, isNot(FontStyle.italic));

        // Heading must NOT inherit open \wj
        expect(byText('Section').style.color, equals(normalBlack));
        expect(byText('Heading').style.color, equals(normalBlack));

        // Continuing biblical line stays red
        expect(byText('Open').style.color, equals(wjRed));
        expect(byText('closed').style.color, equals(wjRed));
      },
    );
  });
}
