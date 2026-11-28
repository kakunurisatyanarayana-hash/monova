// Email through the Mailtrap sandbox. The sandbox catches every email in its own inbox, so nothing reaches a real person.
// The token and inbox id come from the host's secret settings (MAILTRAP_TOKEN, MAILTRAP_INBOX_ID), never from this file.
// Emails always go to one fixed sandbox address, so no customer address is ever sent to the server.
const SANDBOX_TO = process.env.MAILTRAP_TO || 'sandbox-recipient@monova.example';

function createMailer({ token, inboxId, fetchFn = globalThis.fetch }) {
  const enabled = Boolean(token && inboxId);
  return {
    enabled,
    async send(template) {
      if (!enabled) throw new Error('email sandbox is not set up on this server');
      const res = await fetchFn(`https://sandbox.api.mailtrap.io/api/send/${inboxId}`, {
        method: 'POST',
        headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
        body: JSON.stringify({
          from: { email: 'test@monova.example', name: 'Monova test' },
          to: [{ email: SANDBOX_TO }],
          subject: `Monova test: ${template}`,
          text: `Test message "${template}". Made-up content only. Nothing personal.`,
          category: 'test',
        }),
      });
      if (!res.ok) throw new Error(`the email sandbox answered ${res.status}`);
      return true;
    },
  };
}

module.exports = { createMailer, SANDBOX_TO };

// Real email through Mailtrap Sending. Used only when MAILTRAP_MODE=sending is set on the host.
// The recipient address is used to send the email and is never stored or logged; only a hash is kept.
// The sender address must be on a domain verified in the Mailtrap account (MAILTRAP_FROM).
function createRealMailer({ token, from, fetchFn = globalThis.fetch }) {
  const enabled = Boolean(token && from);
  return {
    enabled,
    async sendTo(to, template) {
      if (!enabled) throw new Error('real email is not set up on this server');
      if (typeof to !== 'string' || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(to)) throw new Error('recipient address is not valid');
      const res = await fetchFn('https://send.api.mailtrap.io/api/send', {
        method: 'POST',
        headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
        body: JSON.stringify({
          from: { email: from, name: 'Monova' },
          to: [{ email: to }],
          subject: `Monova: ${template}`,
          text: `This is a message from Monova (${template}).`,
          category: 'monova',
        }),
      });
      if (!res.ok) throw new Error(`Mailtrap answered ${res.status}`);
      return true;
    },
  };
}

module.exports.createRealMailer = createRealMailer;

// Real email through Twilio SendGrid. Used only when MAIL_PROVIDER=sendgrid is set on the host.
// The API key comes from SENDGRID_API_KEY, the verified sender from SENDGRID_FROM. The address is used once and not stored.
function createSendgrid({ apiKey, from, fetchFn = globalThis.fetch }) {
  const enabled = Boolean(apiKey && from);
  return {
    enabled,
    async sendTo(to, template) {
      if (!enabled) throw new Error('SendGrid is not set up on this server');
      if (typeof to !== 'string' || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(to)) throw new Error('recipient address is not valid');
      const res = await fetchFn('https://api.sendgrid.com/v3/mail/send', {
        method: 'POST',
        headers: { Authorization: `Bearer ${apiKey}`, 'Content-Type': 'application/json' },
        body: JSON.stringify({
          personalizations: [{ to: [{ email: to }] }],
          from: { email: from, name: 'Monova' },
          subject: `Monova: ${template}`,
          content: [{ type: 'text/plain', value: `This is a message from Monova (${template}).` }],
        }),
      });
      if (res.status !== 202 && !res.ok) throw new Error(`SendGrid answered ${res.status}`);
      return true;
    },
  };
}

module.exports.createSendgrid = createSendgrid;

// Real email through Twilio Email (comms API). Used only when MAIL_PROVIDER=twilio is set on the host.
// It uses the same Account SID and Auth Token as SMS. The sender is your Twilio email address (TWILIO_EMAIL_FROM).
// The recipient address is used once and not stored.
// Twilio's trial only accepts content that matches one of its approved templates. This is the approved sample.
// Used only for testing the app-to-Twilio path, when TWILIO_EMAIL_TEMPLATE=sample is set on the host.
const TWILIO_SAMPLE = {
  subject: 'Your Order Has Been Confirmed!',
  html: '<p><b>This is a test email from Twilio.</b></p><h2>Thank you for your order!</h2><p>We are excited to let you know that your order has been confirmed and is being processed.</p><p>You will receive a shipping confirmation email once your items are on their way.</p><p>Order Number: #12345</p><p>Thank you for shopping with us!</p><p>Best regards,<br/>The Team</p>',
};

function createTwilioEmail({ accountSid, authToken, from, useSample = false, fetchFn = globalThis.fetch }) {
  const enabled = Boolean(accountSid && authToken && from);
  return {
    enabled,
    async sendTo(to, template) {
      if (!enabled) throw new Error('Twilio Email is not set up on this server');
      if (typeof to !== 'string' || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(to)) throw new Error('recipient address is not valid');
      const auth = Buffer.from(`${accountSid}:${authToken}`).toString('base64');
      const res = await fetchFn('https://comms.twilio.com/v1/Emails', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Authorization: `Basic ${auth}` },
        body: JSON.stringify({
          from: { address: from, name: useSample ? 'Trial with Twilio' : 'Monova' },
          to: [{ address: to }],
          content: {
            subject: useSample ? TWILIO_SAMPLE.subject : `Monova: ${template}`,
            html: useSample ? TWILIO_SAMPLE.html : `<p>This is a message from Monova (${template}).</p>`,
          },
        }),
      });
      if (!res.ok) throw new Error(`Twilio Email answered ${res.status}`);
      return true;
    },
  };
}

module.exports.createTwilioEmail = createTwilioEmail;
