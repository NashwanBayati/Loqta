import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const fixtureCaptureKey = ValueKey('marketplace-fixture-capture');
Widget captureRoot(Widget child) =>
    RepaintBoundary(key: fixtureCaptureKey, child: child);

/// Opt-in screenshots are only from injected fictional widget fixtures.
/// No live Firebase account, user data or external image request is used here.
Future<void> captureFixture(WidgetTester tester, String name) async {
  if (Platform.environment['LOQTA_CAPTURE_UI_FIXTURES'] != '1') return;
  try {
    await tester.runAsync(() async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(fixtureCaptureKey),
      );
      final image = await boundary.toImage(pixelRatio: 1.0);
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        if (data == null) return;
        final dir = Directory('build/ui-fixtures');
        await dir.create(recursive: true);
        await File('${dir.path}/$name.png').writeAsBytes(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
      } finally {
        image.dispose();
      }
    });
  } catch (e) {
    debugPrint('Optional synthetic screenshot capture unavailable: $e');
  }
}

/// Tests normally use Ahem; opt-in visual QA uses bundled production Cairo.
bool _loadedFixtureFonts = false;
Future<void> loadFixtureFonts(WidgetTester tester) async {
  if (_loadedFixtureFonts ||
      Platform.environment['LOQTA_CAPTURE_UI_FIXTURES'] != '1')
    return;
  await tester.runAsync(() async {
    final font = File('assets/fonts/static/Cairo-Regular.ttf');
    final loader = FontLoader(
      'Cairo',
    )..addFont(font.readAsBytes().then((bytes) => ByteData.sublistView(bytes)));
    await loader.load();
    _loadedFixtureFonts = true;
    final root = Platform.environment['FLUTTER_ROOT'];
    if (root != null) {
      final icons = File(
        '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      );
      if (await icons.exists()) {
        final iconLoader = FontLoader('MaterialIcons')
          ..addFont(
            icons.readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
          );
        await iconLoader.load();
      }
    }
  });
}
