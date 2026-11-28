// Message and one-time-code logic for the test backend. Free, no real sending.
// Privacy rules: the server never stores an email address or phone number, only a salted hash of it.
// Message bodies are not sent to the server either: the app sends a template name and the channel.
const crypto = require('node:crypto');

const CHANNELS = ['email', 'sms', 'whatsapp'];
const TEMPLATE_PATTERN = /^[a-z][a-z0-9._-]{1,39}$/;
const OTP_MINUTES = 10;

function hashTarget(target, salt) {
  return crypto.createHash('sha256').update(`${salt}:${String(target).trim().toLowerCase()}`).digest('hex');
}

function createMessageStore({ salt, clock = () => Date.now() }) {
  const messages = [];
  const codes = new Map(); // key: channel|hash -> { code, expires, used }

  function record(channel, template, target) {
    if (!CHANNELS.includes(channel)) throw new Error('channel must be email, sms or whatsapp');
    if (typeof template !== 'string' || !TEMPLATE_PATTERN.test(template)) {
      throw new Error('template must be a short name such as rent.reminder');
    }
    if (target !== undefined && (typeof target !== 'string' || target.trim().length < 3)) throw new Error('target must be a short text when given');
    const item = {
      id: messages.length + 1,
      channel,
      template,
      recipientHash: hashTarget(target === undefined ? 'no recipient given' : target, salt),
      status: 'recorded by the test sender (nothing was really sent)',
      at: new Date(clock()).toISOString(),
    };
    messages.push(item);
    if (messages.length > 2000) messages.splice(0, messages.length - 2000);
    return item;
  }

  function list(limit) {
    return messages.slice(-limit).reverse();
  }

  function requestCode(channel, target) {
    if (!CHANNELS.includes(channel) || channel === 'whatsapp') throw new Error('codes go by email or sms');
    const code = String(crypto.randomInt(0, 1000000)).padStart(6, '0');
    codes.set(`${channel}|${hashTarget(target, salt)}`, { code, expires: clock() + OTP_MINUTES * 60000, used: false });
    return code;
  }

  function checkCode(channel, target, code) {
    const key = `${channel}|${hashTarget(target, salt)}`;
    const entry = codes.get(key);
    if (!entry || entry.used || clock() > entry.expires) return false;
    if (entry.code !== String(code)) return false;
    entry.used = true;
    return true;
  }

  return { record, list, requestCode, checkCode, CHANNELS, hashTarget };
}

module.exports = { createMessageStore, CHANNELS, hashTarget };
