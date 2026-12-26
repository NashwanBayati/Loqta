'use strict';

// Authenticated message writes use sender_id. Do not trust an arbitrary
// receiverId supplied by a client or include private content in lock-screen
// notifications. Require exactly two consistent participants from the chat.
function resolveChatNotificationTarget(chat, message) {
  if (!chat || !message) return null;
  const ids = Array.isArray(chat.participant_ids)
    ? chat.participant_ids
    : [chat.participant_id_1, chat.participant_id_2];
  if (ids.length !== 2 || ids.some(id => typeof id !== 'string' || !id || id.includes('/')) ||
      ids[0] === ids[1]) return null;
  if ((chat.participant_id_1 && !ids.includes(chat.participant_id_1)) ||
      (chat.participant_id_2 && !ids.includes(chat.participant_id_2))) return null;
  const senderId = message.sender_id;
  if (typeof senderId !== 'string' || !ids.includes(senderId)) return null;
  return {senderId, receiverId: ids.find(id => id !== senderId)};
}

module.exports = {resolveChatNotificationTarget};
