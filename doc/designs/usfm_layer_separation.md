# Design Doc: USFM Layer Separation & Guardrails

**Target Version:** `0.18.0` (breaking API cleanup permitted)  
**Status:** Ready for Implementation  
**Scope:** Reorganize `scripture` into strictly separated general and USFM layers, fix `verse == 0` / multi-line `\wj` & `\add` handling for downstream `bsb` requirements, and add automated guardrails so future agents cannot leak USFM concepts into the core or general layout engine.

---

## 1. Goal & Non-Goals

### Goal
1. **Eliminate all USFM leaks** from the general core (`lib/src/core/`) and general Flutter layout engine (`lib/src/flutter/`).
2. **Expose clean, layered public barrels**:
   - `package:scripture/scripture_core.dart` — Pure Dart, USFM-free core models & utilities.
   - `package:scripture/scripture.dart` — Flutter general text layout & selection engine (USFM-free).
   - `package:scripture/usfm_core.dart` — Pure Dart USFM models, `ParagraphFormat`, `UsfmLine`, and `UsfmParser`.
   - `package:scripture/usfm.dart` — Flutter USFM widget (`UsfmWidget`), styles (`UsfmParagraphStyle`), and helpers (`ScriptureLogic`).
3. **Satisfy every downstream `bsb` requirement** for `\add` (added words), `\wj` (Words of Jesus), reverse italics in `\d`, sub-word spans, footnotes, localization, and trimmed `verse == 0` playlist slices.
4. **Add defense-in-depth guardrails** (`test/architecture_guardrails_test.dart`, `AGENTS.md`, inline boundary comments, and a clear extension pattern) so cheaper/weaker coding agents cannot re-introduce USFM leaks.

### Non-Goals
- **Do NOT split into multiple pub packages yet** (consistent with `supplemental/splitting_packages.md`). Keep everything in the single `scripture` package and enforce the separation via directory structure, barrel exports, and automated tests.
- **Do NOT preserve backwards compatibility** for leaked symbols (`WordSegment`, `Word.isAdded`, `Word.segments`, `UsfmParagraph`/`UsfmPassage` in `scripture_core.dart`, or USFM exports in `scripture.dart`). Bump the package version to `0.18.0` and document migration in `CHANGELOG.md` and `README.md`.

---

## 2. Problem Statement & Leak Audit

### Current Leaks Found
1. **`lib/src/core/models.dart` — USFM `\add` fields on `Word`**:
   - `WordSegment`, `Word.isAdded`, and `Word.segments` live in `lib/src/core/models.dart`.
   - `Word` is a general text-layout model; it must not carry USFM-specific flags like `isAdded`.
2. **`lib/src/core/models.dart` — USFM passage models in core**:
   - `UsfmParagraph` (referencing `ParagraphFormat` and `wordsOfJesusIds`) and `UsfmPassage` live in `lib/src/core/models.dart`.
3. **`lib/src/core/paragraph_format.dart` — USFM marker enum in core**:
   - `ParagraphFormat` (`p`, `pi1`, `m`, `q1`, `q2`, `d`, `s1`, `s2`, `ms`, `qa`, `sp`, etc.) is a USFM paragraph marker taxonomy, not a general core concept.
4. **`lib/scripture.dart` — Mixed public barrel**:
   - Re-exports both general Flutter widgets (`WordWidget`, `ParagraphWidget`, `PassageWidget`, `SelectableScripture`) and USFM widgets/parsers (`UsfmWidget`, `UsfmParser`, `UsfmLine`, `UsfmParagraphStyle`, `ScriptureLogic`).
5. **`lib/src/flutter/usfm/usfm_line.dart` & `usfm_parser.dart` — Pure Dart files buried under `flutter/`**:
   - Neither `UsfmLine` nor `UsfmParser` imports Flutter, yet both live under `lib/src/flutter/usfm/`, preventing pure-Dart CLI/DB tools from importing the USFM parser without a Flutter dependency.
6. **Latent bug in `UsfmParser.getWords` (`verse == 0` / `-1` IDs)**:
   - Currently `wordsOfJesusIds` only records words when `currentId != -1`:
     ```dart
     if (hasWjText && currentId != -1) {
       wordsOfJesusIds?.add(currentId);
     }
     ```
   - On trimmed playlist lines where `bsb` sets `verse = 0` to suppress the verse number, `currentId` is `-1`, which silently drops `\wj` styling. Moving both `\add` and `\wj` flags directly onto `UsfmWord` / `UsfmWordSegment` fixes this completely.

### Already Clean (Keep General!)
- **`lib/src/flutter/word.dart` (`WordWidget`, `RenderWord`)**:
  - `WordWidget` accepts `final List<TextSpan>? spans;` alongside `final String text;`.
  - It uses standard Flutter `TextSpan` / `TextPainter` primitives and knows **nothing** about USFM, `\add`, or `\wj`.
  - Keeping `spans` on `WordWidget` allows any consumer (including `UsfmWidget`) to render sub-word mixed formatting with exact glyph metrics, hit-testing, highlight rectangles, and plain-text selection copy (`RenderWord.text`) without splitting a word into multiple widgets or shifting IDs.
- **All other general Flutter files in `lib/src/flutter/`**:
  - `footnote.dart`, `note_marker.dart`, `paragraph.dart`, `passage.dart`, `selectable_scripture.dart`, `selection_controller.dart`, `space_widget.dart`, `text_atom_widget.dart`, `verse_number.dart` contain zero USFM imports or concepts.

---

## 3. Target Package Architecture & Dependency DAG

### Directory & Barrel Layout

```text
lib/
├── scripture_core.dart          # Pure Dart, USFM-free
├── scripture.dart               # Flutter general layout & selection engine (USFM-free)
├── usfm_core.dart               # Pure Dart USFM models & parser (Flutter-free)
├── usfm.dart                    # Flutter USFM widget & styling (bridge layer)
└── src/
    ├── core/                    # Pure Dart, USFM-free
    │   ├── models.dart          # ParagraphElement, Word, VerseNumber, Footnote, PassageElement
    │   └── punctuation.dart     # isPunctuation()
    ├── flutter/                 # Flutter widgets/render objects, USFM-free
    │   ├── footnote.dart
    │   ├── note_marker.dart
    │   ├── paragraph.dart
    │   ├── passage.dart
    │   ├── selectable_scripture.dart
    │   ├── selection_controller.dart
    │   ├── space_widget.dart
    │   ├── text_atom_widget.dart
    │   ├── verse_number.dart
    │   └── word.dart
    └── usfm/
        ├── core/                # Pure Dart USFM layer (NO Flutter / dart:ui)
        │   ├── paragraph_format.dart
        │   ├── usfm_line.dart
        │   ├── usfm_models.dart
        │   └── usfm_parser.dart
        └── flutter/             # Flutter USFM integration
            ├── highlight_verse.dart
            ├── usfm_paragraph_style.dart
            └── usfm_widget.dart
```

*(Delete the old `lib/src/flutter/usfm/` directory completely after moving its files.)*

### Strict Dependency DAG

```text
          src/core/  (Pure Dart, USFM-free)
           /     \
          v       v
  src/flutter/   src/usfm/core/  (Pure Dart USFM)
          \       /
           v     v
       src/usfm/flutter/  (Flutter USFM bridge)
```

| Layer | Allowed Imports | Forbidden Imports |
| :--- | :--- | :--- |
| `lib/src/core/` | `dart:*`, `lib/src/core/` | `flutter`, `material_ui`, `dart:ui`, `src/flutter`, `src/usfm`, `scripture.dart`, `usfm*.dart` |
| `lib/src/flutter/` | `dart:*`, `flutter`, `material_ui`, `lib/src/core/`, `lib/src/flutter/` | `src/usfm`, `usfm*.dart` |
| `lib/src/usfm/core/` | `dart:*`, `lib/src/core/` (or `scripture_core.dart`), `lib/src/usfm/core/` | `flutter`, `material_ui`, `dart:ui`, `src/flutter`, `src/usfm/flutter`, `scripture.dart`, `usfm.dart` |
| `lib/src/usfm/flutter/` | `dart:*`, `flutter`, `material_ui`, `scripture.dart`, `scripture_core.dart`, `usfm_core.dart`, `src/core/`, `src/flutter/`, `src/usfm/` | *(none — this is the top bridge layer)* |

### Consumer Import Matrix
- **Pure-Dart non-USFM tools:** `import 'package:scripture/scripture_core.dart';`
- **Custom Flutter apps (non-USFM):** `import 'package:scripture/scripture.dart';`
- **Pure-Dart USFM DB/CLI tools:** `import 'package:scripture/usfm_core.dart';` (also re-exports `scripture_core.dart`)
- **Flutter USFM apps (`bsb`, `example`):**
  ```dart
  import 'package:scripture/scripture.dart';
  import 'package:scripture/usfm.dart';
  ```
  (`usfm.dart` re-exports `usfm_core.dart`, which re-exports `scripture_core.dart`.)

---

## 4. Downstream Requirements Matrix (`bsb` `\add` & `\wj` Specification)

Every requirement from `bsb` is satisfied by the design below:

| Requirement | How This Architecture Satisfies It |
| :--- | :--- |
| **Italics by default, optional override** | `UsfmParagraphStyle.usfmDefaults(...)` leaves `addedWordStyle` as `null`. In `UsfmWidget`, when `addedWordStyle == null`, added runs automatically toggle `FontStyle.italic` / `FontStyle.normal`. When `addedWordStyle != null`, `base.merge(addedWordStyle)` overrides it. |
| **Reverse italics in `ParagraphFormat.d`** | `UsfmParagraphStyle.usfmDefaults` sets `FontStyle.italic` on `ParagraphFormat.d`. Because `resolveRunStyle` checks `base.fontStyle == FontStyle.italic`, added words (and added sub-word segments) inside `\d` flip back to `FontStyle.normal`. |
| **Composition with `\wj ... \wj*`** | `UsfmWord` and `UsfmWordSegment` store **both** `isWordsOfJesus` and `isAdded`. `resolveRunStyle` first applies `wordsOfJesusStyle` (when `isWordsOfJesus && wjStyle != null`), then applies `addedWordStyle` (or italic toggle) on top—producing red + italic when `wordsOfJesusInRed` is on, and upright-color + italic when it is off. |
| **1 visible token = 1 `Word` (`BBCCCVVVWWW` ID)** | `UsfmParser.getWords` tokenizes on whitespace and footnotes, never splitting on `\add` or `\wj` tags. `UsfmWord extends Word`, so `whereType<Word>()` sees the exact same count, text, and `BBCCCVVVWWW` IDs whether tags are present or stripped. |
| **Sub-word mixed formatting** | Leading punctuation (`“\add Is\add*`, `(\add I,\add*`, `‘\add Can\add*`), trailing punctuation (`\add Noah\add*.`, `\add enemies\add*,`), and mid-word hyphens (`\add forty-\add*two`) stay inside a single `UsfmWord` with `List<UsfmWordSegment> segments`. `UsfmWidget` renders one `WordWidget(text: word.text, id: word.id, spans: [...])`. |
| **Standalone tags & `verse == 0` / `-1` IDs** | Standalone tags next to spaces produce zero `WordSegment`s and are skipped without consuming an ID or emitting `"add"`/`"add*"`. Because `\add` and `\wj` state live on `UsfmWord` / `UsfmWordSegment` instances instead of `word.id` maps, `id == -1` lines (headings, `\d` without `\v`, trimmed `verse == 0` playlist lines) never collide or lose `\add`/`\wj` styling. |
| **Selection, hit-testing, highlights & copy** | `RenderWord` lays out and paints `spans` via `TextPainter`, measuring exact glyph widths, while `RenderWord.text` holds the plain un-tagged string and `wordTextCache` stores `word.text` for `getSelectedText()`. |
| **Footnotes (`\f ... \f*`)** | Footnotes stay attached in the same `TextAtomWidget` as the preceding word and any following punctuation; `_extractUsfmFootnoteText` strips `\add` / `\add*` tags inside footnote text. |
| **Read-time British spelling (`BsbTextLocalizer`)** | Localized raw USFM lines (e.g., `\add favour\add*`) are parsed identically by `UsfmParser`. |
| **Playlist trimming (`trimPassageLines`)** | `UsfmParser.parse` threads `_InlineMarkerState(inWj, inAdd)` across consecutive biblical lines (resetting on non-biblical headings) and `UsfmWord` stores styling per instance, so trimmed slices starting/ending mid-`\wj` or mid-`\add` (including `verse == 0`) render accurately. |

---

## 5. Step-by-Step Implementation Instructions

Execute these steps **in exact order**. Do not improvise extra abstractions.

### Step 1: Clean Up `lib/src/core/models.dart`
Replace the entire contents of `lib/src/core/models.dart` with the USFM-free core models below:

```dart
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
```

### Step 2: Move Pure-Dart USFM Files to `lib/src/usfm/core/`
Create directory `lib/src/usfm/core/` and move these 3 files:
1. `git mv lib/src/core/paragraph_format.dart lib/src/usfm/core/paragraph_format.dart`
   - No internal content changes needed in `paragraph_format.dart`.
2. `git mv lib/src/flutter/usfm/usfm_line.dart lib/src/usfm/core/usfm_line.dart`
   - Update its import at line 1 from `import 'package:scripture/scripture_core.dart';` to:
     ```dart
     import 'paragraph_format.dart';
     ```
3. `git mv lib/src/flutter/usfm/usfm_parser.dart lib/src/usfm/core/usfm_parser.dart`
   - (Its contents will be updated in Step 4.)

### Step 3: Create `lib/src/usfm/core/usfm_models.dart`
Create `lib/src/usfm/core/usfm_models.dart` with this exact code:

```dart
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
```

### Step 4: Update `lib/src/usfm/core/usfm_parser.dart`
Replace `lib/src/usfm/core/usfm_parser.dart` with the implementation below. Key points:
- Imports only `../../core/models.dart`, `paragraph_format.dart`, `usfm_line.dart`, `usfm_models.dart`.
- Emits `UsfmWord` and `UsfmWordSegment` (keeping `segments == null` when all segments in a token have the same `(isAdded, isWordsOfJesus)` flags, and `List.unmodifiable(segments)` when mixed).
- Populates `wordsOfJesusIds` in `getWords(...)` whenever `currentId != -1`, **while still setting `isWordsOfJesus` on `UsfmWord` / `UsfmWordSegment` even when `currentId == -1`** (fixing `verse == 0` / `\d` lines).
- Threads `_InlineMarkerState` across consecutive biblical lines in `parse()` (including across `ParagraphFormat.b` blank lines, which can appear inside multi-line `\wj` poetry), while parsing non-biblical headings (`s1`, `s2`, `ms`, `ms1`, `ms2`, `mr`, `qa`, `sp`) with a fresh local state so a heading never leaks into or inherits from surrounding biblical speech.

```dart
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
```

### Step 5: Move Flutter USFM Files to `lib/src/usfm/flutter/`
Create `lib/src/usfm/flutter/`, move the remaining 3 files from `lib/src/flutter/usfm/`, and **remove `lib/src/flutter/usfm/`**:

1. `git mv lib/src/flutter/usfm/usfm_paragraph_style.dart lib/src/usfm/flutter/usfm_paragraph_style.dart`
   - Update imports at lines 1-2 to:
     ```dart
     import 'package:flutter/widgets.dart';
     import '../core/paragraph_format.dart';
     ```
2. `git mv lib/src/flutter/usfm/highlight_verse.dart lib/src/usfm/flutter/highlight_verse.dart`
   - Update imports at lines 1-2 to:
     ```dart
     import '../../core/models.dart';
     import '../../flutter/selection_controller.dart';
     import '../core/paragraph_format.dart';
     import '../core/usfm_line.dart';
     import '../core/usfm_parser.dart';
     ```
3. `git mv lib/src/flutter/usfm/usfm_widget.dart lib/src/usfm/flutter/usfm_widget.dart`
   - Update imports at lines 1-3 to:
     ```dart
     import 'package:material_ui/material_ui.dart';
     import 'package:scripture/scripture.dart';
     import 'package:scripture/usfm_core.dart';

     import 'usfm_paragraph_style.dart';
     ```
   - Update `_prepareContent()` so `-1` IDs (e.g. headings, `\d` without `\v`, `verse == 0` playlist lines) never overwrite each other in `wordTextCache` or `_wordFootnoteMap`:
     ```dart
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
     ```
     *(Note: Section-header footnotes with `id == -1` still trigger `onFootnoteTapped` when tapped because `WordWidget.onTap` receives `tapCallback` directly inside `_getParagraphChildren`.)*
   - Replace `baseWordStyle`, `resolveAddedStyle`, and `buildWordWidget` inside `_getParagraphChildren` with:
     ```dart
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
     ```
   - Verify `lib/src/flutter/usfm/` no longer exists (`rmdir` if empty).

### Step 6: Add Boundary Comment to `lib/src/flutter/word.dart`
Add this header comment at line 1 of `lib/src/flutter/word.dart`, and document `spans`:
```dart
// ARCHITECTURE BOUNDARY: General word widget and render object.
// Must remain USFM-agnostic. Never add USFM flags (like isAdded or isWordsOfJesus)
// or import src/usfm/ here. Sub-word rich styling belongs in [spans].
```
And on `WordWidget.spans`:
```dart
  /// Optional styled sub-runs for mixed formatting within a single word.
  ///
  /// When provided, [RenderWord] paints these spans instead of a single uniform
  /// [text] span, while [text] remains the plain un-styled string for selection
  /// and inspection.
  final List<TextSpan>? spans;
```

### Step 7: Update and Add the 4 Barrel Files

1. **`lib/scripture_core.dart`** (pure Dart, USFM-free):
   ```dart
   library;

   export 'src/core/models.dart';
   export 'src/core/punctuation.dart';
   ```

2. **`lib/scripture.dart`** (Flutter general layout & selection engine, USFM-free):
   ```dart
   library;

   export 'scripture_core.dart';
   export 'src/flutter/footnote.dart';
   export 'src/flutter/note_marker.dart';
   export 'src/flutter/paragraph.dart';
   export 'src/flutter/passage.dart';
   export 'src/flutter/selectable_scripture.dart';
   export 'src/flutter/selection_controller.dart';
   export 'src/flutter/space_widget.dart';
   export 'src/flutter/text_atom_widget.dart';
   export 'src/flutter/verse_number.dart';
   export 'src/flutter/word.dart';
   ```

3. **`lib/usfm_core.dart`** (new file — pure Dart USFM layer):
   ```dart
   library;

   export 'scripture_core.dart';
   export 'src/usfm/core/paragraph_format.dart';
   export 'src/usfm/core/usfm_line.dart';
   export 'src/usfm/core/usfm_models.dart';
   export 'src/usfm/core/usfm_parser.dart';
   ```

4. **`lib/usfm.dart`** (new file — Flutter USFM layer):
   ```dart
   library;

   export 'usfm_core.dart';
   export 'src/usfm/flutter/highlight_verse.dart';
   export 'src/usfm/flutter/usfm_paragraph_style.dart';
   export 'src/usfm/flutter/usfm_widget.dart';
   ```

### Step 8: Update `example/`, `pubspec.yaml`, `README.md`, and `CHANGELOG.md`
1. **`example/lib/main.dart`**: Replace lines 2-3:
   ```dart
   import 'package:scripture/scripture.dart';
   import 'package:scripture/usfm.dart';
   ```
2. **`pubspec.yaml`**: Bump `version: 0.17.0` → `version: 0.18.0`.
3. **`CHANGELOG.md`**: Add a `## 0.18.0` entry documenting:
   - Breaking separation of barrels: `scripture_core.dart` & `scripture.dart` are now strictly USFM-free; USFM models/parser live in `usfm_core.dart` and Flutter USFM widgets/styles live in `usfm.dart`.
   - Moved `ParagraphFormat`, `UsfmParagraph`, `UsfmPassage`, `UsfmLine`, and `UsfmParser` to `src/usfm/core/` (`usfm_core.dart`).
   - Replaced `Word.isAdded` / `Word.segments` / `WordSegment` on core `Word` with `UsfmWord` / `UsfmWordSegment` in `usfm_core.dart`.
   - Carried inline `\wj` / `\add` state across consecutive biblical lines and fixed `verse == 0` / `id == -1` styling for both `\wj` and `\add`.
4. **`README.md`**: Update the import snippets (`package:scripture/scripture.dart` + `package:scripture/usfm.dart`) and the Architecture section to show the 4 barrels (`scripture_core.dart`, `scripture.dart`, `usfm_core.dart`, `usfm.dart`).

### Step 9: Update Existing Tests & Add Comprehensive Coverage

#### A. Update Imports in Existing Tests
Replace `import 'package:scripture/scripture_core.dart';` with `import 'package:scripture/usfm.dart';` (alongside `package:scripture/scripture.dart`) in:
- `test/added_words_test.dart`
- `test/footnote_punctuation_test.dart`
- `test/highlight_and_note_test.dart`
- `test/section_header_footnote_test.dart`
- `test/usfm_parser_test.dart`
- `test/verse_number_padding_test.dart`
- `test/verse_selection_test.dart`
- `test/words_of_jesus_test.dart`

*(Leave `test/selectable_scripture_test.dart` and `test/paragraph_layout_test.dart` USFM-free.)*

#### B. Update `test/usfm_parser_test.dart` Assertions
- Update `\add` parser tests to check `words[i] is UsfmWord`, `UsfmWord.isAdded`, `UsfmWord.isWordsOfJesus`, and `UsfmWordSegment` (instead of `Word.isAdded` / `WordSegment`).

#### C. Add New Tests for All Downstream `bsb` Requirements
Add unit & widget tests in `test/added_words_test.dart`, `test/usfm_parser_test.dart`, and `test/words_of_jesus_test.dart` covering every case below:
1. **Default italics without `addedWordStyle`**: `UsfmParagraphStyle.usfmDefaults(...)` with `addedWordStyle: null` renders `\add` words and sub-word segments in `FontStyle.italic`.
2. **`addedWordStyle` override**: Passing custom `addedWordStyle` (e.g., custom color or weight) merges onto `\add` words and segments.
3. **Reverse italics in `ParagraphFormat.d`**:
   - Whole words and sub-word punctuation (`\add of\add*,`) inside `\d` flip back to `FontStyle.normal`.
   - Works identically when `line.verse == 0` (`id == -1`).
4. **Composition with `\wj ... \wj*`**:
   - When `wordsOfJesusStyle` is provided (red), `\wj ... \add word\add* ... \wj*` renders red + italic, while non-added `\wj` words stay red + upright.
   - When `wordsOfJesusStyle` is `null` (`wordsOfJesusInRed` off), `\add` words inside `\wj` still render italic with normal text color.
   - Sub-word punctuation/hyphens inside `\wj` (e.g., `\wj \add forty-\add*two\wj*` and `\wj lamp\wj*).`): verify spans only appear when styles actually differ, and collapse to a single uniform `WordWidget` when `wordsOfJesusStyle == null` and `isAdded == false`.
5. **`verse == 0` & heading `id == -1` lines (no ID collision)**:
   - Multiple `verse == 0` lines containing both `\wj` and `\add` (e.g., trimmed playlist start line) all get `word.id == -1`, yet `\wj` renders red, `\add` renders italic, and `\wj`+`\add` renders red + italic—with no cross-word bleeding.
6. **Multi-line & trimmed playlist slices**:
   - `\wj` or `\add` opened on one line (`q1`) and closed on a later line (`q2`, even across a `ParagraphFormat.b` blank line) styles words across all spanned lines.
   - Non-biblical headings (`s1`) between lines do not inherit an unclosed `\wj` or `\add`.
   - Trimmed slice starting mid-`\wj` / mid-`\add` renders cleanly without emitting literal `"wj"`, `"wj*"`, `"add"`, or `"add*"`.
7. **Standalone tags & footnotes**:
   - Standalone tags next to spaces (`\add  word \add*`, `\add\f + \ft note\f*\add*`) emit zero literal tag tokens and preserve `BBCCCVVVWWW` IDs.
   - Footnotes inside/adjacent to `\add` (including trailing punctuation after `\f*`, e.g. `\add word\add*\f + \ft \add inner\add* note\f*,`) keep the footnote marker attached in `TextAtomWidget` and strip `\add` / `\add*` from `Footnote.text`.
8. **Localized British spelling**:
   - Parsing `\add favour\add*` produces identical word IDs and italic styling as `\add favor\add*`.
9. **Mixed-span `WordWidget` layout, hit-testing, highlight & copy**:
   - Verify `RenderPassage.getWordAtOffset`, `RenderPassage.getWordGeometry`, and `ScriptureSelectionController.getSelectedText()` work accurately on a mixed-span `WordWidget` (e.g. `“Is`, `enemies,`, `forty-two`) with no stray space inserted.

---

## 6. Preventing Future USFM Leaks (Defense in Depth)

Because weaker/cheaper agents tend to follow the shortest path—adding a boolean field onto `Word` or importing `ParagraphFormat` into `core`—implement **all four** guardrails below:

### Guardrail 1: Automated Architecture Guardrail Test (`test/architecture_guardrails_test.dart`)
Create `test/architecture_guardrails_test.dart` so `flutter test` immediately fails with an explanatory message if any agent violates layer boundaries.

```dart
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String stripDartComments(String source) {
    // Strip block comments and line comments (matching lines starting with //
    // or /// so string literals containing patterns are preserved).
    var stripped = source.replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '');
    stripped = stripped.replaceAll(
      RegExp(r'^\s*//.*$', multiLine: true),
      '',
    );
    return stripped;
  }

  List<String> extractImportExportUris(String source) {
    final uris = <String>[];
    final directiveRegex = RegExp(
      r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''',
      multiLine: true,
    );
    for (final match in directiveRegex.allMatches(source)) {
      uris.add(match.group(1)!);
    }
    return uris;
  }

  List<File> dartFilesIn(String dirPath) {
    final dir = Directory(dirPath);
    expect(dir.existsSync(), isTrue, reason: 'Expected directory $dirPath to exist');
    return dir
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();
  }

  group('Architecture Guardrails', () {
    test('Legacy lib/src/flutter/usfm/ directory must not exist', () {
      expect(
        Directory('lib/src/flutter/usfm').existsSync(),
        isFalse,
        reason: 'USFM files belong in lib/src/usfm/core/ and lib/src/usfm/flutter/.',
      );
    });

    test('lib/src/core/ and lib/scripture_core.dart have no Flutter or USFM imports', () {
      final files = [
        File('lib/scripture_core.dart'),
        ...dartFilesIn('lib/src/core'),
      ];
      for (final file in files) {
        final code = stripDartComments(file.readAsStringSync());
        for (final uri in extractImportExportUris(code)) {
          expect(
            uri.contains('flutter') ||
                uri.contains('material_ui') ||
                uri == 'dart:ui',
            isFalse,
            reason: '${file.path} must stay pure Dart, found import/export "$uri".',
          );
          expect(
            uri.contains('usfm') || uri.contains('scripture.dart'),
            isFalse,
            reason:
                '${file.path} is core and must not import/export USFM ("$uri"). '
                'Put USFM models in lib/src/usfm/core/usfm_models.dart.',
          );
        }
      }
    });

    test('lib/src/flutter/ and lib/scripture.dart never import/export USFM', () {
      final files = [
        File('lib/scripture.dart'),
        ...dartFilesIn('lib/src/flutter'),
      ];
      for (final file in files) {
        final code = stripDartComments(file.readAsStringSync());
        for (final uri in extractImportExportUris(code)) {
          expect(
            uri.contains('usfm'),
            isFalse,
            reason:
                '${file.path} belongs to the USFM-free layout engine and must not '
                'import/export "$uri". Put USFM rendering in lib/src/usfm/flutter/.',
          );
        }
      }
    });

    test('lib/src/usfm/core/ and lib/usfm_core.dart stay pure Dart (no Flutter)', () {
      final files = [
        File('lib/usfm_core.dart'),
        ...dartFilesIn('lib/src/usfm/core'),
      ];
      for (final file in files) {
        final code = stripDartComments(file.readAsStringSync());
        for (final uri in extractImportExportUris(code)) {
          expect(
            uri.contains('flutter') ||
                uri.contains('material_ui') ||
                uri == 'dart:ui' ||
                uri.contains('scripture.dart') ||
                uri.contains('usfm.dart'),
            isFalse,
            reason:
                '${file.path} is pure-Dart USFM core and must not depend on Flutter ("$uri").',
          );
        }
      }
    });

    test('lib/src/core/ and lib/src/flutter/ contain no USFM identifiers or tags', () {
      final forbiddenPatterns = <RegExp>[
        RegExp(r'\busfm\b', caseSensitive: false),
        RegExp(r'\bisAdded\b'),
        RegExp(r'\baddedWord\w*\b'),
        RegExp(r'\bwordsOfJesus\w*\b'),
        RegExp(r'\bisWordsOfJesus\b'),
        RegExp(r'\bParagraphFormat\b'),
        RegExp(r'\\(?:add|wj|nd|fqa)\b'),
      ];

      final files = [
        File('lib/scripture_core.dart'),
        File('lib/scripture.dart'),
        ...dartFilesIn('lib/src/core'),
        ...dartFilesIn('lib/src/flutter'),
      ];

      for (final file in files) {
        final code = stripDartComments(file.readAsStringSync());
        for (final pattern in forbiddenPatterns) {
          expect(
            pattern.hasMatch(code),
            isFalse,
            reason:
                '${file.path} contains USFM-specific symbol matching ${pattern.pattern}. '
                'USFM concepts belong in lib/src/usfm/core/ or lib/src/usfm/flutter/.',
          );
        }
      }
    });

    test('lib/src/core/models.dart keeps Word minimal (only text and id)', () {
      final code = stripDartComments(
        File('lib/src/core/models.dart').readAsStringSync(),
      );
      final classNames = RegExp(r'class\s+(\w+)')
          .allMatches(code)
          .map((m) => m.group(1)!)
          .toList();
      expect(
        classNames,
        equals([
          'ParagraphElement',
          'Word',
          'VerseNumber',
          'Footnote',
          'PassageElement',
        ]),
      );

      final wordBlock = RegExp(r'class\s+Word\s+extends\s+ParagraphElement\s*\{([\s\S]*?)\n\}')
          .firstMatch(code)
          ?.group(1);
      expect(wordBlock, isNotNull);
      final fields = RegExp(r'final\s+[^;]+;')
          .allMatches(wordBlock!)
          .map((m) => m.group(0)!.trim())
          .toList();
      expect(fields, equals(['final String text;', 'final int id;']));
    });
  });
}
```

### Guardrail 2: Repository-Level `AGENTS.md`
Create `/AGENTS.md` at the repository root so every coding agent reads the rules before editing:

```markdown
# Agent Guidelines for `scripture`

## Architecture & Strict Layer Boundaries

This package is organized into 4 layers with a strict one-way dependency DAG:

1. `lib/src/core/` (exported by `lib/scripture_core.dart`)
   - Pure Dart, **USFM-free**.
   - Never import Flutter, `material_ui`, `dart:ui`, or anything from `src/flutter/` or `src/usfm/`.
   - Never add USFM-specific fields (e.g., `isAdded`, `isWordsOfJesus`, `ParagraphFormat`) to `Word` or other core models.
2. `lib/src/flutter/` (exported by `lib/scripture.dart`)
   - General Flutter text layout & selection widgets (`WordWidget`, `ParagraphWidget`, `PassageWidget`, `TextAtomWidget`, `SelectableScripture`, `ScriptureSelectionController`).
   - **USFM-free.** Never import `src/usfm/` or `usfm*.dart`.
   - Extend general widgets only with general Flutter primitives (e.g., `WordWidget.spans` takes `List<TextSpan>?`, not USFM flags).
3. `lib/src/usfm/core/` (exported by `lib/usfm_core.dart`)
   - Pure Dart USFM models, `ParagraphFormat`, `UsfmLine`, and `UsfmParser`.
   - Never import Flutter, `material_ui`, `dart:ui`, or `src/flutter/`.
4. `lib/src/usfm/flutter/` (exported by `lib/usfm.dart`)
   - Flutter USFM bridge (`UsfmWidget`, `UsfmParagraphStyle`, `ScriptureLogic`).
   - Connects `usfm_core.dart` to `scripture.dart`.

## Where to Put New Features

| Task | Put Code Here |
| :--- | :--- |
| Add a new USFM inline marker (e.g., `\nd`, `\sc`, `\qs`) | `lib/src/usfm/core/usfm_models.dart`, `usfm_parser.dart`, `lib/src/usfm/flutter/usfm_paragraph_style.dart`, `usfm_widget.dart` |
| Add a new USFM paragraph marker | `lib/src/usfm/core/paragraph_format.dart`, `usfm_parser.dart`, `lib/src/usfm/flutter/usfm_paragraph_style.dart` |
| Add general rich-text or layout capability | `lib/src/flutter/` using standard Flutter types (`TextStyle`, `TextSpan`, `EdgeInsets`) |

## Required Verification

Always run both before finishing:
```sh
flutter analyze
flutter test
```
`test/architecture_guardrails_test.dart` enforces the layer boundaries above. Do not weaken or bypass it.
```

### Guardrail 3: Inline `ARCHITECTURE BOUNDARY` Comments on Trap Files
Place explicit 3–4 line comments at the top of the files agents are most tempted to modify (`lib/src/core/models.dart`, `lib/src/flutter/word.dart`, `lib/src/usfm/core/usfm_models.dart`) as specified in Steps 1, 3, and 6.

### Guardrail 4: Paved Extension Path (Example: Adding `\nd` Small-Caps)
Documenting a clean extension path makes doing the right thing easier than hacking `core`:
1. Add `final bool isNameOfDeity;` to `UsfmWordSegment` and `UsfmWord` in `lib/src/usfm/core/usfm_models.dart`.
2. Track `bool inNd = false;` in `_InlineMarkerState` in `lib/src/usfm/core/usfm_parser.dart`.
3. Add `final TextStyle? nameOfDeityStyle;` to `UsfmParagraphStyle` in `lib/src/usfm/flutter/usfm_paragraph_style.dart`.
4. Handle `isNameOfDeity` inside `resolveRunStyle(...)` in `lib/src/usfm/flutter/usfm_widget.dart`, passing the resulting `TextSpan`s into `WordWidget.spans` — **zero changes to `src/core/` or `src/flutter/`**.

---

## 7. Verification Checklist & Pitfalls

### Commands to Run After Implementation
```sh
flutter analyze
flutter test
cd example && flutter analyze
```
All three must exit `0` with zero warnings, errors, or skipped tests.

### Pitfalls to Watch Out For
1. **Comment stripping in `architecture_guardrails_test.dart`**: Header `ARCHITECTURE BOUNDARY` comments in `models.dart` and `word.dart` mention terms like `"USFM"` and `"isAdded"` as negative examples. Verify `stripDartComments` removes them before the identifier scan runs so the guardrail test does not false-positive on its own warnings.
2. **Do NOT reset `_InlineMarkerState` on `ParagraphFormat.b`**: Blank vertical space lines (`\b`) can occur in the middle of a multi-line `\wj` poetry speech. Only reset/isolate state for non-biblical headings (`s1`, `s2`, `ms`, `ms1`, `ms2`, `mr`, `qa`, `sp`).
3. **Preserve section-header footnote taps (`id == -1`)**: Guarding `_wordFootnoteMap[current.id]` with `current.id >= 0` prevents `-1` key collisions in `_prepareContent()`, while `WordWidget.onTap` in `_getParagraphChildren` still attaches `tapCallback` directly to the word before an inline/cross-reference footnote even when `id == -1`. Keep both working (verified by `test/section_header_footnote_test.dart`).
4. **Remove `lib/src/flutter/usfm/` completely**: Verify no duplicate `.dart` files remain in the old directory after moving to `lib/src/usfm/`.
5. **Check `test/paragraph_layout_test.dart`**: It imports internal `package:scripture/src/flutter/*.dart` files directly; make sure it still compiles and passes untouched.
