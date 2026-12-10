import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scripture/scripture.dart';
import 'package:scripture/usfm.dart';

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

    testWidgets(
      r'Defaults \add words and segments to italic when addedWordStyle is null',
      (tester) async {
        final lines = [
          UsfmLine(
            bookChapterVerse: 1001002,
            text: r'And \add it was\add* \add good\add*.',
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
                    baseStyle: const TextStyle(color: Color(0xFF000000), fontSize: 16),
                    // addedWordStyle intentionally omitted (null)
                  );
                },
              ),
            ),
          ),
        );

        final wordWidgets =
            tester.widgetList<WordWidget>(find.byType(WordWidget)).toList();
        expect(wordWidgets.map((w) => w.text).toList(), ['And', 'it', 'was', 'good.']);
        expect(wordWidgets[0].style.fontStyle, isNot(FontStyle.italic));
        expect(wordWidgets[1].style.fontStyle, equals(FontStyle.italic));
        expect(wordWidgets[2].style.fontStyle, equals(FontStyle.italic));
        expect(wordWidgets[3].spans, isNotNull);
        expect(wordWidgets[3].spans![0].text, equals('good'));
        expect(wordWidgets[3].spans![0].style?.fontStyle, equals(FontStyle.italic));
        expect(wordWidgets[3].spans![1].text, equals('.'));
        expect(wordWidgets[3].spans![1].style?.fontStyle, isNot(FontStyle.italic));
      },
    );

    testWidgets(
      r'Applies custom addedWordStyle override onto \add words and segments',
      (tester) async {
        const addedColor = Color(0xFF1565C0);
        final lines = [
          UsfmLine(
            bookChapterVerse: 1001002,
            text: r'And \add it\add* \add good\add*,',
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
                    baseStyle: const TextStyle(color: Color(0xFF000000), fontSize: 16),
                    addedWordStyle: const TextStyle(
                      color: addedColor,
                      fontWeight: FontWeight.w600,
                    ),
                  );
                },
              ),
            ),
          ),
        );

        final wordWidgets =
            tester.widgetList<WordWidget>(find.byType(WordWidget)).toList();
        expect(wordWidgets[1].style.color, equals(addedColor));
        expect(wordWidgets[1].style.fontWeight, equals(FontWeight.w600));
        expect(wordWidgets[2].spans, isNotNull);
        expect(wordWidgets[2].spans![0].style?.color, equals(addedColor));
        expect(wordWidgets[2].spans![0].style?.fontWeight, equals(FontWeight.w600));
        expect(wordWidgets[2].spans![1].style?.color, equals(const Color(0xFF000000)));
      },
    );

    testWidgets(
      r'Reverses italics for sub-word punctuation and verse == 0 in ParagraphFormat.d',
      (tester) async {
        final lines = [
          UsfmLine(
            bookChapterVerse: 19009000,
            text: r'To the tune \add of\add*, \add David\add*.',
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
        expect(wordWidgets.every((w) => w.id == -1), isTrue);

        // "of," -> "of" is normal (reversed from \d italic), "," is italic
        expect(wordWidgets[3].text, equals('of,'));
        expect(wordWidgets[3].spans, isNotNull);
        expect(wordWidgets[3].spans![0].text, equals('of'));
        expect(wordWidgets[3].spans![0].style?.fontStyle, equals(FontStyle.normal));
        expect(wordWidgets[3].spans![1].text, equals(','));
        expect(wordWidgets[3].spans![1].style?.fontStyle, equals(FontStyle.italic));

        // "David." -> "David" is normal, "." is italic
        expect(wordWidgets[4].text, equals('David.'));
        expect(wordWidgets[4].spans, isNotNull);
        expect(wordWidgets[4].spans![0].text, equals('David'));
        expect(wordWidgets[4].spans![0].style?.fontStyle, equals(FontStyle.normal));
        expect(wordWidgets[4].spans![1].text, equals('.'));
        expect(wordWidgets[4].spans![1].style?.fontStyle, equals(FontStyle.italic));
      },
    );

    testWidgets(
      r'Keeps footnote marker attached to \add word with trailing punctuation and strips \add inside footnote',
      (tester) async {
        String? tappedFootnote;
        final lines = [
          UsfmLine(
            bookChapterVerse: 1001005,
            text: r'The \add word\add*\f + \ft \add inner\add* note\f*, continues.',
            format: ParagraphFormat.p,
          ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: UsfmWidget(
                verseLines: lines,
                selectionController: ScriptureSelectionController(),
                onFootnoteTapped: (text) => tappedFootnote = text,
                styleBuilder: (format) {
                  return UsfmParagraphStyle.usfmDefaults(
                    format: format,
                    baseStyle: const TextStyle(fontSize: 16),
                  );
                },
              ),
            ),
          ),
        );

        final atomFinder = find.ancestor(
          of: find.byType(FootnoteWidget),
          matching: find.byType(TextAtomWidget),
        );
        expect(atomFinder, findsOneWidget);
        final textAtom = tester.widget<TextAtomWidget>(atomFinder);
        expect(textAtom.children.length, equals(3));
        expect((textAtom.children[0] as WordWidget).text, equals('word'));
        expect(
          (textAtom.children[0] as WordWidget).style.fontStyle,
          equals(FontStyle.italic),
        );
        expect((textAtom.children[1] as FootnoteWidget).marker, equals('*'));
        expect((textAtom.children[2] as WordWidget).text, equals(','));

        await tester.tap(find.byType(FootnoteWidget));
        expect(tappedFootnote, equals('inner note'));
      },
    );

    testWidgets(
      r'Renders localized British spelling \add favour\add* in italics',
      (tester) async {
        final lines = [
          UsfmLine(
            bookChapterVerse: 42001030,
            text: r'You have found \add favour\add* with God.',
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
                    baseStyle: const TextStyle(fontSize: 16),
                  );
                },
              ),
            ),
          ),
        );

        final favourWidget = tester.widget<WordWidget>(
          find.byWidgetPredicate((w) => w is WordWidget && w.text == 'favour'),
        );
        expect(favourWidget.style.fontStyle, equals(FontStyle.italic));
      },
    );

    testWidgets(
      'Mixed-span WordWidget supports layout, hit-testing, highlight geometry, and copy',
      (tester) async {
        final controller = ScriptureSelectionController();
        final lines = [
          UsfmLine(
            bookChapterVerse: 9013001,
            text: r'“\add Is\add* \add enemies\add*, \add forty-\add*two',
            format: ParagraphFormat.p,
          ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 400,
                height: 200,
                child: UsfmWidget(
                  verseLines: lines,
                  selectionController: controller,
                  highlights: const [
                    HighlightRange(
                      startId: 9013001000,
                      endId: 9013001002,
                      color: Color(0x44FFEB3B),
                    ),
                  ],
                  styleBuilder: (format) {
                    return UsfmParagraphStyle.usfmDefaults(
                      format: format,
                      baseStyle: const TextStyle(fontSize: 16),
                    );
                  },
                ),
              ),
            ),
          ),
        );

        final renderPassage =
            tester.renderObject(find.byType(PassageWidget)) as RenderPassage;

        for (final id in [9013001000, 9013001001, 9013001002]) {
          final geom = renderPassage.getWordGeometry(id);
          expect(geom, isNotNull);
          expect(geom!.rect.width, greaterThan(0));
          expect(geom.rect.height, greaterThan(0));
          expect(renderPassage.getWordAtOffset(geom.rect.center), equals(id));
        }

        controller.selectRange(9013001000, 9013001002);
        await tester.pump();
        expect(controller.getSelectedText(), equals('“Is enemies, forty-two'));
      },
    );
  });
}
