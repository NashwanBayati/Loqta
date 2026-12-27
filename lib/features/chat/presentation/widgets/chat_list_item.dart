import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/utils/map_destination.dart';

String chatPreviewText(String lastMessage, {required bool isLocation, required bool arabic}) {
  final text = lastMessage.trim();
  final uri = Uri.tryParse(text);
  if (isLocation || MapDestination.fromText(text) != null ||
      (uri != null && MapDestination.isTrustedMapLink(uri))) return arabic ? '📍 موقع مشترك' : '📍 Shared location';
  if (text.startsWith('https://wa.me/') || text == 'واتساب') {
    return arabic ? 'رقم واتساب مشترك' : 'Shared WhatsApp contact';
  }
  return text;
}

String supportCategoryLabel(String? category, bool ar) => switch(category) {
  'complaint' => ar ? 'شكوى' : 'Complaint',
  'suggestion' => ar ? 'اقتراح تطوير' : 'Suggestion',
  'support' => ar ? 'دعم فني' : 'Support',
  _ => ar ? 'الإدارة' : 'Administration',
};

class ChatListItem extends StatelessWidget {
  final String chatId, otherUserName, lastMessage;
  final String? otherUserAvatar, productTitle, productImageUrl, supportCategory, supportSubject;
  final DateTime lastMessageTime;
  final bool isLocationMessage;
  final int unreadCount;
  final VoidCallback onTap;

  const ChatListItem({super.key, required this.chatId, required this.otherUserName,
    this.otherUserAvatar, required this.lastMessage, required this.lastMessageTime,
    this.isLocationMessage = false, this.productTitle, this.productImageUrl,
    this.unreadCount = 0, required this.onTap, this.supportCategory, this.supportSubject});

  Widget _image(String? url, {required double size, required IconData fallback}) {
    final placeholder = SizedBox(width: size, height: size, child: Icon(fallback));
    if (url == null || url.isEmpty) return placeholder;
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return Image.network(url, width: size, height: size, fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => placeholder);
    }
    if (url.startsWith('assets/')) {
      return Image.asset(url, width: size, height: size, fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => placeholder);
    }
    return placeholder;
  }

  @override
  Widget build(BuildContext context) {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    final colors = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final time = DateUtils.isSameDay(now, lastMessageTime)
      ? DateFormat.Hm().format(lastMessageTime.toLocal())
      : DateFormat.Md().format(lastMessageTime.toLocal());
    final preview = chatPreviewText(lastMessage, isLocation: isLocationMessage, arabic: ar);
    final support = supportCategory != null;
    final subject = support ? supportSubject ?? productTitle : productTitle;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Material(
        color: unreadCount > 0 ? colors.primaryContainer.withValues(alpha: .36) : colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
          key: ValueKey('chat-card:$chatId'),
          onTap: onTap, borderRadius: BorderRadius.circular(15),
          child: Padding(padding: const EdgeInsets.all(11), child: Row(children: [
            ClipOval(child: ColoredBox(color: colors.primary.withValues(alpha: .08),
              child: _image(otherUserAvatar, size: 46, fallback: support ? Icons.support_agent : Icons.person_outline))),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(otherUserName, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: unreadCount > 0 ? FontWeight.w900 : FontWeight.w700))),
                Text(time, style: Theme.of(context).textTheme.labelSmall),
              ]),
              if (subject != null && subject.trim().isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(support ? '${supportCategoryLabel(supportCategory, ar)}: $subject' : subject,
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: colors.primary, fontSize: 12, fontWeight: FontWeight.w700)),
              ],
              const SizedBox(height: 4),
              Row(children: [
                Expanded(child: Text(preview.isEmpty ? (ar ? 'ابدأ المحادثة' : 'Start a conversation') : preview,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall)),
                if (unreadCount > 0)
                  Container(
                    key: ValueKey('unread:$chatId'),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(color: const Color(0xFFF97316),
                      borderRadius: BorderRadius.circular(20)),
                    child: Text(unreadCount > 99 ? '99+' : '$unreadCount',
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
              ]),
            ])),
            if (!support && productImageUrl?.isNotEmpty == true) ...[
              const SizedBox(width: 8),
              ClipRRect(borderRadius: BorderRadius.circular(9),
                child: _image(productImageUrl, size: 45, fallback: Icons.image_outlined)),
            ],
            if (support) ...[
              const SizedBox(width: 8),
              const Icon(Icons.support_agent, size: 25, color: Color(0xFF0C6476)),
            ],
          ])),
        ),
      ),
    );
  }
}
