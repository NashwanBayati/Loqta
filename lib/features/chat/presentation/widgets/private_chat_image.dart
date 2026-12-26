import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';

/// Validate chat/sender path before fetching. Never read arbitrary local files,
/// foreign storage paths or new external URLs as chat attachments.
bool validChatImagePath(String path, String chatId, String senderId) {
  final prefix = 'chat_images/$chatId/$senderId/';
  return path.startsWith(prefix) &&
      RegExp(r'^[a-f0-9]{32}$').hasMatch(path.substring(prefix.length));
}

// Historical message attachments are pre-existing bearer URLs. Only preserve
// existing Firebase-hosted chat attachments to avoid loading arbitrary URLs.
// A separately approved migration should rotate these old bearer tokens.
bool isLegacyChatImageUrl(String path) {
  final uri = Uri.tryParse(path);
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.host != 'firebasestorage.googleapis.com')
    return false;
  final parts = uri.pathSegments;
  return parts.length == 5 &&
      parts[0] == 'v0' &&
      parts[1] == 'b' &&
      const [
        'nashwanapp-8c598.firebasestorage.app',
        'nashwanapp-8c598.appspot.com',
      ].contains(parts[2]) &&
      parts[3] == 'o' &&
      parts[4].startsWith('chat_images/');
}

class PrivateChatImage extends StatefulWidget {
  const PrivateChatImage({
    super.key,
    required this.path,
    required this.chatId,
    required this.senderId,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.fetch,
  });
  final String path, chatId, senderId;
  final double? width, height;
  final BoxFit fit;
  final Future<Uint8List?> Function(String)? fetch;

  @override
  State<PrivateChatImage> createState() => _PrivateChatImageState();
}

class _PrivateChatImageState extends State<PrivateChatImage> {
  Future<Uint8List?>? _loading;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant PrivateChatImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path ||
        oldWidget.chatId != widget.chatId ||
        oldWidget.senderId != widget.senderId)
      _load();
  }

  void _load() {
    _loading = validChatImagePath(widget.path, widget.chatId, widget.senderId)
        ? Future.sync(
            () => widget.fetch != null
                ? widget.fetch!(widget.path)
                : FirebaseStorage.instance
                      .ref(widget.path)
                      .getData(10 * 1024 * 1024),
          )
        : null;
  }

  Widget _placeholder(IconData icon) => SizedBox(
    width: widget.width,
    height: widget.height,
    child: Center(child: Icon(icon)),
  );

  @override
  Widget build(BuildContext context) {
    if (_loading == null) {
      if (isLegacyChatImageUrl(widget.path)) {
        return Image.network(
          widget.path,
          width: widget.width,
          height: widget.height,
          fit: widget.fit,
          errorBuilder: (_, __, ___) =>
              _placeholder(Icons.broken_image_outlined),
        );
      }
      return _placeholder(Icons.broken_image_outlined);
    }
    return FutureBuilder<Uint8List?>(
      future: _loading,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return _placeholder(Icons.downloading_outlined);
        }
        final bytes = snap.data;
        if (snap.hasError || bytes == null || bytes.isEmpty)
          return _placeholder(Icons.broken_image_outlined);
        return Image.memory(
          bytes,
          width: widget.width,
          height: widget.height,
          fit: widget.fit,
          errorBuilder: (_, __, ___) =>
              _placeholder(Icons.broken_image_outlined),
        );
      },
    );
  }
}
