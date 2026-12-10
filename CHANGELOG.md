## 0.18.0 - 2026-12-10

- **Breaking:** Separate general and USFM layers across four barrel exports:
  - `package:scripture/scripture_core.dart` — Pure Dart, USFM-free core models (`Word`, `VerseNumber`, `Footnote`, `ParagraphElement`, `PassageElement`) and punctuation helpers.
  - `package:scripture/scripture.dart` — Flutter general text layout & selection engine (USFM-free; re-exports `scripture_core.dart`).
  - `package:scripture/usfm_core.dart` — Pure Dart USFM layer (`ParagraphFormat`, `UsfmLine`, `UsfmWord`, `UsfmWordSegment`, `UsfmParagraph`, `UsfmPassage`, `UsfmParser`; re-exports `scripture_core.dart`).
  - `package:scripture/usfm.dart` — Flutter USFM widgets and styling (`UsfmWidget`, `UsfmParagraphStyle`, `ScriptureLogic`; re-exports `usfm_core.dart`).
- Move `ParagraphFormat`, `UsfmParagraph`, `UsfmPassage`, `UsfmLine`, and `UsfmParser` into `lib/src/usfm/core/` (`usfm_core.dart`), and Flutter USFM integration into `lib/src/usfm/flutter/` (`usfm.dart`).
- Replace `Word.isAdded` / `Word.segments` / `WordSegment` on core `Word` with `UsfmWord` / `UsfmWordSegment` in `usfm_core.dart`.
- Thread inline `\wj` / `\add` marker state across consecutive biblical lines (while isolating headings) and store flags directly on `UsfmWord` / `UsfmWordSegment` so `verse == 0` / `id == -1` lines style accurately without ID collisions.

## 0.17.0 - 2026-12-09

- Support USFM `\add ... \add*` translator-added words with `Word.isAdded` and `WordSegment` sub-word runs (preserving `BBCCCVVVWWW` word IDs, punctuation spacing, and selection text).
- Add `addedWordStyle` to `UsfmParagraphStyle`, `usfmDefaults`, and `copyWith`, including composition inside `\wj` spans and reverse italics inside already-italic `\d` paragraphs.
- Add `spans` support to `WordWidget` and `RenderWord`.

## 0.16.0 - 2026-11-16

- Migrate to material_ui package.

## 0.15.0 - 2026-10-02

- Enable scrolling when selecting offscreen.

## 0.14.2 - 2026-09-24

- Another em dash space fix.

## 0.14.1 - 2026-09-22

- Fix em dash space.

## 0.14.0 - 2026-09-19

- Refactor words of Jesus implementation (USFM widgets only).

## 0.13.0 - 2026-09-19

- Support words of Jesus styling.

## 0.12.0 - 2026-09-14

- Make whitespace tapable.
- Support tapping the word before a footnote marker in section headers.

## 0.11.0 - 2026-09-11

- Fix verse highlighting issues.

## 0.10.0 - 2026-09-11

- Fix space after footnote before punctuation.

## 0.9.0 - 2026-09-08

- Support selecting the note icon.

## 0.8.0 - 2026-09-08

- Add selection handles to selection.

## 0.7.0 - 2026-09-05

- Change `HighlightRange` startId and endId to `int` for performance and consistency with word IDs.
- Add `NoteMarker` model and `NoteMarkerWidget` with expanded 44x44 dp hit testing.
- Add `highlights` and `noteMarkers` support to `UsfmWidget`.
- Add `onNoteTapped` and `onAmbiguousTapped` callbacks to `UsfmWidget`.
- Fix highlight double-blending / darker overlapping seams between stacked poetic lines in `ParagraphWidget`.

## 0.6.0 - 2026-09-04

- Fix missing footnote issue.
- Don't add vertical space between consecutive same title headings.
- Leave \fqa inline tags for downstream apps (for italics within footnotes).
- Center \qa text by default.
- Add tests.

## 0.5.0 - 2026-09-03

- Strip footnote ref tags.

## 0.4.0 - 2026-02-10

- Add RTL directionality support.

## 0.3.0 - 2026-01-29

- Fix paragraph meaning. 
- Add support for ms1 and ms2 tags.
- Add support for pi1 tags.
- Add support for mi tags.
- Add support for sp tags.

## 0.2.0 - 2026-01-28

- Add support for \p paragraph marker.

## 0.1.1 - 2025-12-06

- Move HighlightRange out of scripture_core because it has a dart:ui dependency.

## 0.1.0 - 2025-12-06

- **Initial release.**
- Added core rendering engine using custom `RenderBox` implementations (`PassageWidget`, `ParagraphWidget`, `WordWidget`).
- Added `UsfmWidget` for automatic parsing and rendering of USFM Bible data.
- Added `ScriptureSelectionController` for handling ID-based text selection across complex widget trees.
- Added support for interactive footnotes and verse numbers.
- Added `scripture_core` library exposing data models (`UsfmLine`, `ParagraphFormat`) for Dart-only usage (e.g., database generation tools).
- Implemented word-level interaction (tap, long-press, and drag selection).
- Added customizable styling via `UsfmParagraphStyle`.