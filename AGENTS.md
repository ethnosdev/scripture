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
