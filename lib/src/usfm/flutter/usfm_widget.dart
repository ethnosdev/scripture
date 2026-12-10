import 'package:material_ui/material_ui.dart';
import 'package:scripture/scripture.dart';
import 'package:scripture/usfm_core.dart';

import 'usfm_paragraph_style.dart';

typedef FootnoteTapCallback = void Function(String footnoteText);
typedef AmbiguousTapCallback = void Function({
  required int wordId,
  required String footnoteText,
  required String noteId,
});
typedef UsfmStyleBuilder = UsfmParagraphStyle Function(ParagraphFormat format);

class UsfmWidget extends StatefulWidget {
  final List<UsfmLine> verseLines;
  final ScriptureSelectionController selectionController;
  final FootnoteTapCallback? onFootnoteTapped;
  final void Function(int wordId)? onWordTapped;
  final void Function(int wordId)? onSelectionRequested;
  final bool showHeadings;
  final bool showVerseNumbers;
  final UsfmStyleBuilder styleBuilder;
  final TextStyle? footnoteMarkerStyle;
  final Color? selectionColor;
  final Color? selectionHandleColor;
  final bool showSelectionHandles;
  final List<HighlightRange> highlights;
  final List<NoteMarker> noteMarkers;
  final NoteTapCallback? onNoteTapped;
  final AmbiguousTapCallback? onAmbiguousTapped;
  final TextStyle? noteMarkerStyle;
  final VoidCallback? onTapWhitespace;
  final bool enableAutoScroll;
  final EdgeInsets autoScrollEdgeInsets;

  const UsfmWidget({
    super.key,
    required this.verseLines,
    required this.selectionController,
    required this.styleBuilder,
    this.onFootnoteTapped,
    this.footnoteMarkerStyle,
    this.onWordTapped,
    this.onSelectionRequested,
    this.onTapWhitespace,
    this.showHeadings = true,
    this.showVerseNumbers = true,
    this.selectionColor,
    this.selectionHandleColor,
    this.showSelectionHandles = true,
    this.highlights = const [],
    this.noteMarkers = const [],
    this.onNoteTapped,
    this.onAmbiguousTapped,
    this.noteMarkerStyle,
    this.enableAutoScroll = true,
    this.autoScrollEdgeInsets = EdgeInsets.zero,
  });

  @override
  State<UsfmWidget> createState() => _UsfmWidgetState();
}

class _UsfmWidgetState extends State<UsfmWidget> {
  late UsfmPassage _passage;
  final Map<int, String> _wordFootnoteMap = {};

  @override
  void initState() {
    super.initState();
    _prepareContent();
  }

  @override
  void didUpdateWidget(covariant UsfmWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Only re-parse if the actual text lines have changed
    if (oldWidget.verseLines != widget.verseLines ||
        oldWidget.showHeadings != widget.showHeadings) {
      _prepareContent();
    }
  }

  void _prepareContent() {
    _passage = UsfmParser.parse(
      widget.verseLines,
      showHeadings: widget.showHeadings,
    );

    _wordFootnoteMap.clear();
    final Map<int, String> wordTextCache = {};

    for (final paragraph in _passage.paragraphs) {
      final elements = paragraph.content;
      final isBiblical = paragraph.format.isBiblicalText;

      for (int i = 0; i < elements.length; i++) {
        final current = elements[i];
        if (current is Word) {
          if (isBiblical && current.id >= 0) {
            wordTextCache[current.id] = current.text;
          }
          if (current.id >= 0 && i + 1 < elements.length) {
            final next = elements[i + 1];
            if (next is Footnote) {
              _wordFootnoteMap[current.id] = next.text;
              int j = i + 2;
              while (j < elements.length &&
                  elements[j] is Word &&
                  isPunctuation((elements[j] as Word).text)) {
                final punct = elements[j] as Word;
                if (punct.id >= 0) {
                  _wordFootnoteMap[punct.id] = next.text;
                }
                j++;
              }
            }
          }
        }
      }
    }

    widget.selectionController.setWordCache(wordTextCache);
  }

  @override
  Widget build(BuildContext context) {
    final wordNoteMap = {for (final m in widget.noteMarkers) m.wordId: m.id};

    return SelectableScripture(
      controller: widget.selectionController,
      handleColor: widget.selectionHandleColor,
      showHandles: widget.showSelectionHandles,
      enableAutoScroll: widget.enableAutoScroll,
      autoScrollEdgeInsets: widget.autoScrollEdgeInsets,
      onTapWhitespace: widget.onTapWhitespace,
      onWordTapped: (int wordId) {
        final hasFootnote = _wordFootnoteMap.containsKey(wordId);
        final hasNote = wordNoteMap.containsKey(wordId);

        if (hasFootnote && hasNote) {
          if (widget.onAmbiguousTapped != null) {
            widget.onAmbiguousTapped!(
              wordId: wordId,
              footnoteText: _wordFootnoteMap[wordId]!,
              noteId: wordNoteMap[wordId]!,
            );
          } else {
            widget.onFootnoteTapped?.call(_wordFootnoteMap[wordId]!);
          }
        } else if (hasFootnote) {
          widget.onFootnoteTapped?.call(_wordFootnoteMap[wordId]!);
        } else if (hasNote) {
          widget.onNoteTapped?.call(wordNoteMap[wordId]!);
        } else {
          widget.onWordTapped?.call(wordId);
        }
      },
      onSelectionRequested: widget.onSelectionRequested,
      child: PassageWidget(
        children: _buildParagraphWidgets(context, _passage.paragraphs),
      ),
    );
  }

  List<Widget> _buildParagraphWidgets(
    BuildContext context,
    List<UsfmParagraph> paragraphs,
  ) {
    final children = <Widget>[];
    final direction = Directionality.of(context);

    for (int i = 0; i < paragraphs.length; i++) {
      final paragraph = paragraphs[i];
      final prevParagraph = i > 0 ? paragraphs[i - 1] : null;
      final nextParagraph = i + 1 < paragraphs.length
          ? paragraphs[i + 1]
          : null;

      // 1. Get the complete style/layout definition
      final pStyle = widget.styleBuilder(paragraph.format);

      // 2. Build children using the style
      final pChildren = _getParagraphChildren(
        context,
        paragraph,
        pStyle,
        direction,
      );

      // 3. Handle spacing (b) or standard paragraph
      if (paragraph.format == ParagraphFormat.b) {
        _addSpacing(children);
        continue;
      }

      final isTitle = !paragraph.format.isBiblicalText;

      // Check if adjacent paragraphs are titles of the exact same style/format
      final isSameAsPrev =
          isTitle &&
          prevParagraph != null &&
          !prevParagraph.format.isBiblicalText &&
          prevParagraph.format == paragraph.format;

      final isSameAsNext =
          isTitle &&
          nextParagraph != null &&
          !nextParagraph.format.isBiblicalText &&
          nextParagraph.format == paragraph.format;

      // Add spacing before headers (skip if preceded by a title of the same style)
      if (isTitle && !isSameAsPrev) {
        _addSpacing(children);
      }

      // 4. Create Widget
      children.add(
        ParagraphWidget(
          selectionController: widget.selectionController,
          textAlign: pStyle.textAlign,
          firstLineIndent: pStyle.firstLineIndent,
          subsequentLinesIndent: pStyle.subsequentLinesIndent,
          selectable: pStyle.selectable,
          highlightColor:
              widget.selectionColor ??
              Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
          highlights: widget.highlights,
          children: pChildren,
        ),
      );

      // Add spacing after headers or qr (skip if followed by a title of the same style)
      final needsSpaceAfter = isTitle || paragraph.format == ParagraphFormat.qr;
      if (needsSpaceAfter && !isSameAsNext) {
        _addSpacing(children);
      }
    }
    return children;
  }

  void _addSpacing(List<Widget> children) {
    if (children.isEmpty || children.last is SizedBox) return;
    children.add(const SizedBox(height: 16.0));
  }

  List<Widget> _getParagraphChildren(
    BuildContext context,
    UsfmParagraph paragraph,
    UsfmParagraphStyle pStyle,
    TextDirection direction,
  ) {
    final widgets = <Widget>[];
    final elements = paragraph.content;

    // Use styles from the object
    final style = pStyle.textStyle;
    final wjStyle = pStyle.wordsOfJesusStyle;
    final addedStyle = pStyle.addedWordStyle;
    final verseStyle = pStyle.verseNumberStyle;
    TextStyle resolveRunStyle({
      required bool isWordsOfJesus,
      required bool isAdded,
    }) {
      final base = (isWordsOfJesus && wjStyle != null)
          ? style.merge(wjStyle)
          : style;
      if (!isAdded) return base;
      if (addedStyle != null) return base.merge(addedStyle);
      // Reverse italics inside already-italic paragraphs (e.g., \d titles)
      final toggled = base.fontStyle == FontStyle.italic
          ? FontStyle.normal
          : FontStyle.italic;
      return base.copyWith(fontStyle: toggled);
    }

    Widget buildWordWidget(Word word, VoidCallback? onTap) {
      if (word is! UsfmWord) {
        return WordWidget(
          text: word.text,
          id: word.id,
          style: style,
          onTap: onTap,
        );
      }
      final segments = word.segments;
      if (segments != null) {
        final resolvedStyles = [
          for (final seg in segments)
            resolveRunStyle(
              isWordsOfJesus: seg.isWordsOfJesus,
              isAdded: seg.isAdded,
            ),
        ];
        final firstStyle = resolvedStyles.first;
        final allSameStyle = resolvedStyles.every((s) => s == firstStyle);
        if (allSameStyle) {
          return WordWidget(
            text: word.text,
            id: word.id,
            style: firstStyle,
            onTap: onTap,
          );
        }
        return WordWidget(
          text: word.text,
          id: word.id,
          style: style,
          spans: [
            for (int s = 0; s < segments.length; s++)
              TextSpan(
                text: segments[s].text,
                style: resolvedStyles[s],
              ),
          ],
          onTap: onTap,
        );
      }
      return WordWidget(
        text: word.text,
        id: word.id,
        style: resolveRunStyle(
          isWordsOfJesus: word.isWordsOfJesus,
          isAdded: word.isAdded,
        ),
        onTap: onTap,
      );
    }
    final double spaceWidth = (style.fontSize ?? 14.0) * 0.28;
    final noteMap = {for (final m in widget.noteMarkers) m.wordId: m};
    final noteMarkerStyle = widget.noteMarkerStyle ??
        widget.footnoteMarkerStyle ??
        style.copyWith(
          color: Theme.of(context).colorScheme.primary,
          fontSize: (style.fontSize ?? 14.0) * 0.75,
        );

    VoidCallback? getWordTapCallback({
      required int wordId,
      String? footnoteText,
      String? noteId,
    }) {
      if (footnoteText == null && noteId == null) {
        return null;
      }
      return () {
        if (widget.selectionController.hasSelection) {
          widget.selectionController.clear();
          return;
        }
        if (footnoteText != null && noteId != null) {
          if (widget.onAmbiguousTapped != null) {
            widget.onAmbiguousTapped!(
              wordId: wordId,
              footnoteText: footnoteText,
              noteId: noteId,
            );
          } else {
            widget.onFootnoteTapped?.call(footnoteText);
          }
        } else if (footnoteText != null) {
          widget.onFootnoteTapped?.call(footnoteText);
        } else if (noteId != null) {
          widget.onNoteTapped?.call(noteId);
        }
      };
    }

    for (int i = 0; i < elements.length; i++) {
      final current = elements[i];
      Widget? atom;

      // Atom Logic (Verse+Word or Word+Footnote)
      if (current is VerseNumber &&
          i + 1 < elements.length &&
          elements[i + 1] is Word) {
        final next = elements[i + 1] as Word;
        final hasFootnote =
            i + 2 < elements.length && elements[i + 2] is Footnote;
        final footnote = hasFootnote ? elements[i + 2] as Footnote : null;
        final footnoteText = footnote?.text;
        final noteId = noteMap[next.id]?.id;
        final tapCallback = getWordTapCallback(
          wordId: next.id,
          footnoteText: footnoteText,
          noteId: noteId,
        );

        final atomChildren = <Widget>[];
        if (widget.showVerseNumbers) {
          atomChildren.add(
            VerseNumberWidget(
              number: current.number,
              style: verseStyle,
              padding: EdgeInsetsDirectional.only(end: 4.0).resolve(direction),
            ),
          );
        }
        atomChildren.add(buildWordWidget(next, tapCallback));

        if (footnote != null) {
          final footnoteStyle =
              widget.footnoteMarkerStyle ??
              style.copyWith(color: Theme.of(context).colorScheme.primary);
          atomChildren.add(
            FootnoteWidget(
              marker: '*',
              text: footnote.text,
              style: footnoteStyle,
              onTap: widget.onFootnoteTapped,
            ),
          );
          i++;

          while (i + 2 < elements.length &&
              elements[i + 2] is Word &&
              isPunctuation((elements[i + 2] as Word).text)) {
            final punct = elements[i + 2] as Word;
            atomChildren.add(buildWordWidget(punct, tapCallback));
            i++;
          }
        }

        if (noteId != null) {
          final note = noteMap[next.id]!;
          atomChildren.add(
            NoteMarkerWidget(
              id: note.id,
              marker: note.marker,
              icon: note.icon,
              style: noteMarkerStyle,
              onTap: widget.onNoteTapped,
            ),
          );
        }

        atom = TextAtomWidget(children: atomChildren);
        i++;
      } else if (current is Word &&
          i + 1 < elements.length &&
          elements[i + 1] is Footnote) {
        final next = elements[i + 1] as Footnote;
        final footnoteStyle =
            widget.footnoteMarkerStyle ??
            style.copyWith(color: Theme.of(context).colorScheme.primary);
        final noteId = noteMap[current.id]?.id;
        final tapCallback = getWordTapCallback(
          wordId: current.id,
          footnoteText: next.text,
          noteId: noteId,
        );
        final atomChildren = <Widget>[
          buildWordWidget(current, tapCallback),
          FootnoteWidget(
            marker: '*',
            text: next.text,
            style: footnoteStyle,
            onTap: widget.onFootnoteTapped,
          ),
        ];
        i++;

        while (i + 1 < elements.length &&
            elements[i + 1] is Word &&
            isPunctuation((elements[i + 1] as Word).text)) {
          final punct = elements[i + 1] as Word;
          atomChildren.add(buildWordWidget(punct, tapCallback));
          i++;
        }

        if (noteId != null) {
          final note = noteMap[current.id]!;
          atomChildren.add(
            NoteMarkerWidget(
              id: note.id,
              marker: note.marker,
              icon: note.icon,
              style: noteMarkerStyle,
              onTap: widget.onNoteTapped,
            ),
          );
        }
        atom = TextAtomWidget(children: atomChildren);
      } else if (current is Word) {
        final noteId = noteMap[current.id]?.id;
        final tapCallback = getWordTapCallback(
          wordId: current.id,
          footnoteText: null,
          noteId: noteId,
        );
        final atomChildren = <Widget>[
          buildWordWidget(current, tapCallback),
        ];
        if (noteId != null) {
          final note = noteMap[current.id]!;
          atomChildren.add(
            NoteMarkerWidget(
              id: note.id,
              marker: note.marker,
              icon: note.icon,
              style: noteMarkerStyle,
              onTap: widget.onNoteTapped,
            ),
          );
        }
        atom = TextAtomWidget(children: atomChildren);
      } else if (current is Footnote) {
        final footnoteStyle =
            widget.footnoteMarkerStyle ??
            style.copyWith(color: Theme.of(context).colorScheme.primary);
        final tapCallback = getWordTapCallback(
          wordId: -1,
          footnoteText: current.text,
          noteId: null,
        );
        final atomChildren = <Widget>[
          FootnoteWidget(
            marker: '*',
            text: current.text,
            style: footnoteStyle,
            onTap: widget.onFootnoteTapped,
          ),
        ];
        while (i + 1 < elements.length &&
            elements[i + 1] is Word &&
            isPunctuation((elements[i + 1] as Word).text)) {
          final punct = elements[i + 1] as Word;
          atomChildren.add(buildWordWidget(punct, tapCallback));
          i++;
        }
        atom = TextAtomWidget(children: atomChildren);
      } else if (current is VerseNumber) {
        if (widget.showVerseNumbers) {
          atom = TextAtomWidget(
            children: [
              VerseNumberWidget(number: current.number, style: verseStyle),
            ],
          );
        }
      }

      if (atom != null) {
        widgets.add(atom);
        // Spacing logic
        if (i + 1 < elements.length) {
          final next = elements[i + 1];
          final isPunct = next is Word && isPunctuation(next.text);
          final isCurrentPunct = current is Word &&
              (isPunctuation(current.text) || current.text.endsWith('—'));
          if (next is! Footnote && !isPunct && !isCurrentPunct) {
            widgets.add(SpaceWidget(width: spaceWidth));
          }
        }
      }
    }
    return widgets;
  }
}
