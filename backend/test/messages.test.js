const { test } = require('node:test');
const assert = require('node:assert');
const { createMessageStore } = require('../messages.js');

test('channels and templates are checked', () => {
  const store = createMessageStore({ salt: 's' });
  assert.throws(() => store.record('fax', 'rent.reminder', 'a@b.com'), /channel/);
  assert.throws(() => store.record('email', 'Rent Reminder for Ravi', 'a@b.com'), /template/);
  assert.equal(store.record('email', 'rent.reminder', 'a@b.com').channel, 'email');
});

test('recipients are stored as hashes, never as the address or number', () => {
  const store = createMessageStore({ salt: 's' });
  const item = store.record('sms', 'bill.added', '9848012345');
  assert.ok(!JSON.stringify(item).includes('9848012345'));
  assert.equal(item.recipientHash.length, 64);
  assert.match(item.status, /nothing was really sent/);
});

test('a code works once, and only for the right target', () => {
  let now = 1000;
  const store = createMessageStore({ salt: 's', clock: () => now });
  const code = store.requestCode('email', 'owner@example.com');
  assert.equal(store.checkCode('email', 'other@example.com', code), false);
  assert.equal(store.checkCode('email', 'owner@example.com', '000000x'), false);
  assert.equal(store.checkCode('email', 'owner@example.com', code), true);
  assert.equal(store.checkCode('email', 'owner@example.com', code), false, 'second use is refused');
});

test('a code expires after ten minutes', () => {
  let now = 1000;
  const store = createMessageStore({ salt: 's', clock: () => now });
  const code = store.requestCode('sms', '9848012345');
  now += 11 * 60000;
  assert.equal(store.checkCode('sms', '9848012345', code), false);
});

test('a message can be recorded without any recipient detail', () => {
  const store = createMessageStore({ salt: 's' });
  const item = store.record('whatsapp', 'invite.sent');
  assert.equal(item.channel, 'whatsapp');
  assert.equal(item.recipientHash.length, 64);
});
