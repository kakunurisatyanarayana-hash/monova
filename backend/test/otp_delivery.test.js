const { test } = require('node:test');
const assert = require('node:assert');
const { createOtpDelivery } = require('../otp_delivery.js');

test('email code goes through Twilio Email with the code in the message', async () => {
  let seen;
  const d = createOtpDelivery({
    env: { MAIL_PROVIDER: 'twilio', TWILIO_ACCOUNT_SID: 'AC1', TWILIO_AUTH_TOKEN: 't', TWILIO_EMAIL_FROM: 'AC1@twilio.email' },
    fetchFn: async (u, o) => {
      seen = { u, o };
      return { ok: true, status: 200 };
    },
  });
  await d.sendEmailCode('person@example.com', '123456');
  assert.equal(seen.u, 'https://comms.twilio.com/v1/Emails');
  assert.match(seen.o.body, /123456/);
  assert.equal(JSON.parse(seen.o.body).to[0].address, 'person@example.com');
});

test('email code is refused without a real provider, and never uses the sandbox', async () => {
  const d = createOtpDelivery({
    env: { MAIL_PROVIDER: '' },
    fetchFn: async () => {
      throw new Error('should not be called');
    },
  });
  await assert.rejects(() => d.sendEmailCode('a@b.com', '1'), /no real email provider/);
});

test('SMS code needs a + number and goes to Twilio', async () => {
  let seen;
  const d = createOtpDelivery({
    env: { TWILIO_ACCOUNT_SID: 'AC1', TWILIO_AUTH_TOKEN: 't', TWILIO_FROM: '+15550001' },
    fetchFn: async (u, o) => {
      seen = { u, o };
      return { ok: true, status: 201 };
    },
  });
  await assert.rejects(() => d.sendSmsCode('9848012345', '1'), /must start with/);
  await d.sendSmsCode('+919848012345', '654321');
  assert.equal(new URLSearchParams(seen.o.body).get('To'), '+919848012345');
  assert.match(new URLSearchParams(seen.o.body).get('Body'), /654321/);
});
