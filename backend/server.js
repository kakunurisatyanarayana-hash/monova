// Monova test backend. Plain Node.js, no packages, so it runs on any free host.
// Endpoints (all but /health need the test token in the x-test-token header):
//   GET  /health                 -> status, no secret needed
//   POST /events                 -> queue one event (JSON)
//   GET  /events?limit=50        -> newest queued events
//   POST /messages               -> record one message with the test sender (email, sms or whatsapp)
//   GET  /messages?limit=50      -> newest messages and their status
//   POST /otp/request            -> make a one-time code (test: the code is returned)
//   POST /otp/verify             -> check a one-time code
// Nothing is really sent. Free hosts can wipe the disk on restart, so this is for testing only.
const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');
const { createMessageStore } = require('./messages.js');
const { createMailer, createRealMailer, createSendgrid, createTwilioEmail } = require('./mailer.js');
const { createSms } = require('./sms.js');
const { createOtpDelivery } = require('./otp_delivery.js');
const { createWhatsAppCode } = require('./otp_whatsapp.js');

const PORT = Number(process.env.PORT || 8080);
const TOKEN = process.env.TEST_TOKEN || '';
const FILE = process.env.QUEUE_FILE || path.join(__dirname, 'queue.json');
const SALT = process.env.MESSAGE_SALT || 'monova-test-salt';
const MAX_EVENTS = 5000;
const MAX_BODY = 64 * 1024;

// The browser test build runs on another address, so allow it to call this server.
// The token still has to match, so no one else can use the queue.
const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, x-test-token',
};

const messageStore = createMessageStore({ salt: SALT });
const otpDelivery = createOtpDelivery({ env: process.env });
const whatsappCode = createWhatsAppCode({ accountSid: process.env.TWILIO_ACCOUNT_SID || '', authToken: process.env.TWILIO_AUTH_TOKEN || '', from: process.env.TWILIO_WA_FROM || '' });
const sms = createSms({ accountSid: process.env.TWILIO_ACCOUNT_SID || '', authToken: process.env.TWILIO_AUTH_TOKEN || '', from: process.env.TWILIO_FROM || '', to: process.env.TWILIO_TO || '', useSample: process.env.TWILIO_SMS_TEMPLATE === 'sample' });
const whatsapp = createSms({ accountSid: process.env.TWILIO_ACCOUNT_SID || '', authToken: process.env.TWILIO_AUTH_TOKEN || '', from: process.env.TWILIO_WA_FROM || '', to: process.env.TWILIO_WA_TO || '', whatsapp: true });
const realMailer = createRealMailer({ token: process.env.MAILTRAP_TOKEN || '', from: process.env.MAILTRAP_FROM || '' });
const twilioEmail = createTwilioEmail({ accountSid: process.env.TWILIO_ACCOUNT_SID || '', authToken: process.env.TWILIO_AUTH_TOKEN || '', from: process.env.TWILIO_EMAIL_FROM || '', useSample: process.env.TWILIO_EMAIL_TEMPLATE === 'sample' });
const sendgrid = createSendgrid({ apiKey: process.env.SENDGRID_API_KEY || '', from: process.env.SENDGRID_FROM || '' });
const mailer = createMailer({ token: process.env.MAILTRAP_TOKEN || '', inboxId: process.env.MAILTRAP_INBOX_ID || '' });

function loadQueue() {
  try {
    return JSON.parse(fs.readFileSync(FILE, 'utf8'));
  } catch {
    return [];
  }
}

let queue = loadQueue();

function save() {
  try {
    fs.writeFileSync(FILE, JSON.stringify(queue));
  } catch (e) {
    console.error('could not save queue:', e.message);
  }
}

function send(res, status, body) {
  res.writeHead(status, { 'Content-Type': 'application/json', 'Cache-Control': 'no-store', ...CORS });
  res.end(JSON.stringify(body));
}

function authorised(req) {
  return TOKEN !== '' && req.headers['x-test-token'] === TOKEN;
}

function readBody(req) {
  return new Promise((resolve, reject) => {
    let size = 0;
    const chunks = [];
    req.on('data', (c) => {
      size += c.length;
      if (size > MAX_BODY) {
        reject(new Error('body too large'));
        req.destroy();
      } else {
        chunks.push(c);
      }
    });
    req.on('end', () => resolve(Buffer.concat(chunks).toString('utf8')));
    req.on('error', reject);
  });
}

async function readJson(req) {
  const text = await readBody(req);
  if (!text) return {};
  return JSON.parse(text);
}

const server = http.createServer(async (req, res) => {
  const url = new URL(req.url, 'http://localhost');
  if (req.method === 'OPTIONS') {
    res.writeHead(204, CORS);
    return res.end();
  }
  if (req.method === 'GET' && url.pathname === '/health') {
    return send(res, 200, { ok: true, queued: queue.length, messages: messageStore.list(1).length, time: new Date().toISOString() });
  }
  if (!authorised(req)) return send(res, 401, { error: 'missing or wrong test token' });

  const limit = () => Math.min(Number(url.searchParams.get('limit') || 50), 500);

  try {
    if (req.method === 'POST' && url.pathname === '/events') {
      const event = await readJson(req);
      if (!event || typeof event !== 'object' || typeof event.type !== 'string') {
        return send(res, 400, { error: 'each event needs a "type" text field' });
      }
      const item = { id: queue.length + 1, receivedAt: new Date().toISOString(), event };
      queue.push(item);
      if (queue.length > MAX_EVENTS) queue = queue.slice(queue.length - MAX_EVENTS);
      save();
      return send(res, 201, { accepted: true, id: item.id });
    }

    if (req.method === 'GET' && url.pathname === '/events') {
      return send(res, 200, { events: queue.slice(-limit()).reverse() });
    }

    if (req.method === 'POST' && url.pathname === '/messages') {
      const body = await readJson(req);
      const item = messageStore.record(body.channel, body.template, body.target);
      if (item.channel === 'whatsapp' && whatsapp.enabled) {
        try {
          await whatsapp.send(item.template);
          item.status = 'sent by the WhatsApp sandbox to the one test number (sandbox only)';
        } catch (e) {
          item.status = 'the WhatsApp sandbox refused it: ' + e.message;
        }
      }
      if (item.channel === 'sms' && sms.enabled) {
        try {
          await sms.send(item.template);
          item.status = 'sent by the Twilio trial to the one test number (trial only)';
        } catch (e) {
          item.status = 'the SMS trial refused it: ' + e.message;
        }
      }
      let realEmailSent = false;
      if (item.channel === 'email' && process.env.MAIL_PROVIDER === 'twilio' && twilioEmail.enabled && typeof body.target === 'string') {
        try {
          await twilioEmail.sendTo(body.target, item.template);
          item.status = 'sent by Twilio Email to the address given (address not stored)';
        } catch (e) {
          item.status = 'Twilio Email refused it: ' + e.message;
        }
        realEmailSent = true;
      }
      if (item.channel === 'email' && process.env.MAIL_PROVIDER === 'sendgrid' && sendgrid.enabled && typeof body.target === 'string') {
        try {
          await sendgrid.sendTo(body.target, item.template);
          item.status = 'sent by Twilio SendGrid to the address given (address not stored)';
        } catch (e) {
          item.status = 'SendGrid refused it: ' + e.message;
        }
        realEmailSent = true;
      }
      if (item.channel === 'email' && realMailer.enabled && process.env.MAILTRAP_MODE === 'sending' && typeof body.target === 'string') {
        // Real delivery to the address the app gives. The address is used once and never stored (only its hash is kept).
        try {
          await realMailer.sendTo(body.target, item.template);
          item.status = 'sent by Mailtrap Sending to the address given (address not stored)';
          realEmailSent = true;
        } catch (e) {
          item.status = 'Mailtrap refused it: ' + e.message;
          realEmailSent = true;
        }
      }
      if (!realEmailSent && item.channel === 'email' && mailer.enabled) {
        try {
          await mailer.send(item.template);
          item.status = 'sent to the Mailtrap sandbox inbox (not delivered to anyone)';
        } catch (e) {
          item.status = 'the email sandbox refused it: ' + e.message;
        }
      }
      return send(res, 201, { accepted: true, id: item.id, status: item.status });
    }

    if (req.method === 'GET' && url.pathname === '/messages') {
      return send(res, 200, { messages: messageStore.list(limit()) });
    }

    if (req.method === 'POST' && url.pathname === '/otp/request') {
      const body = await readJson(req);
      const code = messageStore.requestCode(body.channel, body.target);
      // The code really goes to the person by email or SMS, using the configured provider.
      try {
        if (body.channel === 'email') await otpDelivery.sendEmailCode(body.target, code);
        else if (body.channel === 'whatsapp') await whatsappCode.sendCode(body.target, code);
        else await otpDelivery.sendSmsCode(body.target, code);
      } catch (e) {
        return send(res, 502, { error: 'the code could not be sent: ' + e.message });
      }
      // With OTP_TEST_MODE=on the code is also returned, so testers can finish sign-up without checking a message.
      const testMode = process.env.OTP_TEST_MODE === 'on';
      return send(res, 200, testMode ? { sent: true, testCode: code } : { sent: true });
    }

    if (req.method === 'POST' && url.pathname === '/otp/verify') {
      const body = await readJson(req);
      const ok = messageStore.checkCode(body.channel, body.target, body.code);
      return send(res, 200, { verified: ok });
    }
  } catch (e) {
    return send(res, 400, { error: e.message });
  }

  return send(res, 404, { error: 'not found' });
});

if (require.main === module) {
  server.listen(PORT, () => console.log(`Monova test backend on port ${PORT}`));
}

module.exports = { server };
