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
