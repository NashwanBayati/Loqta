import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';

class PreparedUploadImage {
  final File file;
  final bool shouldDelete;
  final int originalSizeBytes;
  final int uploadSizeBytes;

  const PreparedUploadImage({
    required this.file,
    required this.shouldDelete,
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
    final originalFile = File(localPath);
    if (!await originalFile.exists()) {
      throw Exception('Image file not found: $localPath');
    }

    final originalSizeBytes = await originalFile.length();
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
            return PreparedUploadImage(
              file: bestFile,
              shouldDelete: bestIsTemporary,
              originalSizeBytes: originalSizeBytes,
              uploadSizeBytes: bestSizeBytes,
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

    return PreparedUploadImage(
      file: bestFile,
      shouldDelete: bestIsTemporary,
      originalSizeBytes: originalSizeBytes,
      uploadSizeBytes: bestSizeBytes,
    );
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
