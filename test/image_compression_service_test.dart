import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:nba_markt/core/services/image_compression_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Uint8List fixture;

  setUpAll(() {
    // Deterministic textured, photograph-like landscape; no private image.
    final photo = img.Image(width: 1600, height: 1000, numChannels: 3);
    final random = Random(2319);
    for (var y = 0; y < photo.height; y++) {
      for (var x = 0; x < photo.width; x++) {
        final noise = random.nextInt(95);
        photo.setPixelRgb(x, y,
          (x ~/ 13 + noise).clamp(0, 255).toInt(),
          (y ~/ 7 + noise).clamp(0, 255).toInt(),
          ((x + y) ~/ 18 + noise).clamp(0, 255).toInt(),
        );
      }
    }
    fixture = img.encodePng(photo);
    expect(fixture.length, greaterThan(200 * 1024));
  });

  for (final (kind, maxBytes, maxDimension) in [
    (UploadImageKind.photo, 200 * 1024, 1440),
    (UploadImageKind.discoverThumbnail, 70 * 1024, 480),
    (UploadImageKind.ad, 100 * 1024, 1200),
  ]) {
    test('${kind.name} actual bytes, size, format and dimensions', () async {
      final result = await ImageCompressionService.preparePickedImage(
        XFile.fromData(fixture, name: 'synthetic.png', mimeType: 'image/png'),
        kind: kind,
      );
      expect(result.originalSizeBytes, fixture.length);
      expect(result.uploadSizeBytes, result.bytes.length);
      expect(result.uploadSizeBytes, lessThanOrEqualTo(maxBytes));
      expect(result.uploadSizeBytes, lessThan(result.originalSizeBytes));
      expect(result.contentType, 'image/jpeg');
      expect(result.bytes.sublist(0, 3), [0xff, 0xd8, 0xff]);
      final decoded = img.decodeJpg(result.bytes)!;
      expect(max(decoded.width, decoded.height), lessThanOrEqualTo(maxDimension));
      expect(decoded.width / decoded.height, closeTo(1.6, 0.02));
      // Exact synthetic measurement is available in CI logs for each policy.
      print('${kind.name}: ${fixture.length} -> ${result.bytes.length} bytes, ${decoded.width}x${decoded.height}');
    });
  }

  test('small transparent PNG becomes a valid JPEG without upscaling', () async {
    final transparent = img.Image(width: 64, height: 32, numChannels: 4);
    final result = await ImageCompressionService.prepareBytes(img.encodePng(transparent));
    final decoded = img.decodeJpg(result.bytes)!;
    expect(decoded.width, 64);
    expect(decoded.height, 32);
    expect(decoded.getPixel(0, 0).r, greaterThan(240));
    expect(decoded.getPixel(0, 0).g, greaterThan(240));
    expect(decoded.getPixel(0, 0).b, greaterThan(240));
  });

  test('empty, invalid and oversized inputs fail closed', () async {
    final check = throwsA(isA<ImagePreparationException>());
    await expectLater(ImageCompressionService.prepareBytes(Uint8List(0)), check);
    await expectLater(
      ImageCompressionService.prepareBytes(Uint8List.fromList([0xff, 0xd8, 0xff, 0])),
      check,
    );
    await expectLater(
      ImageCompressionService.prepareBytes(
        Uint8List(ImageCompressionService.maxInputBytes + 1),
      ),
      throwsA(isA<ImagePreparationException>().having(
        (e) => e.failure, 'failure', ImagePreparationFailure.tooLarge,
      )),
    );
  });
}
