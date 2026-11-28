const { test } = require('node:test');
const assert = require('node:assert');
const { createSendgrid } = require('../mailer.js');

test('SendGrid is off until a key and a verified sender are set', async () => {
  const s = createSendgrid({ apiKey: '', from: '' });
  assert.equal(s.enabled, false);
  await assert.rejects(() => s.sendTo('a@b.com', 'x'), /not set up/);
});

test('sends through the v3 mail API with the key, and accepts 202', async () => {
  let seen;
  const s = createSendgrid({ apiKey: 'SG.key', from: 'me@verified.example', fetchFn: async (u, o) => { seen = { u, o }; return { ok: true, status: 202 }; } });
  assert.equal(await s.sendTo('customer@example.com', 'rent.reminder'), true);
  assert.equal(seen.u, 'https://api.sendgrid.com/v3/mail/send');
  assert.equal(seen.o.headers.Authorization, 'Bearer SG.key');
  assert.equal(JSON.parse(seen.o.body).personalizations[0].to[0].email, 'customer@example.com');
});

test('a bad address is refused before sending, and a refused request is reported', async () => {
  let called = false;
  const s = createSendgrid({ apiKey: 'SG.key', from: 'me@verified.example', fetchFn: async () => { called = true; return { ok: false, status: 403 }; } });
  await assert.rejects(() => s.sendTo('nope', 'x'), /not valid/);
  assert.equal(called, false);
  await assert.rejects(() => s.sendTo('ok@example.com', 'x'), /403/);
});
