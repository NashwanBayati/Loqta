'use strict';
const {test} = require('node:test');
const assert = require('node:assert/strict');
const {resolveChatNotificationTarget: target} = require('../chat-notification-target');
const chat = {participant_id_1: 'one', participant_id_2: 'two', participant_ids: ['one', 'two']};
test('derive the true participant even when client supplies a different receiver', () => {
  assert.deepEqual(target(chat, {sender_id: 'one', receiverId: 'outsider'}),
    {senderId: 'one', receiverId: 'two'});
});
test('support initial message and legacy membership have the same safe routing', () => {
  assert.deepEqual(target({...chat, chat_type: 'support'}, {sender_id: 'two'}),
    {senderId: 'two', receiverId: 'one'});
  assert.deepEqual(target({participant_id_1: 'one', participant_id_2: 'two'},
    {sender_id: 'one'}), {senderId: 'one', receiverId: 'two'});
});
test('reject invalid memberships and senders', () => {
  assert.equal(target(chat, {sender_id: 'outsider', receiverId: 'one'}), null);
  assert.equal(target(chat, {senderId: 'one'}), null);
  assert.equal(target({...chat, participant_ids: ['one', 'two', 'outsider']}, {sender_id: 'one'}), null);
  assert.equal(target({...chat, participant_id_2: 'outsider'}, {sender_id: 'one'}), null);
  assert.equal(target(null, {sender_id: 'one'}), null);
});
