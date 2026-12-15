import test from 'node:test';
import assert from 'node:assert/strict';
import { createGateway } from './server.js';

const command = { contents: [{ parts: [{ text: 'open backup' }] }], tools: [{
  functionDeclarations: [{ name: 'navigate_to_screen', parameters: { type: 'OBJECT', properties: {} } }],
}] };

async function start(t, overrides = {}) {
  const server = createGateway({ apiKey: 'test-key-never-returned', verifyToken: async token => {
    if (token !== 'valid-id-token') throw Error('invalid');
    return { uid: 'test-user' };
  }, fetchImpl: async (_, options) => {
    assert.equal(options.headers['x-goog-api-key'], 'test-key-never-returned');
    return { ok: true, json: async () => ({ candidates: [{ content: { parts: [
      { functionCall: { name: 'navigate_to_screen', args: { route: '/backup' } } },
    ] } }] }) };
  }, ...overrides });
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  t.after(() => new Promise(resolve => server.close(resolve)));
  return (body = command, token = 'valid-id-token') => fetch(`http://127.0.0.1:${server.address().port}/voice`, {
    method: 'POST', headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    body: JSON.stringify(body),
  });
}

test('requires a verified Firebase identity', async t => {
  const send = await start(t);
  assert.equal((await send(command, '')).status, 401);
  assert.equal((await send(command, 'invalid')).status, 401);
});
test('returns one function call without exposing the private key', async t => {
  const send = await start(t);
  const response = await send();
  assert.equal(response.status, 200);
  const body = await response.text();
  assert(!body.includes('test-key-never-returned'));
  assert.equal(JSON.parse(body).candidates[0].content.parts[0].functionCall.args.route, '/backup');
});
test('rejects unsupported security actions and oversized transcripts', async t => {
  const send = await start(t);
  assert.equal((await send({ ...command, tools: [{ functionDeclarations: [{ name: 'security_action' }] }] })).status, 400);
  assert.equal((await send({ ...command, contents: [{ parts: [{ text: 'x'.repeat(501) }] }] })).status, 400);
});
test('caps requests per signed-in user', async t => {
  const send = await start(t, { requestsPerHour: 1 });
  assert.equal((await send()).status, 200);
  assert.equal((await send()).status, 429);
});
test('upstream errors never leak request details', async t => {
  const send = await start(t, { fetchImpl: async () => { throw Error('private-secret'); } });
  const response = await send();
  assert.equal(response.status, 502);
  assert(!(await response.text()).includes('private-secret'));
});

test('client cannot replace the server tool schema or request undeclared actions', async t => {
  let forwarded;
  const send = await start(t, { fetchImpl: async (_, options) => {
    forwarded = JSON.parse(options.body).tools[0].functionDeclarations;
    return { ok: true, json: async () => ({ candidates: [{ content: { parts: [
      { functionCall: { name: 'go_back', args: {} } },
    ] } }] }) };
  } });
  const response = await send();
  assert.equal(forwarded.length, 1);
  assert(forwarded[0].parameters.properties.route.enum.includes('/ledger'));
  assert.deepEqual((await response.json()).candidates[0].content.parts, []);
  assert.equal((await send(null)).status, 400);
});
