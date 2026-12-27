import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nba_markt/core/services/listing_photo_upload.dart';

void main() {
  test('two originals start concurrently, selection order is preserved and web reuses cover', () async {
    final calls = <int>[];
    final pending = List.generate(3, (_) => Completer<String>());
    var thumbs = 0;
    final result = uploadListingPhotos(
      paths: ['a', 'b', 'c'],
      reuseCoverForThumbnail: true,
      uploadOriginal: (_, i) {
        calls.add(i);
        return pending[i].future;
      },
      uploadThumbnail: (_) async {
        thumbs++;
        return 'thumb';
      },
    );
    expect(calls, [0, 1]);
    pending[1].complete('https://example.invalid/second');
    await Future<void>.delayed(Duration.zero);
    expect(calls, [0, 1]); // never more than two originals at once
    pending[0].complete('https://example.invalid/first');
    await Future<void>.delayed(Duration.zero);
    expect(calls, [0, 1, 2]);
    pending[2].complete('https://example.invalid/third');
    final uploaded = await result;
    expect(uploaded.urls, [
      'https://example.invalid/first',
      'https://example.invalid/second',
      'https://example.invalid/third',
    ]);
    expect(uploaded.thumbnailUrl, uploaded.urls.first);
    expect(thumbs, 0);
  });

  test('native creates thumbnail, but optional thumbnail failure retains original cover', () async {
    final success = await uploadListingPhotos(
      paths: ['a'],
      reuseCoverForThumbnail: false,
      uploadOriginal: (_, __) async => 'https://example.invalid/a',
      uploadThumbnail: (_) async => 'https://example.invalid/thumb',
    );
    expect(success.thumbnailUrl, 'https://example.invalid/thumb');
    final fallback = await uploadListingPhotos(
      paths: ['a'],
      reuseCoverForThumbnail: false,
      uploadOriginal: (_, __) async => 'https://example.invalid/a',
      uploadThumbnail: (_) async => throw StateError('thumbnail unavailable'),
    );
    expect(fallback.thumbnailUrl, fallback.urls.first);
  });

  test(
    'remote cover and optional no-image service avoid extra uploads',
    () async {
      final remote = await uploadListingPhotos(
        paths: ['https://example.invalid/existing'],
        reuseCoverForThumbnail: false,
        uploadOriginal: (_, __) async => throw StateError('unexpected upload'),
        uploadThumbnail: (_) async => throw StateError('unexpected thumbnail'),
      );
      expect(remote.thumbnailUrl, remote.urls.first);
      final empty = await uploadListingPhotos(
        paths: ['', ' '],
        reuseCoverForThumbnail: false,
        uploadOriginal: (_, __) async => throw StateError('unexpected upload'),
        uploadThumbnail: (_) async => throw StateError('unexpected thumbnail'),
      );
      expect(empty.urls, isEmpty);
      expect(empty.thumbnailUrl, isEmpty);
    },
  );

  test(
    'failed original is not silently discarded and no thumbnail is attempted',
    () async {
      var thumbnails = 0;
      await expectLater(
        uploadListingPhotos(
          paths: ['a', 'b'],
          reuseCoverForThumbnail: false,
          uploadOriginal: (_, i) async {
            if (i == 1) throw StateError('upload failed');
            return 'https://example.invalid/a';
          },
          uploadThumbnail: (_) async {
            thumbnails++;
            return 'thumb';
          },
        ),
        throwsStateError,
      );
      expect(thumbnails, 0);
    },
  );
}
