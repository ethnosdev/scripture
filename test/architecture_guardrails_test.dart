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
