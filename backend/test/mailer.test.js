const { test } = require('node:test');
const assert = require('node:assert');
const { createMailer } = require('../mailer.js');

test('disabled without a token and inbox', async () => {
  const m = createMailer({ token: '', inboxId: '' });
  assert.equal(m.enabled, false);
  await assert.rejects(() => m.send('app.test'), /not set up/);
});

test('sends to the sandbox inbox with the token, and a made-up body', async () => {
  let seen;
  const fakeFetch = async (url, opts) => {
    seen = { url, opts };
    return { ok: true, status: 200 };
  };
  const m = createMailer({ token: 'secret-token', inboxId: '1234', fetchFn: fakeFetch });
  assert.equal(await m.send('rent.reminder'), true);
  assert.equal(seen.url, 'https://sandbox.api.mailtrap.io/api/send/1234');
  assert.equal(seen.opts.headers.Authorization, 'Bearer secret-token');
  const body = JSON.parse(seen.opts.body);
  assert.equal(body.subject, 'Monova test: rent.reminder');
  assert.ok(!seen.opts.body.includes('@example.com') || body.to[0].email.endsWith('monova.example'));
});

test('a refused request is reported', async () => {
  const m = createMailer({ token: 't', inboxId: '1', fetchFn: async () => ({ ok: false, status: 401 }) });
  await assert.rejects(() => m.send('app.test'), /401/);
});
