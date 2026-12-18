import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:craftai_studio_mobile/core/localization/app_translations.dart';

void main() {
  group('Localization (i18n) Parity Gate (rules.md §16)', () {
    test('All 4 locales (en, hi, pa, ur) have identical translation keys', () {
      final keys = AppTranslations().keys;
      expect(keys.keys, containsAll(<String>['en', 'hi', 'pa', 'ur']));

      final enKeys = keys['en']!.keys.toSet();
      for (final locale in <String>['hi', 'pa', 'ur']) {
        final localeKeys = keys[locale]!.keys.toSet();
        final missing = enKeys.difference(localeKeys);
        final extra = localeKeys.difference(enKeys);
        expect(
          missing,
          isEmpty,
          reason: 'Locale "$locale" is missing keys: $missing',
        );
        expect(
          extra,
          isEmpty,
          reason: 'Locale "$locale" has extra unmapped keys: $extra',
        );
        for (final entry in keys[locale]!.entries) {
          expect(
            entry.value.trim(),
            isNotEmpty,
            reason: 'Locale "$locale" has empty value for key "${entry.key}"',
          );
        }
      }
    });

    test('Every literal "...".tr key in lib/ exists in AppTranslations', () {
      final enKeys = AppTranslations().keys['en']!.keys.toSet();
      final libDir = Directory('lib');
      expect(libDir.existsSync(), isTrue);

      final literalTr = RegExp(r"'([^'\\]+)'\.tr\b");
      final missingInTranslations = <String>[];

      for (final entity in libDir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final content = entity.readAsStringSync();
        for (final match in literalTr.allMatches(content)) {
          final key = match.group(1)!;
          if (!enKeys.contains(key)) {
            missingInTranslations.add('${entity.path}: "$key"');
          }
        }
      }

      expect(
        missingInTranslations,
        isEmpty,
        reason:
            'Found .tr keys missing from AppTranslations:\n${missingInTranslations.join('\n')}',
      );
    });
  });
}
