/// Upload a small listing photo set concurrently but preserve cover/order.
/// Web picker bytes are already resized; a second "thumbnail" upload of
/// those identical bytes is unnecessary. A native thumbnail is optional:
/// a working original cover is a truthful fallback if thumbnail creation fails.
class ListingPhotoUpload {
  const ListingPhotoUpload(this.urls, this.thumbnailUrl);
  final List<String> urls;
  final String thumbnailUrl;
}

Future<ListingPhotoUpload> uploadListingPhotos({
  required List<String> paths,
  required bool reuseCoverForThumbnail,
  required Future<String> Function(String source, int index) uploadOriginal,
  required Future<String> Function(String source) uploadThumbnail,
}) async {
  final photos = paths.where((path) => path.trim().isNotEmpty).toList();
  if (photos.isEmpty) return const ListingPhotoUpload([], '');
  final urls = <String>[];
  bool remote(String p) => p.startsWith('https://') || p.startsWith('http://');

  // Never start unbounded uploads on a mobile connection. The forms allow
  // three photos; two at once reduces waits without excessive memory use.
  for (var start = 0; start < photos.length; start += 2) {
    final end = (start + 2 < photos.length) ? start + 2 : photos.length;
    final batch = await Future.wait([
      for (var i = start; i < end; i++)
        remote(photos[i])
            ? Future.value(photos[i])
            : uploadOriginal(photos[i], i),
    ]);
    if (batch.any((url) => url.isEmpty)) {
      throw StateError('A listing photo did not finish uploading');
    }
    urls.addAll(batch);
  }

  var thumbnail = urls.first;
  if (!reuseCoverForThumbnail && !remote(photos.first)) {
    try {
      final result = await uploadThumbnail(photos.first);
      if (result.isNotEmpty) thumbnail = result;
    } catch (_) {
      // The cover has already uploaded successfully. Do not lose or duplicate
      // an otherwise valid listing just because an optional thumbnail failed.
    }
  }
  return ListingPhotoUpload(List.unmodifiable(urls), thumbnail);
}
