import 'package:nba_markt/core/theme/app_theme.dart';

import 'fixture_capture.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:nba_markt/core/models/listing_publish_model.dart';
import 'package:nba_markt/core/services/image_compression_service.dart';
import 'package:nba_markt/core/widgets/guided_listing_scaffold.dart';
import 'package:nba_markt/core/models/service.dart';

int crc32(List<int> bytes) {
  int crc = 0xffffffff;
  for (final b in bytes) {
    crc ^= b;
    for (int i = 0; i < 8; i++) {
      crc = (crc & 1) != 0 ? (crc >> 1) ^ 0xedb88320 : crc >> 1;
    }
  }
  return (crc ^ 0xffffffff) & 0xffffffff;
}

Uint8List pngTextChunk(String text) {
  final payload = latin1.encode(text);
  final name = ascii.encode('tEXt');
  final out = ByteData(12 + payload.length);
  out.setUint32(0, payload.length);
  final bytes = out.buffer.asUint8List();
  bytes.setRange(4, 8, name);
  bytes.setRange(8, 8 + payload.length, payload);
  out.setUint32(8 + payload.length, crc32([...name, ...payload]));
  return bytes;
}

void main() {
  test(
    'IQD amount normalizes Arabic digits and thousands without losing zeros',
    () {
      expect(listingPrice('٣٨٥٬٠٠٠', 'IQD'), 385000);
      expect(listingPrice('385,000', 'IQD'), 385000);
      expect(listingPrice('1,5', 'IQD'), isNull);
      expect(listingPrice('1.50', 'IQD'), isNull);
      expect(listingPrice('0', 'IQD'), isNull);
      expect(listingPrice('0', 'IQD', allowZero: true), 0);
    },
  );
  test('USD cents and service currency are explicit, not guessed', () {
    expect(listingPrice('١٢٫٥٠', 'USD'), 12.5);
    expect(listingPrice('12.555', 'USD'), isNull);
    expect(listingPrice('12', 'EUR'), isNull);
    expect(parseServiceSalary('45000 IQD').currency, 'IQD');
    expect(parseServiceSalary('45000').currency, isNull);
    expect(parseServiceSalary('حسب الاتفاق').negotiated, isTrue);
  });
  test('actual service category remains in serialization and copy', () {
    final service = Service.fromJson({
      'id': 'test',
      'ownerId': 'seller',
      'categoryId': 'الكهرباء',
      'title': 'Example',
      'postedAt': '2026-01-01T00:00:00Z',
    });
    expect(service.categoryId, 'الكهرباء');
    expect(
      service.copyWith(ownerId: 'seller2').toJson()['categoryId'],
      'الكهرباء',
    );
  });
  testWidgets(
    'review is local, failed publishing remains on review, successful retry pops once',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(() => tester.view.resetPhysicalSize());
      addTearDown(() => tester.view.resetDevicePixelRatio());
      int publishes = 0;
      bool valid = true;
      Completer<bool> pending = Completer<bool>();
      await loadFixtureFonts(tester);
      await tester.pumpWidget(
        captureRoot(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme(),
            locale: const Locale('ar'),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Builder(
              builder: (context) => Scaffold(
                body: FilledButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => GuidedListingScaffold(
                        title: 'إنشاء إعلان',
                        editor: const Text('مسودة وهمية'),
                        reviewBuilder: (_) => const Text('معاينة وهمية'),
                        validate: () => valid,
                        onPublish: () {
                          publishes++;
                          return pending.future;
                        },
                        hasChanges: () => true,
                      ),
                    ),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      valid = false;
      await tester.tap(find.byKey(const ValueKey('publish-next')));
      await tester.pumpAndSettle();
      expect(publishes, 0);
      expect(find.text('معاينة وهمية'), findsNothing);
      valid = true;
      await tester.tap(find.byKey(const ValueKey('publish-next')));
      await tester.pumpAndSettle();
      expect(find.text('معاينة وهمية'), findsOneWidget);
      expect(publishes, 0);
      await captureFixture(tester, 'publish-mobile-review');
      await tester.tap(find.text('رجوع للتعديل'));
      await tester.pumpAndSettle();
      expect(find.text('مسودة وهمية'), findsOneWidget);
      expect(publishes, 0);
      await tester.tap(find.byKey(const ValueKey('publish-next')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('publish-next')));
      await tester.pump();
      expect(publishes, 1);
      final button = tester.widget<FilledButton>(
        find.byKey(const ValueKey('publish-next')),
      );
      expect(button.onPressed, isNull);
      pending.complete(false);
      await tester.pumpAndSettle();
      expect(find.text('معاينة وهمية'), findsOneWidget);
      pending = Completer<bool>();
      await tester.tap(find.byKey(const ValueKey('publish-next')));
      await tester.pump();
      expect(publishes, 2);
      pending.complete(true);
      await tester.pumpAndSettle();
      expect(find.text('Open'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'tablet RTL editor uses a bounded review without overflow or unintended posting',
    (tester) async {
      tester.view.physicalSize = const Size(768, 1024);
      tester.view.devicePixelRatio = 1;
      addTearDown(() => tester.view.resetPhysicalSize());
      addTearDown(() => tester.view.resetDevicePixelRatio());
      int posted = 0;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: GuidedListingScaffold(
            title: 'إنشاء إعلان',
            editor: const Column(children: [Text('منتج تجريبي'), TextField()]),
            reviewBuilder: (_) => const Text('مراجعة'),
            validate: () => true,
            onPublish: () async {
              posted++;
              return true;
            },
            hasChanges: () => true,
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('publish-next')));
      await tester.pumpAndSettle();
      expect(find.text('مراجعة'), findsOneWidget);
      expect(posted, 0);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    're-encoded listing photo discards private metadata and respects pixel bounds',
    (tester) async {
      await tester.runAsync(() async {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        canvas.drawRect(
          const Rect.fromLTWH(0, 0, 64, 48),
          Paint()..color = const Color(0xff146675),
        );
        final picture = recorder.endRecording();
        final image = await picture.toImage(64, 48);
        final raw = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        picture.dispose();
        final source = raw!.buffer.asUint8List(
          raw.offsetInBytes,
          raw.lengthInBytes,
        );
        final privateChunk = pngTextChunk('GPS\u0000private-place-fixture');
        final tagged = Uint8List.fromList([
          ...source.sublist(0, source.length - 12),
          ...privateChunk,
          ...source.sublist(source.length - 12),
        ]);
        expect(latin1.decode(tagged), contains('private-place-fixture'));
        final result = await ImageCompressionService.sanitizeRaster(
          tagged,
          maxSide: 32,
          targetBytes: 1024,
          allowPlatformJpeg: false,
        );
        expect(result.contentType, 'image/png');
        expect(
          latin1.decode(result.bytes),
          isNot(contains('private-place-fixture')),
        );
        final codec = await ui.instantiateImageCodec(result.bytes);
        final frame = await codec.getNextFrame();
        expect(frame.image.width, lessThanOrEqualTo(32));
        expect(frame.image.height, lessThanOrEqualTo(32));
        frame.image.dispose();
        codec.dispose();
      });
    },
  );
}
