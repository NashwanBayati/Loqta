import 'package:flutter/material.dart';
import 'dart:io';

class ChatListItem extends StatelessWidget {
  final String chatId;
  final String otherUserName;
  final String? otherUserAvatar;
  final String lastMessage;
  final DateTime lastMessageTime;
  final bool isLocationMessage;
  final String? productTitle;
  final String? productImageUrl;
  final int unreadCount;
  final VoidCallback onTap;

  const ChatListItem({
    required this.chatId,
    required this.otherUserName,
    this.otherUserAvatar,
    required this.lastMessage,
    required this.lastMessageTime,
    this.isLocationMessage = false,
    this.productTitle,
    this.productImageUrl,
    this.unreadCount = 0,
    required this.onTap,
  });

  String _formatTime(DateTime dateTime) {
    final day = dateTime.day.toString().padLeft(2, '0');
    final month = dateTime.month.toString().padLeft(2, '0');
    final year = dateTime.year;
    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    return '$day/$month/$year $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    // Prefer product image; fallback to user avatar.
    final imageUrl = productImageUrl ?? otherUserAvatar;
    final displayName = productTitle ?? otherUserName;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(productImageUrl != null ? 8 : 28),
        child: imageUrl != null
            ? _buildLeadingImage(context, imageUrl)
            : CircleAvatar(
                radius: 28,
                backgroundColor:
                    Theme.of(context).colorScheme.primary.withOpacity(0.12),
                child: Icon(
                  Icons.image_outlined,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
      ),
      title: Text(
        displayName,
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Wenn Produkttitel vorhanden, zeige Benutzername als Untertitel
          if (productTitle != null) ...[
            Text(
              otherUserName,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: Theme.of(context).textTheme.bodySmall?.color,
                  ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
          ],
          Row(
            children: [
              if (isLocationMessage)
                const Padding(
                  padding: EdgeInsets.only(right: 4),
                  child: Text('📍'),
                ),
              Expanded(
                child: Text(
                  lastMessage,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).textTheme.bodySmall?.color,
                      ),
                ),
              ),
            ],
          ),
        ],
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            _formatTime(lastMessageTime),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? const Color(0xFFF97316)
                      : Theme.of(context).textTheme.labelSmall?.color,
                  fontWeight: FontWeight.w600,
                ),
          ),
          if (unreadCount > 0) ...[
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.red,
                borderRadius: BorderRadius.circular(10),
              ),
              constraints: const BoxConstraints(
                minWidth: 20,
                minHeight: 20,
              ),
              child: Text(
                unreadCount > 99 ? '99+' : unreadCount.toString(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ],
      ),
      onTap: onTap,
    );
  }

  Widget _buildLeadingImage(BuildContext context, String imageUrl) {
    final normalized = imageUrl.trim();
    final isNetwork =
        normalized.startsWith('http://') || normalized.startsWith('https://');
    final isFilePath = normalized.startsWith('/') ||
        normalized.startsWith('file://') ||
        normalized.contains('\\');

    Widget fallback() {
      return CircleAvatar(
        radius: 28,
        backgroundColor:
            Theme.of(context).colorScheme.primary.withOpacity(0.12),
        child: Icon(
          Icons.image_not_supported_outlined,
          color: Theme.of(context).colorScheme.primary,
        ),
      );
    }

    if (isNetwork) {
      return Image.network(
        normalized,
        width: 56,
        height: 56,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback(),
      );
    }

    if (isFilePath) {
      return Image.file(
        File(normalized.replaceFirst('file://', '')),
        width: 56,
        height: 56,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback(),
      );
    }

    return fallback();
  }
}
