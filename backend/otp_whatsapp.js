// Sign-up codes by WhatsApp through the Twilio sandbox. Indian numbers can use this without SMS registration.
// The number must have joined the sandbox. Uses the same Twilio account as SMS.
function createWhatsAppCode({ accountSid, authToken, from, fetchFn = globalThis.fetch }) {
  const enabled = Boolean(accountSid && authToken && from);
  return {
    enabled,
    async sendCode(to, code) {
      if (!enabled) throw new Error('WhatsApp sandbox is not set up on this server');
      if (!/^\+\d{8,15}$/.test(to)) throw new Error('mobile number must start with + and the country code');
      const auth = Buffer.from(`${accountSid}:${authToken}`).toString('base64');
      const body = new URLSearchParams({
        To: `whatsapp:${to}`,
        From: `whatsapp:${from}`,
        Body: `Your Monova sign-up code is ${code}. It expires in 10 minutes.`,
      });
      const res = await fetchFn(`https://api.twilio.com/2010-04-01/Accounts/${accountSid}/Messages.json`, {
        method: 'POST',
        headers: { Authorization: `Basic ${auth}`, 'Content-Type': 'application/x-www-form-urlencoded' },
        body: body.toString(),
      });
      if (!res.ok) {
        let reason = '';
        try {
          const data = await res.json();
          reason = data && data.message ? ` (${data.message})` : '';
        } catch {
          reason = '';
        }
        throw new Error(`WhatsApp sandbox answered ${res.status}${reason}`);
      }
      return true;
    },
  };
}

module.exports = { createWhatsAppCode };
