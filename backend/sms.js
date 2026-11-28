// SMS through Twilio's trial account. The trial only delivers to numbers you verify in the Twilio console.
// Account SID, auth token, sender number and the one test recipient come from host secrets, never from this file.
// Texts always go to the one test recipient, so no customer number is ever sent to the server.
// whatsapp: true sends through the Twilio WhatsApp sandbox (numbers get the whatsapp: prefix).
function createSms({ accountSid, authToken, from, to, whatsapp = false, fetchFn = globalThis.fetch }) {
  const enabled = Boolean(accountSid && authToken && from && to);
  const prefix = whatsapp ? 'whatsapp:' : '';
  return {
    enabled,
    async send(template) {
      if (!enabled) throw new Error('SMS sandbox is not set up on this server');
      const body = new URLSearchParams({
        To: prefix + to,
        From: prefix + from,
        Body: `Monova test: ${template}. Made-up text only.`,
      });
      const auth = Buffer.from(`${accountSid}:${authToken}`).toString('base64');
      const res = await fetchFn(`https://api.twilio.com/2010-04-01/Accounts/${accountSid}/Messages.json`, {
        method: 'POST',
        headers: { Authorization: `Basic ${auth}`, 'Content-Type': 'application/x-www-form-urlencoded' },
        body: body.toString(),
      });
      if (!res.ok) throw new Error(`Twilio answered ${res.status}`);
      return true;
    },
  };
}

module.exports = { createSms };
