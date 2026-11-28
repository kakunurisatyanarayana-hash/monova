const { test } = require('node:test');
const assert = require('node:assert');
const { createSms } = require('../sms.js');

test('disabled until every secret is set', async () => {
  const s = createSms({ accountSid: 'AC1', authToken: '', from: '+1', to: '+2' });
  assert.equal(s.enabled, false);
  await assert.rejects(() => s.send('app.test'), /not set up/);
});

test('sends one made-up text to the single test recipient, with basic auth', async () => {
  let seen;
  const fakeFetch = async (url, opts) => {
    seen = { url, opts };
    return { ok: true, status: 201 };
  };
  const s = createSms({ accountSid: 'AC123', authToken: 'tok', from: '+15550001', to: '+15550002', fetchFn: fakeFetch });
  assert.equal(await s.send('bill.added'), true);
  assert.equal(seen.url, 'https://api.twilio.com/2010-04-01/Accounts/AC123/Messages.json');
  assert.equal(seen.opts.headers.Authorization, 'Basic ' + Buffer.from('AC123:tok').toString('base64'));
  const form = new URLSearchParams(seen.opts.body);
  assert.equal(form.get('To'), '+15550002');
  assert.match(form.get('Body'), /bill\.added/);
});

test('a refused text is reported', async () => {
  const s = createSms({ accountSid: 'AC1', authToken: 't', from: '+1', to: '+2', fetchFn: async () => ({ ok: false, status: 401 }) });
  await assert.rejects(() => s.send('app.test'), /401/);
});

test('WhatsApp sandbox adds the whatsapp: prefix to both numbers', async () => {
  let seen;
  const s = createSms({ accountSid: 'AC1', authToken: 't', from: '+14155238886', to: '+15550002', whatsapp: true, fetchFn: async (u, o) => { seen = o; return { ok: true, status: 201 }; } });
  await s.send('invite.sent');
  const form = new URLSearchParams(seen.body);
  assert.equal(form.get('To'), 'whatsapp:+15550002');
  assert.equal(form.get('From'), 'whatsapp:+14155238886');
});
