import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scripture/scripture.dart';
import 'package:scripture/scripture_core.dart';

void main() {
  group(r'UsfmWidget \add Tag Rendering', () {
    testWidgets(
      r'Renders nested \wj + \add, sub-word spans, and proper SpaceWidget spacing',
      (tester) async {
        const wjRed = Color(0xFFB71C1C);
        const normalBlack = Color(0xFF000000);

        final lines = [
          UsfmLine(
            bookChapterVerse: 40005015,
            text:
                r'\wj Look \add at\add* me,\wj* \add enemies\add*, and \add forty-\add*two',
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
                    wordsOfJesusStyle: const TextStyle(
                      color: wjRed,
                      fontSize: 16,
                    ),
                    addedWordStyle: const TextStyle(fontStyle: FontStyle.italic),
                  );
                },
              ),
            ),
          ),
        );

        final wordWidgets =
            tester.widgetList<WordWidget>(find.byType(WordWidget)).toList();
        expect(
          wordWidgets.map((w) => w.text).toList(),
          equals(['Look', 'at', 'me,', 'enemies,', 'and', 'forty-two']),
        );

        // "Look" -> wjRed, upright
        expect(wordWidgets[0].style.color, equals(wjRed));
        expect(wordWidgets[0].style.fontStyle, isNot(FontStyle.italic));
        expect(wordWidgets[0].spans, isNull);

        // "at" -> wjRed AND italic (inherited color from wordsOfJesusStyle)
        expect(wordWidgets[1].style.color, equals(wjRed));
        expect(wordWidgets[1].style.fontStyle, equals(FontStyle.italic));
        expect(wordWidgets[1].spans, isNull);

        // "me," -> wjRed, upright
        expect(wordWidgets[2].style.color, equals(wjRed));
        expect(wordWidgets[2].style.fontStyle, isNot(FontStyle.italic));

        // "enemies," -> mixed spans inside a single WordWidget
        expect(wordWidgets[3].spans, isNotNull);
        expect(wordWidgets[3].spans!.length, equals(2));
        expect(wordWidgets[3].spans![0].text, equals('enemies'));
        expect(
          wordWidgets[3].spans![0].style?.fontStyle,
          equals(FontStyle.italic),
        );
        expect(wordWidgets[3].spans![1].text, equals(','));
        expect(
          wordWidgets[3].spans![1].style?.fontStyle,
          isNot(FontStyle.italic),
        );

        // "forty-two" -> single WordWidget with mixed spans (no space inside)
        expect(wordWidgets[5].spans, isNotNull);
        expect(wordWidgets[5].spans!.length, equals(2));
        expect(wordWidgets[5].spans![0].text, equals('forty-'));
        expect(
          wordWidgets[5].spans![0].style?.fontStyle,
          equals(FontStyle.italic),
        );
        expect(wordWidgets[5].spans![1].text, equals('two'));
        expect(
          wordWidgets[5].spans![1].style?.fontStyle,
          isNot(FontStyle.italic),
        );

        // Verify RenderWord has spans and SpaceWidget is present between
        // "enemies," and "and" (and total spaces = 5 for 6 words).
        final renderWords = tester
            .renderObjectList<RenderWord>(find.byType(WordWidget))
            .toList();
        expect(renderWords[3].spans, isNotNull);
        expect(renderWords[5].spans, isNotNull);
        expect(find.byType(SpaceWidget), findsNWidgets(5));
      },
    );

    testWidgets(
      r'Reverses italics for \add inside already-italic ParagraphFormat.d',
      (tester) async {
        final lines = [
          UsfmLine(
            bookChapterVerse: 19009001,
            text: r'To the tune \add of\add* “The Death \add of the Son.”\add*',
            format: ParagraphFormat.d,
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
                    baseStyle: const TextStyle(
                      color: Color(0xFF000000),
                      fontSize: 16,
                    ),
                  );
                },
              ),
            ),
          ),
        );

        final wordWidgets =
            tester.widgetList<WordWidget>(find.byType(WordWidget)).toList();
        expect(
          wordWidgets.map((w) => w.text).toList(),
          equals(['To', 'the', 'tune', 'of', '“The', 'Death', 'of', 'the', 'Son.”']),
        );

        // Non-added words in \d are italic
        expect(wordWidgets[0].style.fontStyle, equals(FontStyle.italic));
        expect(wordWidgets[4].style.fontStyle, equals(FontStyle.italic));

        // Added words in \d flip back to normal (reverse italics)
        expect(wordWidgets[3].style.fontStyle, equals(FontStyle.normal));
        expect(wordWidgets[6].style.fontStyle, equals(FontStyle.normal));
        expect(wordWidgets[7].style.fontStyle, equals(FontStyle.normal));
        expect(wordWidgets[8].style.fontStyle, equals(FontStyle.normal));
      },
    );
  });
}
