import assert from 'node:assert/strict';
import { before, beforeEach, test } from 'node:test';

const saved = new Map<string, string>();
let client: typeof import('../../src/lib/board-store');
before(async () => {
  Object.defineProperty(globalThis, 'localStorage', { configurable: true, value: {
    getItem: (key: string) => saved.get(key) ?? null,
    setItem: (key: string, value: string) => saved.set(key, value),
    removeItem: (key: string) => saved.delete(key),
  } });
  Object.defineProperty(globalThis, 'window', { configurable: true, value: {
    location: { search: '' }, qsDesktop: { syncWorkspace() {} },
  } });
  client = await import('../../src/lib/board-store');
});
beforeEach(() => { saved.clear(); client.logout(); });

const session = { token: 'test-token', account: { username: 'member' } };
const board = { tasks: [], members: [{ id: 'member' }], groups: [], log: [], revision: 0 };
const json = (data: unknown, status = 200) => Response.json(data, { status, headers: { 'X-Board-Actor': 'member' } });
const offline = () => { throw new TypeError('connection closed'); };

function simulate(...responses: Array<() => Response>) {
  const calls: Array<{ path: string; body?: Record<string, string>; headers: Headers }> = [];
  globalThis.fetch = async (url, init) => {
    calls.push({ path: new URL(String(url)).pathname.split('/').pop()!,
      body: init?.body ? JSON.parse(String(init.body)) : undefined, headers: new Headers(init?.headers) });
    assert.ok(responses.length, 'unexpected extra request');
    return responses.shift()!();
  };
  return calls;
}

test('a dropped login and a gateway failure loading the board recover independently', async () => {
  const calls = simulate(offline, () => json(session), () => new Response('', {status: 502}), () => json(board));
  await client.login('member', 'sample-pass');
  assert.deepEqual(calls.map(c => c.path), ['login', 'login', 'board', 'board']);
  assert.equal(calls[3].headers.get('authorization'), 'Bearer test-token');
  assert.equal(client.useBoard.getState().authenticated, true);
  assert.equal(client.useBoard.getState().board?.revision, 0);
  assert.ok(![...saved.values()].some(v => v.includes('sample-pass')));
});

test('invalid credentials surface once and do not start a session', async () => {
  const calls = simulate(() => json({ message: '账号或密码错误' }, 401));
  await assert.rejects(client.login('member', 'wrong-password'), /账号或密码错误/);
  assert.equal(calls.length, 1);
  assert.equal(client.isSessionActive(), false);
});

test('a continuing account-service outage reports the failed stage and stops retrying', async () => {
  const calls = simulate(offline, offline, offline);
  await assert.rejects(client.login('member', 'sample-pass'), /连不上账号服务/);
  assert.deepEqual(calls.map(c => c.path), ['login', 'login', 'login']);
});

test('a board outage cannot activate a legacy sandbox', async () => {
  saved.set('qingshan-sandbox-active', '1');
  const calls = simulate(() => json(session), offline, offline, offline);
  await assert.rejects(client.login('member', 'sample-pass'), /账号已验证.*团队看板/);
  assert.deepEqual(calls.map(c => c.path), ['login', 'board', 'board', 'board']);
  assert.equal(client.isSessionActive(), false);
  assert.equal(client.useBoard.getState().board, null);
  assert.equal(saved.has('qingshan-board-connection'), false);
});

test('a session rejected by the board is reported without retry', async () => {
  const calls = simulate(() => json(session), () => json({message:'请使用账号和密码登录'}, 401));
  await assert.rejects(client.login('member', 'sample-pass'), /请使用账号和密码登录/);
  assert.equal(calls.length, 2);
  assert.equal(client.isSessionActive(), false);
});

test('malformed account information cannot activate a session', async () => {
  const calls = simulate(() => json({ account: {} }));
  await assert.rejects(client.login('member', 'sample-pass'), /有效的账号信息/);
  assert.equal(calls.length, 1);
  assert.equal(client.isSessionActive(), false);
});

test('old standalone and custom-server settings never load a local board', async () => {
  const calls = simulate();
  saved.set('qingshan-sandbox-active', '1');
  saved.set('qingshan-board-v2', JSON.stringify(board));
  for (const value of ['', '{}', 'invalid JSON', JSON.stringify({url: '', token: ''}),
    JSON.stringify({url:'http://localhost:3000',token:'old-token'})]) {
    saved.set('qingshan-board-connection', value);
    await client.refreshBoard();
    assert.equal(client.isSessionActive(), false);
    assert.equal(client.useBoard.getState().authenticated, false);
    assert.equal(client.useBoard.getState().board, null);
  }
  assert.deepEqual(calls, []);
});

test('a board without a server-issued actor cannot start a cloud session', async () => {
  simulate(() => json(session), () => Response.json(board));
  await assert.rejects(client.login('member', 'sample-pass'), /账号身份/);
  assert.equal(client.isSessionActive(), false);
});

test('an offline save never changes local or in-memory tasks', async () => {
  simulate(() => json(session), () => json(board));
  await client.login('member', 'sample-pass');
  const before = client.useBoard.getState().board;
  const calls = simulate(offline, offline, offline);
  await assert.rejects(client.save({ kind:'profile', name:'New name' }), /connection closed/);
  assert.deepEqual(calls.map(c => c.path), ['changes', 'changes', 'board']);
  assert.equal(calls[0].body?.id, calls[1].body?.id);
  assert.equal(saved.has('qingshan-board-v2'), false);
  assert.equal(client.useBoard.getState().board, before);
});
