import 'dart:io';
import 'dart:typed_data';
import 'package:firebase_storage/firebase_storage.dart';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/chat_message.dart';
import '../../constants/chat_constants.dart';
import 'package:intl/intl.dart';

class MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool isCurrentUser;
  final bool showAvatar;
  final String? currentUserAvatar;
  final String? otherUserAvatar;

  const MessageBubble({
    required this.message,
    required this.isCurrentUser,
    this.showAvatar = true,
    this.currentUserAvatar,
    this.otherUserAvatar,
    Key? key,
  }) : super(key: key);

  String _formatTime(DateTime dateTime) {
    return DateFormat('HH:mm').format(dateTime);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisAlignment:
            isCurrentUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          // Avatar
          if (showAvatar && !isCurrentUser)
            _buildAvatar(context, isCurrentUser: false)
          else if (!isCurrentUser)
            const SizedBox(width: 32),

          const SizedBox(width: 8),

          // Message Bubble
          Flexible(
            child: Column(
              crossAxisAlignment: isCurrentUser
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                if (!isCurrentUser)
                  Padding(
                    padding: const EdgeInsets.only(left: 8, right: 8),
                    child: Text(
                      message.senderName,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
                Container(
                  padding: message.isImage
                      ? const EdgeInsets.all(8)
                      : const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                  decoration: BoxDecoration(
                    color: isCurrentUser
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(
                            context,
                          ).colorScheme.secondary.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: message.isLocation
                      ? _buildLocationMessage(context)
                      : message.isImage
                          ? _buildImageMessage(context)
                          : _buildTextOrLinks(context),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4, left: 8, right: 8),
                  child: Text(
                    _formatTime(message.timestamp),
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          // Spacer for sent avatar
          if (showAvatar && isCurrentUser)
            _buildAvatar(context, isCurrentUser: true)
          else if (isCurrentUser)
            const SizedBox(width: 32),
        ],
      ),
    );
  }

  Widget _buildAvatar(BuildContext context, {required bool isCurrentUser}) {
    final rawAvatar = (message.senderAvatar?.trim().isNotEmpty ?? false)
        ? message.senderAvatar!.trim()
        : (isCurrentUser ? currentUserAvatar : otherUserAvatar);

    Widget fallback() {
      return Text(
        message.senderName.isNotEmpty
            ? message.senderName[0].toUpperCase()
            : '',
        style: TextStyle(
          color: Theme.of(context).colorScheme.onPrimary,
          fontWeight: FontWeight.bold,
        ),
      );
    }

    if (rawAvatar == null || rawAvatar.isEmpty) {
      return CircleAvatar(
        radius: 16,
        backgroundColor: Theme.of(context).colorScheme.primary,
        child: fallback(),
      );
    }

    final isNetwork =
        rawAvatar.startsWith('http://') || rawAvatar.startsWith('https://');
    final isFilePath = rawAvatar.startsWith('/') ||
        rawAvatar.startsWith('file://') ||
        rawAvatar.contains('\\');

    return CircleAvatar(
      radius: 16,
      backgroundColor: Theme.of(context).colorScheme.primary,
      child: ClipOval(
        child: isNetwork
            ? Image.network(
                rawAvatar,
                width: 32,
                height: 32,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => fallback(),
              )
            : isFilePath
                ? Image.file(
                    File(rawAvatar.replaceFirst('file://', '')),
                    width: 32,
                    height: 32,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => fallback(),
                  )
                : fallback(),
      ),
    );
  }

  Widget _buildImageMessage(BuildContext context) {
    final paths = message.imagePaths.take(5).toList();

    return Column(
      crossAxisAlignment:
          isCurrentUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: List.generate(paths.length, (index) {
            final path = paths[index];
            return GestureDetector(
              onTap: () => _openImageViewer(context, paths, index),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: _buildMessageImage(path),
              ),
            );
          }),
        ),
        if (message.text.trim().isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            message.text,
            style: TextStyle(
              color: isCurrentUser
                  ? Theme.of(context).colorScheme.onPrimary
                  : Theme.of(context).colorScheme.onSurface,
            ),
            textAlign: TextAlign.end,
          ),
        ],
      ],
    );
  }

  Widget _privateImage(String path, {required BoxFit fit, double? width, double? height}) {
    return FutureBuilder<Uint8List?>(future: FirebaseStorage.instance.ref(path).getData(10*1024*1024), builder: (context, snap) {
      if (snap.hasError) return const Icon(Icons.broken_image_outlined);
      if (snap.data == null) return const Center(child: CircularProgressIndicator());
      return Image.memory(snap.data!, fit: fit, width: width, height: height);
    });
  }
  Widget _buildMessageImage(String path) {
    if (path.startsWith('chat_images/')) return _privateImage(path,fit: BoxFit.cover,width:78,height:78);
    final isNetwork = path.startsWith('http://') || path.startsWith('https://');
    if (isNetwork) {
      return Image.network(
        path,
        width: 78,
        height: 78,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Container(
          width: 78,
          height: 78,
          color: Colors.black12,
          child: const Icon(Icons.broken_image_outlined),
        ),
      );
    }

    return Image.file(
      File(path),
      width: 78,
      height: 78,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Container(
        width: 78,
        height: 78,
        color: Colors.black12,
        child: const Icon(Icons.broken_image_outlined),
      ),
    );
  }

  void _openImageViewer(
      BuildContext context, List<String> paths, int initialIndex) {
    showDialog(
      context: context,
      builder: (context) {
        final pageController = PageController(initialPage: initialIndex);
        return Dialog.fullscreen(
          child: Stack(
            children: [
              Container(color: Colors.black),
              PageView.builder(
                controller: pageController,
                itemCount: paths.length,
                itemBuilder: (context, index) {
                  final path = paths[index];
                  final isNetwork =
                      path.startsWith('http://') || path.startsWith('https://');
                  return InteractiveViewer(
                    minScale: 0.8,
                    maxScale: 4,
                    child: Center(
                      child: path.startsWith('chat_images/') ? _privateImage(path, fit: BoxFit.contain) : isNetwork
                          ? Image.network(path, fit: BoxFit.contain)
                          : Image.file(File(path), fit: BoxFit.contain),
                    ),
                  );
                },
              ),
              Positioned(
                top: 40,
                right: 16,
                child: IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, color: Colors.white, size: 28),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLocationMessage(BuildContext context) {
    return InkWell(
      onTap: () {
        if (message.latitude != null && message.longitude != null) {
          _openMapApp(message.latitude!, message.longitude!);
        }
      },
      borderRadius: BorderRadius.circular(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment:
            isCurrentUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.location_on,
                size: 18,
                color: isCurrentUser
                    ? Theme.of(context).colorScheme.onPrimary
                    : Colors.red,
              ),
              const SizedBox(width: 4),
              Text(
                ChatConstants.sharedLocation,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: isCurrentUser
                      ? Theme.of(context).colorScheme.onPrimary
                      : Theme.of(context).colorScheme.onSurface,
                ),
                textAlign: TextAlign.end,
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (message.latitude != null && message.longitude != null)
            Text(
              '${message.latitude!.toStringAsFixed(4)}, ${message.longitude!.toStringAsFixed(4)}',
              style: TextStyle(
                fontSize: 12,
                color: isCurrentUser
                    ? Theme.of(context).colorScheme.onPrimary
                    : Theme.of(context).colorScheme.onSurface,
              ),
              textAlign: TextAlign.center,
            ),
          if (message.locationName != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                message.locationName!,
                style: TextStyle(
                  fontSize: 11,
                  color: isCurrentUser
                      ? Theme.of(context).colorScheme.onPrimary
                      : Theme.of(context).colorScheme.onSurface,
                ),
                textAlign: TextAlign.end,
              ),
            ),
          const SizedBox(height: 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.open_in_new,
                size: 12,
                color: isCurrentUser
                    ? Theme.of(context).colorScheme.onPrimary.withOpacity(0.7)
                    : Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 4),
              Text(
                'افتح في تطبيق الخرائط',
                style: TextStyle(
                  fontSize: 10,
                  color: isCurrentUser
                      ? Theme.of(context).colorScheme.onPrimary.withOpacity(0.7)
                      : Theme.of(context).colorScheme.primary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _openMapApp(double latitude, double longitude) async {
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude',
    );
    await _launchExternalUri(uri);
  }

  Widget _buildTextOrLinks(BuildContext context) {
    final text = message.text.trim();
    final isWhatsAppLink = text.startsWith('https://wa.me/');
    final mapUri = _extractMapUri(text);

    if (isWhatsAppLink) {
      return InkWell(
        onTap: () async {
          await _launchExternalUri(Uri.parse(text));
        },
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.chat, color: Colors.green, size: 20),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                'افتح واتساب',
                style: TextStyle(
                  color: isCurrentUser
                      ? Theme.of(context).colorScheme.onPrimary
                      : Colors.green,
                  decoration: TextDecoration.underline,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      );
    } else if (mapUri != null) {
      return InkWell(
        onTap: () async {
          await _launchExternalUri(mapUri);
        },
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.location_on, color: Colors.red, size: 20),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                'افتح الموقع على الخريطة',
                style: TextStyle(
                  color: isCurrentUser
                      ? Theme.of(context).colorScheme.onPrimary
                      : Colors.red,
                  decoration: TextDecoration.underline,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      );
    } else {
      return Text(
        text,
        style: TextStyle(
          color: isCurrentUser
              ? Theme.of(context).colorScheme.onPrimary
              : Theme.of(context).colorScheme.onSurface,
        ),
        textAlign: TextAlign.end,
      );
    }
  }

  Uri? _extractMapUri(String text) {
    if (text.isEmpty) return null;

    final lower = text.toLowerCase();
    if (lower.contains('google.com/maps') ||
        lower.contains('maps.apple.com') ||
        lower.startsWith('geo:')) {
      return Uri.tryParse(text);
    }

    // Parse plain coordinates like: 33.3152, 44.3661
    final coordRegex = RegExp(r'(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)');
    final match = coordRegex.firstMatch(text);
    if (match == null) return null;

    final lat = double.tryParse(match.group(1)!);
    final lng = double.tryParse(match.group(2)!);
    if (lat == null || lng == null) return null;

    return Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$lat,$lng',
    );
  }

  Future<void> _launchExternalUri(Uri uri) async {
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        debugPrint('Could not launch uri: $uri');
      }
    } catch (e) {
      debugPrint('Error launching uri $uri: $e');
    }
  }
}
