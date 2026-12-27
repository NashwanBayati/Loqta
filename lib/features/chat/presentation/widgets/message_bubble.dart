import 'dart:io';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/utils/map_destination.dart';
import '../../../../core/widgets/map_app_picker.dart';
import '../../models/chat_message.dart';
import 'private_chat_image.dart';
import '../../constants/chat_constants.dart';
import 'package:intl/intl.dart' show DateFormat;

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

  Widget _buildMessageImage(String path) => PrivateChatImage(
    path: path, chatId: message.chatId, senderId: message.senderId,
    width: 78, height: 78, fit: BoxFit.cover);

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
                  return InteractiveViewer(
                    minScale: 0.8,
                    maxScale: 4,
                    child: Center(child: PrivateChatImage(
                      path: path, chatId: message.chatId,
                      senderId: message.senderId, fit: BoxFit.contain)),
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
        final point = MapDestination.fromCoordinates(message.latitude, message.longitude) ??
            MapDestination.fromText(message.text);
        if (point != null) {
          showMapAppPicker(context, point);
        } else {
          final uri = Uri.tryParse(message.text.trim());
          if (uri != null && MapDestination.isTrustedMapLink(uri)) {
            _launchExternalUri(uri);
          }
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
                Localizations.localeOf(context).languageCode == 'ar' ? 'افتح في تطبيق الخرائط' : 'Open in maps',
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

  Widget _buildTextOrLinks(BuildContext context) {
    final text = message.text.trim();
    final isWhatsAppLink = RegExp(r'^https://wa\.me/\+?[1-9][0-9]{6,14}$').hasMatch(text);
    final destination = MapDestination.fromText(text);
    final rawUri = Uri.tryParse(text);
    final mapUri = rawUri != null && MapDestination.isTrustedMapLink(rawUri) ? rawUri : null;

    if (isWhatsAppLink) {
      return InkWell(
        onTap: () async {
          await _launchExternalUri(Uri.parse(text.replaceFirst('wa.me/+', 'wa.me/')));
        },
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.chat, color: Colors.green, size: 20),
            const SizedBox(width: 6),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('افتح واتساب', style: TextStyle(
                    color: isCurrentUser ? Theme.of(context).colorScheme.onPrimary : Colors.green,
                    decoration: TextDecoration.underline, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 3),
                  Text('+${text.split('/').last.replaceFirst('+', '')}',
                    textDirection: TextDirection.ltr,
                    style: TextStyle(fontSize: 12, color: isCurrentUser
                      ? Theme.of(context).colorScheme.onPrimary : Theme.of(context).colorScheme.onSurface)),
                ],
              ),
            ),
          ],
        ),
      );
    } else if (destination != null || mapUri != null) {
      return InkWell(
        onTap: () async {
          if (destination != null) {
            await showMapAppPicker(context, destination);
          } else {
            await _launchExternalUri(mapUri!);
          }
        },
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.location_on, color: Colors.red, size: 20),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                Localizations.localeOf(context).languageCode == 'ar' ? 'افتح الموقع على الخريطة' : 'Open location on map',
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

  Future<void> _launchExternalUri(Uri uri) async {
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        debugPrint('Could not launch external link');
      }
    } catch (e) {
      debugPrint('Error launching external link');
    }
  }
}
