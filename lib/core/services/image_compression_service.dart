import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';

class PreparedUploadImage {
  const PreparedUploadImage({
    required this.bytes,
    required this.contentType,
    required this.originalSizeBytes,
    required this.uploadSizeBytes,
  });
  final Uint8List bytes;
  final String contentType;
  final int originalSizeBytes, uploadSizeBytes;
}

/// Listing photos are decoded to pixels, resized and re-encoded before upload.
/// The original container is never uploaded, even when compression fails or
/// makes a file larger. This discards EXIF/GPS, textual chunks and thumbnails.
class ImageCompressionService {
  ImageCompressionService._();
  static const int targetUploadBytes = 180 * 1024;
  static const int targetDiscoverThumbBytes = 70 * 1024;
  static const int _maxInputBytes = 10 * 1024 * 1024;
  static const int _maxOutputBytes = 5 * 1024 * 1024;

  static Future<PreparedUploadImage> prepareForUpload(
    String localPath, {
    String tempTag = 'upload',
  }) async => sanitizeRaster(
    await XFile(localPath).readAsBytes(),
    maxSide: 1024,
    targetBytes: targetUploadBytes,
  );
  static Future<PreparedUploadImage> prepareForDiscoverThumbnail(
    String localPath, {
    String tempTag = 'thumb',
  }) async => sanitizeRaster(
    await XFile(localPath).readAsBytes(),
    maxSide: 480,
    targetBytes: targetDiscoverThumbBytes,
  );

  @visibleForTesting
  static Future<PreparedUploadImage> sanitizeRaster(
    Uint8List original, {
    required int maxSide,
    required int targetBytes,
    bool allowPlatformJpeg = true,
  }) async {
    if (original.isEmpty ||
        original.length > _maxInputBytes ||
        maxSide < 1 ||
        maxSide > 1024 ||
        targetBytes < 1)
      throw const FormatException('Invalid listing image');
    final buffer = await ui.ImmutableBuffer.fromUint8List(original);
    ui.ImageDescriptor? descriptor;
    try {
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      final width = descriptor.width, height = descriptor.height;
      if (width <= 0 ||
          height <= 0 ||
          width > 16000 ||
          height > 16000 ||
          width * height > 40000000)
        throw const FormatException('Listing image pixels exceed limit');
      Uint8List? best;
      String mime = 'image/png';
      final initial = math.min(maxSide, math.max(width, height));
      final dimensions = <int>{
        initial,
        math.max(1, (initial * .85).round()),
        math.max(1, (initial * .7).round()),
        math.max(1, (initial * .55).round()),
        math.max(1, (initial * .4).round()),
      };
      for (final dimension in dimensions) {
        final scale = math.min(1.0, dimension / math.max(width, height));
        final codec = await descriptor.instantiateCodec(
          targetWidth: math.max(1, (width * scale).round()),
          targetHeight: math.max(1, (height * scale).round()),
        );
        Uint8List sanitized;
        try {
          final frame = await codec.getNextFrame();
          try {
            final png = await frame.image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            if (png == null)
              throw const FormatException('Unable to encode listing image');
            sanitized = png.buffer.asUint8List(
              png.offsetInBytes,
              png.lengthInBytes,
            );
          } finally {
            frame.image.dispose();
          }
        } finally {
          codec.dispose();
        }
        var candidate = sanitized;
        var candidateMime = 'image/png';
        if (!kIsWeb && allowPlatformJpeg) {
          try {
            final jpeg = await FlutterImageCompress.compressWithList(
              sanitized,
              minWidth: math.max(1, (width * scale).round()),
              minHeight: math.max(1, (height * scale).round()),
              quality: 77,
              format: CompressFormat.jpeg,
              keepExif: false,
            );
            if (jpeg.length >= 3 &&
                jpeg[0] == 0xff &&
                jpeg[1] == 0xd8 &&
                jpeg[2] == 0xff &&
                jpeg.length < candidate.length) {
              candidate = jpeg;
              candidateMime = 'image/jpeg';
            }
          } catch (_) {
            /* Safe fallback is the metadata-free PNG, never original bytes. */
          }
        }
        if (best == null || candidate.length < best.length) {
          best = candidate;
          mime = candidateMime;
        }
        if (candidate.length <= targetBytes)
          return PreparedUploadImage(
            bytes: candidate,
            contentType: candidateMime,
            originalSizeBytes: original.length,
            uploadSizeBytes: candidate.length,
          );
      }
      if (best == null || best.isEmpty || best.length > _maxOutputBytes)
        throw const FormatException('Unable to safely resize listing photo');
      return PreparedUploadImage(
        bytes: best,
        contentType: mime,
        originalSizeBytes: original.length,
        uploadSizeBytes: best.length,
      );
    } finally {
      descriptor?.dispose();
      buffer.dispose();
    }
  }
}
