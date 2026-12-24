import 'package:flutter_test/flutter_test.dart';
import 'package:craftai_studio_mobile/shared/widgets/image_upload_overlay.dart';

void main() {
  group('QA Regression Gates', () {
    test('ImageUploadTracker.pick completes cleanly even when OS picker takes > 450ms', () async {
      expect(ImageUploadTracker.isUploading.value, isFalse);

      final result = await ImageUploadTracker.pick<List<String>>(() async {
        // Simulate real iOS/Android gallery delay > 350ms overlay threshold
        await Future<void>.delayed(const Duration(milliseconds: 450));
        expect(ImageUploadTracker.isUploading.value, isTrue);
        return <String>['/tmp/sample_picked_photo.jpg'];
      });

      expect(result, equals(<String>['/tmp/sample_picked_photo.jpg']));
      expect(ImageUploadTracker.isUploading.value, isFalse);
      expect(ImageUploadTracker.active, isFalse);
    });

    test('ImageUploadTracker.pick blocks duplicate concurrent invocations', () async {
      final first = ImageUploadTracker.pick<String>(() async {
        await Future<void>.delayed(const Duration(milliseconds: 120));
        return 'first';
      });
      final second = ImageUploadTracker.pick<String>(() async => 'second');

      expect(await second, isNull);
      expect(await first, equals('first'));
      expect(ImageUploadTracker.active, isFalse);
    });
  });
}
