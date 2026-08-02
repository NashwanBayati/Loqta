class ChatPresenceService {
  ChatPresenceService._();

  static String? _activeChatId;

  static String? get activeChatId => _activeChatId;

  static void setActiveChat(String? chatId) {
    _activeChatId = (chatId == null || chatId.isEmpty) ? null : chatId;
  }
}
