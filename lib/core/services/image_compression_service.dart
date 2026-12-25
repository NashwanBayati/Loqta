import 'dart:io';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';

/// An image ready to upload, as raw bytes so the same code works on
/// web (where dart:io File throws "Unsupported operation: _Namespace"),
/// Android and iOS.
class PreparedUploadImage {
  final Uint8List bytes;
  final String contentType;
  final int originalSizeBytes;
  final int uploadSizeBytes;

  const PreparedUploadImage({
    required this.bytes,
    required this.contentType,
    required this.originalSizeBytes,
    required this.uploadSizeBytes,
  });
}

class ImageCompressionService {
  ImageCompressionService._();

  static const int targetUploadBytes = 180 * 1024;
  static const int targetDiscoverThumbBytes = 70 * 1024;
  static const List<int> _maxDimensions = [1024, 896, 768, 640, 512, 384];
  static const List<int> _qualities = [55, 45, 35, 25, 18, 12];
  static const List<int> _thumbDimensions = [480, 384, 320, 256, 192];
  static const List<int> _thumbQualities = [40, 30, 22, 16, 12];

  /// [localPath] is a native file path on Android/iOS and a blob URL
  /// on web (that is what image_picker returns there).
  static Future<PreparedUploadImage> prepareForUpload(
    String localPath, {
    String tempTag = 'upload',
  }) async {
    return _prepare(
      localPath,
      tempTag: tempTag,
      targetBytes: targetUploadBytes,
      dimensions: _maxDimensions,
      qualities: _qualities,
    );
  }

  static Future<PreparedUploadImage> prepareForDiscoverThumbnail(
    String localPath, {
    String tempTag = 'thumb',
  }) async {
    return _prepare(
      localPath,
      tempTag: tempTag,
      targetBytes: targetDiscoverThumbBytes,
      dimensions: _thumbDimensions,
      qualities: _thumbQualities,
    );
  }

  static Future<PreparedUploadImage> _prepare(
    String localPath, {
    required String tempTag,
    required int targetBytes,
    required List<int> dimensions,
    required List<int> qualities,
  }) async {
    // XFile.readAsBytes works on every platform: it reads the file on
    // Android/iOS and fetches the blob URL on web. Never touch dart:io
    // File on web, it throws Unsupported operation: _Namespace.
    final Uint8List originalBytes = await XFile(localPath).readAsBytes();
    final int originalSizeBytes = originalBytes.length;
    if (originalSizeBytes == 0) {
      throw Exception('Image file is empty: $localPath');
    }

    if (kIsWeb) {
      // image_picker already resized the image (maxWidth/maxHeight and
      // imageQuality at pick time), and flutter_image_compress file APIs
      // do not exist on web, so upload the picked bytes as they are.
      debugPrint(
        '[IMAGE] Web upload ${_kb(originalSizeBytes)} KB (picker-resized)',
      );
      return PreparedUploadImage(
        bytes: originalBytes,
        contentType: _contentTypeOf(originalBytes),
        originalSizeBytes: originalSizeBytes,
        uploadSizeBytes: originalSizeBytes,
      );
    }

    final originalFile = File(localPath);
    File bestFile = originalFile;
    bool bestIsTemporary = false;
    int bestSizeBytes = originalSizeBytes;
    final originalBasePath = localPath.replaceAll(RegExp(r'\.[^.]+$'), '');

    for (final dimension in dimensions) {
      for (final quality in qualities) {
        final candidatePath =
            '${originalBasePath}_${tempTag}_${dimension}_q$quality.jpg';

        try {
          final compressedFile = await FlutterImageCompress.compressAndGetFile(
            localPath,
            candidatePath,
            quality: quality,
            format: CompressFormat.jpeg,
            minWidth: dimension,
            minHeight: dimension,
            keepExif: false,
          );

          if (compressedFile == null) {
            continue;
          }

          final candidate = File(compressedFile.path);
          if (!await candidate.exists()) {
            continue;
          }

          final candidateSizeBytes = await candidate.length();
          if (candidateSizeBytes < bestSizeBytes) {
            if (bestIsTemporary && bestFile.path != candidate.path) {
              await _safeDelete(bestFile);
            }
            bestFile = candidate;
            bestIsTemporary = true;
            bestSizeBytes = candidateSizeBytes;
          } else {
            await _safeDelete(candidate);
          }

          if (bestSizeBytes <= targetBytes) {
            debugPrint(
              '[IMAGE] Compressed ${_kb(originalSizeBytes)} KB -> ${_kb(bestSizeBytes)} KB',
            );
            return _readPrepared(
              bestFile,
              bestIsTemporary,
              originalBytes,
              originalSizeBytes,
              bestSizeBytes,
            );
          }
        } catch (error) {
          debugPrint('[IMAGE] Compression attempt failed: $error');
        }
      }
    }

    debugPrint(
      '[IMAGE] Best compression ${_kb(originalSizeBytes)} KB -> ${_kb(bestSizeBytes)} KB',
    );

    return _readPrepared(
      bestFile,
      bestIsTemporary,
      originalBytes,
      originalSizeBytes,
      bestSizeBytes,
    );
  }

  static Future<PreparedUploadImage> _readPrepared(
    File bestFile,
    bool bestIsTemporary,
    Uint8List originalBytes,
    int originalSizeBytes,
    int bestSizeBytes,
  ) async {
    Uint8List bytes = originalBytes;
    if (bestIsTemporary) {
      bytes = await bestFile.readAsBytes();
      await _safeDelete(bestFile);
    }
    return PreparedUploadImage(
      bytes: bytes,
      contentType: _contentTypeOf(bytes),
      originalSizeBytes: originalSizeBytes,
      uploadSizeBytes: bytes.length,
    );
  }

  static String _contentTypeOf(Uint8List bytes) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return 'image/jpeg';
    }
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'image/png';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 && // R
        bytes[1] == 0x49 && // I
        bytes[2] == 0x46 && // F
        bytes[3] == 0x46 && // F
        bytes[8] == 0x57 && // W
        bytes[9] == 0x45 && // E
        bytes[10] == 0x42 && // B
        bytes[11] == 0x50) {
      // P
      return 'image/webp';
    }
    if (bytes.length >= 6 &&
        bytes[0] == 0x47 && // G
        bytes[1] == 0x49 && // I
        bytes[2] == 0x46) {
      // F
      return 'image/gif';
    }
    return 'image/jpeg';
  }

  static Future<void> _safeDelete(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }

  static String _kb(int bytes) => (bytes / 1024).toStringAsFixed(1);
}
