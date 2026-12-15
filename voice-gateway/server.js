import http from 'node:http';
import { pathToFileURL } from 'node:url';

import { readFileSync } from 'node:fs';

const tools = JSON.parse(readFileSync(new URL('./tools.json', import.meta.url), 'utf8'));
const allowedTools = new Set(tools.map(tool => tool.name));

/** The API key remains on this server. Firebase ID tokens identify callers. */
export function createGateway({ apiKey, verifyToken, fetchImpl = fetch, now = Date.now,
  model = 'gemini-3.5-flash-lite', allowedOrigins = [], requestsPerHour = 30 }) {
  const windows = new Map();
  return http.createServer(async (req, res) => {
    const origin = req.headers.origin;
    if (origin && !allowedOrigins.includes(origin)) {
      res.writeHead(403).end(); return;
    }
    if (origin) {
      res.setHeader('Access-Control-Allow-Origin', origin);
      res.setHeader('Vary', 'Origin');
      res.setHeader('Access-Control-Allow-Headers', 'Authorization, Content-Type');
      res.setHeader('Access-Control-Allow-Methods', 'POST, OPTIONS');
    }
    res.setHeader('Cache-Control', 'no-store');
    const reply = (status, code, extra = {}) => {
      if (res.headersSent || res.destroyed) return;
      res.writeHead(status, { 'Content-Type': 'application/json' });
      res.end(JSON.stringify({ code, ...extra }));
    };
    if (req.method === 'OPTIONS') { res.writeHead(204).end(); return; }
    if (req.method === 'GET' && req.url === '/health') { reply(200, 'OK'); return; }
    if (req.method !== 'POST' || req.url !== '/voice') { reply(404, 'NOT_FOUND'); return; }
    if (!apiKey) { reply(503, 'VOICE_NOT_CONFIGURED'); return; }
    const match = /^Bearer (\S+)$/.exec(req.headers.authorization || '');
    if (!match) { reply(401, 'SIGN_IN_REQUIRED'); return; }
    let identity;
    try { identity = await verifyToken(match[1]); }
    catch { reply(401, 'SIGN_IN_REQUIRED'); return; }
    if (!identity?.uid || identity.firebase?.sign_in_provider === 'anonymous') {
      reply(401, 'SIGN_IN_REQUIRED'); return;
    }
    const time = now();
    for (const [uid, window] of windows) if (window.until <= time) windows.delete(uid);
    const window = windows.get(identity.uid) || { count: 0, until: time + 3600000 };
    if (++window.count > requestsPerHour) { reply(429, 'TRY_LATER'); return; }
    windows.set(identity.uid, window);
    try {
      if (!req.headers['content-type']?.startsWith('application/json')) {
        reply(415, 'JSON_REQUIRED'); return;
      }
      let size = 0;
      const chunks = [];
      for await (const chunk of req) {
        size += chunk.length;
        if (size > 65536) { reply(413, 'COMMAND_TOO_LARGE'); return; }
        chunks.push(chunk);
      }
      let input;
      try { input = JSON.parse(Buffer.concat(chunks).toString('utf8')); }
      catch { reply(400, 'INVALID_JSON'); return; }
      const transcript = input?.contents?.[0]?.parts?.[0]?.text;
      const declarations = input?.tools?.[0]?.functionDeclarations;
      if (typeof transcript !== 'string' || !transcript.trim() || transcript.length > 500 ||
          !Array.isArray(declarations) || declarations.length > 16 ||
          !declarations.length || declarations.some(tool => !allowedTools.has(tool?.name))) {
        reply(400, 'INVALID_COMMAND'); return;
      }
      const response = await fetchImpl(
        `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`, {
          method: 'POST', headers: { 'Content-Type': 'application/json', 'x-goog-api-key': apiKey },
          signal: AbortSignal.timeout(15000),
          body: JSON.stringify({
            systemInstruction: { parts: [{ text: 'Route one MONOVA app command to one declared function. Understand English, Telugu, Hindi, Tamil, Kannada, Malayalam, Bengali, Marathi, Gujarati, Punjabi, Odia, Urdu, Assamese and mixed or transliterated speech. Convert lakh, crore and local numerals correctly. Never invent missing amounts, rates, durations, dates or people. Ask for clarification when required. Never claim data was saved. Today in India is ' + new Intl.DateTimeFormat('en-CA', { timeZone: 'Asia/Kolkata' }).format(new Date(time)) + '.' }] },
            contents: [{ role: 'user', parts: [{ text: transcript }] }],
            tools: [{ functionDeclarations: tools.filter(tool => declarations.some(d => d.name === tool.name)) }],
            toolConfig: { functionCallingConfig: { mode: 'AUTO' } },
            generationConfig: { temperature: 0, maxOutputTokens: 1024 },
          }),
        });
      if (!response.ok) { reply(502, 'VOICE_UNAVAILABLE'); return; }
      const data = await response.json();
      const parts = data.candidates?.[0]?.content?.parts || [];
      const calls = parts.filter(part => part.functionCall && declarations.some(tool => tool.name === part.functionCall.name));
      reply(200, 'OK', { candidates: [{ content: { parts: calls.length === 1 ? [{ functionCall: calls[0].functionCall }] : [] } }] });
    } catch {
      // Never log the transcript, key, authorization header or upstream body.
      reply(502, 'VOICE_UNAVAILABLE');
    }
  });
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const { initializeApp } = await import('firebase-admin/app');
  const { getAuth } = await import('firebase-admin/auth');
  initializeApp();
  createGateway({ apiKey: process.env.GEMINI_API_KEY,
    verifyToken: token => getAuth().verifyIdToken(token, true),
    model: process.env.GEMINI_MODEL || 'gemini-3.5-flash-lite',
    allowedOrigins: (process.env.ALLOWED_ORIGINS || '').split(',').filter(Boolean),
  }).listen(Number(process.env.PORT || 8080), '0.0.0.0');
}
