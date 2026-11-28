const { test } = require('node:test');
const assert = require('node:assert');
const { createRealMailer } = require('../mailer.js');

test('real email is off until a token and a verified sender are set', async () => {
  const m = createRealMailer({ token: '', from: '' });
  assert.equal(m.enabled, false);
  await assert.rejects(() => m.sendTo('a@b.com', 'x'), /not set up/);
});

test('sends to the given address through the Sending API', async () => {
  let seen;
  const m = createRealMailer({ token: 't', from: 'hello@verified.example', fetchFn: async (u, o) => { seen = { u, o }; return { ok: true, status: 200 }; } });
  assert.equal(await m.sendTo('customer@example.com', 'rent.reminder'), true);
  assert.equal(seen.u, 'https://send.api.mailtrap.io/api/send');
  assert.equal(JSON.parse(seen.o.body).to[0].email, 'customer@example.com');
});

test('a bad address is refused before anything is sent', async () => {
  let called = false;
  const m = createRealMailer({ token: 't', from: 'hello@verified.example', fetchFn: async () => { called = true; return { ok: true, status: 200 }; } });
  await assert.rejects(() => m.sendTo('not-an-address', 'x'), /not valid/);
  assert.equal(called, false);
});
