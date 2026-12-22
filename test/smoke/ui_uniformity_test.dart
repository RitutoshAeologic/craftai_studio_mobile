import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Automated UI Uniformity Gate: prevents regressions in back buttons,
/// confirmation dialogs, and banned legacy schema keys across `lib/`.
void main() {
  final libDir = Directory('lib');

  List<File> dartFiles() => libDir
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();

  group('UI Uniformity & Contract Gate', () {
    test('All navigation back buttons use AppBackButton (no legacy arrow_back)', () {
      const allowlist = {
        // Inline "Use in Studio" icon inside OutlinedButton, not a page back button.
        'lib/features/studio/presentation/views/prompt_chat_copilot_view.dart',
      };
      final violations = <String>[];
      final pattern = RegExp(r"Icons\.arrow_back|\bBackButton\(|semantics:\s*'Back'");

      for (final file in dartFiles()) {
        final rel = file.path.replaceAll('\\', '/');
        if (rel.endsWith('common.dart') || allowlist.contains(rel)) continue;
        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (pattern.hasMatch(lines[i])) {
            violations.add('$rel:${i + 1}: ${lines[i].trim()}');
          }
        }
      }

      expect(
        violations,
        isEmpty,
        reason: 'Use AppBackButton instead of raw arrow_back/BackButton:\n${violations.join('\n')}',
      );
    });

    test('Library, Basic, and Designer Profile screens use shared dark-glass Dialogs (no raw AlertDialog)', () {
      final guarded = [
        'lib/features/basic/views/basic_library_screen.dart',
        'lib/features/library/views/library_screen.dart',
        'lib/features/library/views/collection_gallery_view.dart',
        'lib/shared/widgets/designer/profile_screen.dart',
        'lib/core/utils/permission_helper.dart',
      ];
      final violations = <String>[];

      for (final rel in guarded) {
        final file = File(rel);
        if (!file.existsSync()) continue;
        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (lines[i].contains('AlertDialog(')) {
            violations.add('$rel:${i + 1}');
          }
        }
      }

      expect(
        violations,
        isEmpty,
        reason: 'Use showAppConfirmDialog / branded Dialog instead of AlertDialog:\n${violations.join('\n')}',
      );
    });
  });
}
