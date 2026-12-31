import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

/// The codec always emits a real, bounded JPEG. Existing uploaded images are
/// untouched. Transparent images are composited onto white; animated GIF/WebP
/// uploads become a still of their first frame (listings are photographs).
enum UploadImageKind { photo, discoverThumbnail, ad }

class PreparedUploadImage {
  final Uint8List bytes;
  final String contentType;
  /// Size of the selected file as exposed by the picker, before our codec.
  final int originalSizeBytes;
  final int uploadSizeBytes;

  const PreparedUploadImage({
    required this.bytes,
    required this.contentType,
    required this.originalSizeBytes,
    required this.uploadSizeBytes,
  });
}

enum ImagePreparationFailure { empty, tooLarge, unreadable, cannotCompress }

class ImagePreparationException implements Exception {
  final ImagePreparationFailure failure;
  const ImagePreparationException(this.failure);

  String message({required bool arabic}) {
    switch (failure) {
      case ImagePreparationFailure.empty:
        return arabic ? 'الصورة فارغة. اختر صورة أخرى.' : 'The image is empty. Choose another photo.';
      case ImagePreparationFailure.tooLarge:
        return arabic ? 'الصورة الأصلية كبيرة جداً. اختر صورة أصغر.' : 'The source image is too large. Choose a smaller photo.';
      case ImagePreparationFailure.unreadable:
        return arabic ? 'تعذر قراءة الصورة. جرّب صورة JPEG أو PNG.' : 'Could not read the image. Try a JPEG or PNG photo.';
      case ImagePreparationFailure.cannotCompress:
        return arabic ? 'تعذر ضغط الصورة للحجم المطلوب مع جودة مناسبة. اختر صورة أخرى.' : 'Could not compress the image to the required size at acceptable quality. Choose another photo.';
    }
  }

  @override
  String toString() => message(arabic: true);
}

class ImageCompressionService {
  ImageCompressionService._();

  static const int targetUploadBytes = 200 * 1024;
  static const int targetDiscoverThumbBytes = 70 * 1024;
  static const int targetAdBytes = 100 * 1024;
  static const int maxInputBytes = 24 * 1024 * 1024;

  static Future<PreparedUploadImage> prepareForUpload(
    String localPath, {
    String tempTag = 'upload',
  }) => preparePickedImage(XFile(localPath));

  static Future<PreparedUploadImage> prepareForDiscoverThumbnail(
    String localPath, {
    String tempTag = 'thumb',
  }) => preparePickedImage(
    XFile(localPath), kind: UploadImageKind.discoverThumbnail,
  );

  static Future<PreparedUploadImage> preparePickedImage(
    XFile file, {
    UploadImageKind kind = UploadImageKind.photo,
  }) async {
    Uint8List input;
    try {
      if (await file.length() > maxInputBytes) {
        throw const ImagePreparationException(ImagePreparationFailure.tooLarge);
      }
      input = await file.readAsBytes();
    } on ImagePreparationException {
      rethrow;
    } catch (_) {
      throw const ImagePreparationException(ImagePreparationFailure.unreadable);
    }
    return prepareBytes(input, kind: kind);
  }

  /// Real byte-based codec on all platforms, including browsers. Native
  /// HEIC/HEIF may require conversion by the OS plugin before Dart decoding.
  /// Never trust a filename/metadata as proof of the encoded format.
  static Future<PreparedUploadImage> prepareBytes(
    Uint8List input, {
    UploadImageKind kind = UploadImageKind.photo,
  }) async {
    if (input.isEmpty) {
      throw const ImagePreparationException(ImagePreparationFailure.empty);
    }
    if (input.length > maxInputBytes) {
      throw const ImagePreparationException(ImagePreparationFailure.tooLarge);
    }

    Uint8List source = input;
    if (_looksLikeHeif(input) && !kIsWeb) {
      try {
        source = await FlutterImageCompress.compressWithList(
          source, minWidth: 1600, minHeight: 1600,
          quality: 90, format: CompressFormat.jpeg, keepExif: false,
        );
      } catch (_) {
        throw const ImagePreparationException(ImagePreparationFailure.unreadable);
      }
      if (!_isJpeg(source)) {
        throw const ImagePreparationException(ImagePreparationFailure.unreadable);
      }
    }

    final Uint8List bytes;
    try {
      // Offload native CPU work; compute uses the same codec on web.
      bytes = await compute(_encodeBoundedJpeg, _ImageJob(source, kind));
    } on ImagePreparationException {
      rethrow;
    } catch (_) {
      throw const ImagePreparationException(ImagePreparationFailure.unreadable);
    }
    if (!_isJpeg(bytes) || bytes.length > _targetBytes(kind)) {
      throw const ImagePreparationException(ImagePreparationFailure.cannotCompress);
    }

    debugPrint('[IMAGE] ${kind.name}: selected ${input.length} B -> upload ${bytes.length} B');
    return PreparedUploadImage(
      bytes: bytes, contentType: 'image/jpeg',
      originalSizeBytes: input.length, uploadSizeBytes: bytes.length,
    );
  }
}

class _ImageJob {
  final Uint8List bytes;
  final UploadImageKind kind;
  const _ImageJob(this.bytes, this.kind);
}

int _targetBytes(UploadImageKind kind) {
  switch (kind) {
    case UploadImageKind.photo:
      return ImageCompressionService.targetUploadBytes;
    case UploadImageKind.discoverThumbnail:
      return ImageCompressionService.targetDiscoverThumbBytes;
    case UploadImageKind.ad:
      return ImageCompressionService.targetAdBytes;
  }
}

bool _isJpeg(Uint8List bytes) => bytes.length >= 4 &&
    bytes[0] == 0xff && bytes[1] == 0xd8 && bytes[2] == 0xff &&
    bytes[bytes.length - 2] == 0xff && bytes.last == 0xd9;

bool _looksLikeHeif(Uint8List bytes) {
  if (bytes.length < 16 || String.fromCharCodes(bytes.sublist(4, 8)) != 'ftyp') return false;
  final brand = String.fromCharCodes(bytes.sublist(8, 12));
  return const {'heic', 'heix', 'hevc', 'hevx', 'mif1', 'msf1', 'heif', 'heis'}.contains(brand);
}

Uint8List _encodeBoundedJpeg(_ImageJob job) {
  // Permit the supported photo types rather than arbitrary document formats.
  final decoder = img.findDecoderForData(job.bytes);
  if (decoder is! img.JpegDecoder && decoder is! img.PngDecoder &&
      decoder is! img.WebPDecoder && decoder is! img.GifDecoder) {
    throw const ImagePreparationException(ImagePreparationFailure.unreadable);
  }
  final activeDecoder = decoder!;
  final info = activeDecoder.startDecode(job.bytes);
  if (info == null || info.width <= 0 || info.height <= 0) {
    throw const ImagePreparationException(ImagePreparationFailure.unreadable);
  }
  // Protect memory on devices/browsers from huge or hostile decoded images.
  if (info.width * info.height > 24 * 1000 * 1000) {
    throw const ImagePreparationException(ImagePreparationFailure.tooLarge);
  }
  final decoded = activeDecoder.decodeFrame(0);
  if (decoded == null) {
    throw const ImagePreparationException(ImagePreparationFailure.unreadable);
  }
  final oriented = img.bakeOrientation(decoded);
  final dimensions = switch (job.kind) {
    UploadImageKind.photo => const [1440, 1200, 1024, 896, 768, 640, 512],
    UploadImageKind.discoverThumbnail => const [480, 384, 320, 256, 192],
    UploadImageKind.ad => const [1200, 1024, 896, 768, 640, 512],
  };
  final qualities = job.kind == UploadImageKind.ad
      ? const [88, 78, 68, 58, 48, 40]
      : const [85, 75, 65, 55, 45, 35];
  final target = _targetBytes(job.kind);

  var previousWidth = 0;
  var previousHeight = 0;
  for (final dimension in dimensions) {
    // Keep aspect ratio, never upscale, and measure the actual encoded size.
    final longest = oriented.width > oriented.height ? oriented.width : oriented.height;
    final ratio = longest > dimension ? dimension / longest : 1.0;
    final width = (oriented.width * ratio).round().clamp(1, oriented.width).toInt();
    final height = (oriented.height * ratio).round().clamp(1, oriented.height).toInt();
    if (width == previousWidth && height == previousHeight) continue;
    previousWidth = width;
    previousHeight = height;
    final resized = width == oriented.width && height == oriented.height
        ? oriented
        : img.copyResize(oriented, width: width, height: height,
            interpolation: img.Interpolation.average);
    // Construct a clean RGB canvas to strip EXIF/GPS and avoid black alpha.
    final rgb = img.Image(width: width, height: height, numChannels: 3);
    img.fill(rgb, color: img.ColorRgb8(255, 255, 255));
    img.compositeImage(rgb, resized);

    for (final quality in qualities) {
      final result = img.encodeJpg(rgb, quality: quality);
      if (_isJpeg(result) && result.length <= target) {
        return result;
      }
    }
  }
  // No oversized raw/original fallback, even if encoding did not meet target.
  throw const ImagePreparationException(ImagePreparationFailure.cannotCompress);
}
