// Sends one-time codes for sign-up. Codes must really reach the person, so this uses the configured provider only
// (never the sandbox). Email uses MAIL_PROVIDER (twilio, sendgrid, or mailtrap with MAILTRAP_MODE=sending).
// SMS uses the Twilio account. Addresses and numbers are used once and not stored.
const EMAIL_PATTERN = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const PHONE_PATTERN = /^\+\d{8,15}$/;

function createOtpDelivery({ env, fetchFn = globalThis.fetch }) {
  const text = (code) =>
    `Your Monova sign-up code is ${code}. It expires in 10 minutes. If you did not ask for it, ignore this message.`;

  async function sendEmailCode(to, code) {
    if (!EMAIL_PATTERN.test(to)) throw new Error('email address is not valid');
    const provider = env.MAIL_PROVIDER;
    if (provider === 'twilio') {
      if (!env.TWILIO_ACCOUNT_SID || !env.TWILIO_AUTH_TOKEN || !env.TWILIO_EMAIL_FROM) {
        throw new Error('Twilio Email is not set up');
      }
      const auth = Buffer.from(`${env.TWILIO_ACCOUNT_SID}:${env.TWILIO_AUTH_TOKEN}`).toString('base64');
      const res = await fetchFn('https://comms.twilio.com/v1/Emails', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Authorization: `Basic ${auth}` },
        body: JSON.stringify({
          from: { address: env.TWILIO_EMAIL_FROM, name: 'Monova' },
          to: [{ address: to }],
          content: { subject: 'Your Monova sign-up code', html: `<p>${text(code)}</p>` },
        }),
      });
      if (!res.ok) {
        // Pass Twilio's own reason on, so the cause is visible on the screen.
        let reason = '';
        try {
          const data = await res.json();
          const detail = data && (data.message || (data.errors && data.errors[0] && data.errors[0].message));
          reason = detail ? ` (${detail})` : '';
        } catch {
          reason = '';
        }
        throw new Error(`Twilio Email answered ${res.status}${reason}`);
      }
      return;
    }
    if (provider === 'sendgrid') {
      if (!env.SENDGRID_API_KEY || !env.SENDGRID_FROM) throw new Error('SendGrid is not set up');
      const res = await fetchFn('https://api.sendgrid.com/v3/mail/send', {
        method: 'POST',
        headers: { Authorization: `Bearer ${env.SENDGRID_API_KEY}`, 'Content-Type': 'application/json' },
        body: JSON.stringify({
          personalizations: [{ to: [{ email: to }] }],
          from: { email: env.SENDGRID_FROM, name: 'Monova' },
          subject: 'Your Monova sign-up code',
          content: [{ type: 'text/plain', value: text(code) }],
        }),
      });
      if (res.status !== 202 && !res.ok) throw new Error(`SendGrid answered ${res.status}`);
      return;
    }
    if (env.MAILTRAP_MODE === 'sending') {
      if (!env.MAILTRAP_TOKEN || !env.MAILTRAP_FROM) throw new Error('Mailtrap Sending is not set up');
      const res = await fetchFn('https://send.api.mailtrap.io/api/send', {
        method: 'POST',
        headers: { Authorization: `Bearer ${env.MAILTRAP_TOKEN}`, 'Content-Type': 'application/json' },
        body: JSON.stringify({
          from: { email: env.MAILTRAP_FROM, name: 'Monova' },
          to: [{ email: to }],
          subject: 'Your Monova sign-up code',
          text: text(code),
          category: 'signup',
        }),
      });
      if (!res.ok) throw new Error(`Mailtrap answered ${res.status}`);
      return;
    }
    throw new Error('no real email provider is set up (MAIL_PROVIDER)');
  }

  async function sendSmsCode(to, code) {
    if (!PHONE_PATTERN.test(to)) throw new Error('mobile number must start with + and the country code');
    if (!env.TWILIO_ACCOUNT_SID || !env.TWILIO_AUTH_TOKEN || !env.TWILIO_FROM) {
      throw new Error('Twilio SMS is not set up');
    }
    const auth = Buffer.from(`${env.TWILIO_ACCOUNT_SID}:${env.TWILIO_AUTH_TOKEN}`).toString('base64');
    const body = new URLSearchParams({ To: to, From: env.TWILIO_FROM, Body: text(code) });
    const res = await fetchFn(`https://api.twilio.com/2010-04-01/Accounts/${env.TWILIO_ACCOUNT_SID}/Messages.json`, {
      method: 'POST',
      headers: { Authorization: `Basic ${auth}`, 'Content-Type': 'application/x-www-form-urlencoded' },
      body: body.toString(),
    });
    if (!res.ok) {
      // Twilio explains the refusal in its reply (for example an unverified number or a wrong sender). Pass that reason on.
      let reason = '';
      try {
        const data = await res.json();
        reason = data && data.message ? ` (${data.code ? 'code ' + data.code + ': ' : ''}${data.message})` : '';
      } catch {
        reason = '';
      }
      throw new Error(`Twilio answered ${res.status}${reason}`);
    }
  }

  return { sendEmailCode, sendSmsCode };
}

module.exports = { createOtpDelivery };
