const { test } = require('node:test');
const assert = require('node:assert');
const { createTwilioEmail } = require('../mailer.js');

test('Twilio Email is off until the account and sender are set', async () => {
  const t = createTwilioEmail({ accountSid: 'AC1', authToken: '', from: '' });
  assert.equal(t.enabled, false);
  await assert.rejects(() => t.sendTo('a@b.com', 'x'), /not set up/);
});

test('posts to the comms Emails endpoint with basic auth', async () => {
  let seen;
  const t = createTwilioEmail({ accountSid: 'AC123', authToken: 'tok', from: 'AC123@twilio.email', fetchFn: async (u, o) => { seen = { u, o }; return { ok: true, status: 200 }; } });
  assert.equal(await t.sendTo('customer@example.com', 'rent.reminder'), true);
  assert.equal(seen.u, 'https://comms.twilio.com/v1/Emails');
  assert.equal(seen.o.headers.Authorization, 'Basic ' + Buffer.from('AC123:tok').toString('base64'));
  assert.equal(JSON.parse(seen.o.body).to[0].address, 'customer@example.com');
});

test('a refused request is reported and a bad address is refused first', async () => {
  let called = false;
  const t = createTwilioEmail({ accountSid: 'AC1', authToken: 't', from: 'AC1@twilio.email', fetchFn: async () => { called = true; return { ok: false, status: 401 }; } });
  await assert.rejects(() => t.sendTo('bad', 'x'), /not valid/);
  assert.equal(called, false);
  await assert.rejects(() => t.sendTo('ok@example.com', 'x'), /401/);
});

test('sample mode sends the approved Twilio content exactly', async () => {
  let seen;
  const t = createTwilioEmail({ accountSid: 'AC1', authToken: 't', from: 'AC1@twilio.email', useSample: true, fetchFn: async (u, o) => { seen = o; return { ok: true, status: 200 }; } });
  await t.sendTo('me@example.com', 'app.test');
  const body = JSON.parse(seen.body);
  assert.equal(body.content.subject, 'Your Order Has Been Confirmed!');
  assert.match(body.content.html, /Order Number: #12345/);
});
