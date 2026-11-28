const { test } = require('node:test');
const assert = require('node:assert');
const { createWhatsAppCode } = require('../otp_whatsapp.js');
const { createSms } = require('../sms.js');

test('WhatsApp code goes to the joined number through the sandbox, with the code', async () => {
  let seen;
  const w = createWhatsAppCode({ accountSid: 'AC1', authToken: 't', from: '+14155238886', fetchFn: async (u, o) => { seen = o; return { ok: true, status: 201 }; } });
  await w.sendCode('+919848012345', '123456');
  const form = new URLSearchParams(seen.body);
  assert.equal(form.get('To'), 'whatsapp:+919848012345');
  assert.match(form.get('Body'), /123456/);
});

test('SMS test switch sends the predefined trial template only', async () => {
  let seen;
  const s = createSms({ accountSid: 'AC1', authToken: 't', from: '+15550001', to: '+919848012345', useSample: true, fetchFn: async (u, o) => { seen = o; return { ok: true, status: 201 }; } });
  await s.send('app.test');
  assert.equal(new URLSearchParams(seen.body).get('Body'), 'sms_appointment_reminders');
});
