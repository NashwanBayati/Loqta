import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nba_markt/core/widgets/startup_artwork.dart';

void main() {
  testWidgets('same artwork fits narrow phone and desktop without cropping',
      (tester) async {
    for (final size in [const Size(390, 844), const Size(1280, 720)]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(const MaterialApp(home: StartupArtwork()));
      await tester.pumpAndSettle();
      final image = tester.widget<Image>(find.byType(Image));
      expect((image.image as AssetImage).assetName, StartupArtwork.asset);
      expect(image.fit, BoxFit.contain);
      expect(tester.takeException(), isNull);
    }
    await tester.binding.setSurfaceSize(null);
  });
}
