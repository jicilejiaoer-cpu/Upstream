import { createHash, createHmac, randomBytes, scrypt, timingSafeEqual } from 'node:crypto';
import { promisify } from 'node:util';
import type { FastifyInstance } from 'fastify';
import type { PrismaClient, BoardAccount } from '@prisma/client';
import { BoardError } from './board.js';

const derive = promisify(scrypt);
const seats = ['A', 'B', 'C'] as const;
const secret = process.env.BOARD_SESSION_SECRET || randomBytes(32).toString('hex');
export type Identity = Pick<BoardAccount, 'username' | 'memberId' | 'role'>;
declare module 'fastify' {
  interface FastifyRequest {
    identity: Identity | null;
  }
}
const identity = ({ username, memberId, role }: Identity): Identity => ({ username, memberId, role });
const digest = (value: string) => createHash('sha256').update(value).digest();
const equal = (left: string, right: string) => timingSafeEqual(digest(left), digest(right));
async function hashPassword(password: string, salt = randomBytes(16).toString('hex')) {
  return salt + '.' + ((await derive(password, salt, 32)) as Buffer).toString('hex');
}
async function authenticate(db: PrismaClient, username: unknown, password: unknown) {
  if (typeof username !== 'string' || typeof password !== 'string' || password.length > 128) return null;
  const a = await db.boardAccount.findUnique({ where: { username: username.trim().toLowerCase() } });
  if (!a || !equal(await hashPassword(password, a.passwordHash.split('.')[0]), a.passwordHash)) return null;
  return identity(a);
}
function signature(text: string) {
  return createHmac('sha256', secret).update(text).digest('base64url');
}
function session(actor: Identity) {
  const body = Buffer.from(JSON.stringify({ ...actor, exp: Date.now() + 30 * 86400000 })).toString(
    'base64url',
  );
  return body + '.' + signature(body);
}
function verifySession(value: string): Identity | null {
  const [body, mac] = value.split('.');
  if (!body || !mac || !equal(mac, signature(body))) return null;
  try {
    const a = JSON.parse(Buffer.from(body, 'base64url').toString());
    return a.exp > Date.now() ? identity(a) : null;
  } catch {
    return null;
  }
}
export async function accounts(app: FastifyInstance, db: PrismaClient) {
  for (const [index, role] of seats.entries()) {
    const username = 'test' + (index + 1);
    if (await db.boardAccount.findUnique({ where: { username } })) continue;
    if (!process.env.BOARD_INITIAL_PASSWORD) throw new Error('首次启动请设置 BOARD_INITIAL_PASSWORD');
    await db.boardAccount.upsert({
      where: { username },
      update: {},
      create: {
        username,
        memberId: role,
        role,
        passwordHash: await hashPassword(process.env.BOARD_INITIAL_PASSWORD),
      },
    });
  }
  app.decorateRequest('identity', null);
  app.addHook('onRequest', async (req, reply) => {
    const path = req.url.split('?')[0];
    if (!(path.startsWith('/api/') || path === '/mcp') || ['/api/login', '/api/register'].includes(path))
      return;
    const header = req.headers.authorization || '';
    if (header.startsWith('Basic ')) {
      const pair = Buffer.from(header.slice(6), 'base64').toString('utf8'),
        split = pair.indexOf(':');
      if (split > 0) req.identity = await authenticate(db, pair.slice(0, split), pair.slice(split + 1));
    } else if (header.startsWith('Bearer ')) {
      const bearer = header.slice(7);
      req.identity = verifySession(bearer);
      // Previously installed clients can finish their existing sessions.
      const i = seats.findIndex(
        (role) => process.env['BOARD_TOKEN_' + role] && equal(bearer, process.env['BOARD_TOKEN_' + role]!),
      );
      if (!req.identity && i >= 0)
        req.identity = { username: 'test' + (i + 1), memberId: seats[i], role: seats[i] };
    }
    if (!req.identity) return reply.code(401).send({ message: '请使用账号和密码登录' });
    reply.header('X-Board-Actor', req.identity.memberId);
  });
  app.post<{ Body: { username: string; password: string } }>('/api/login', async (req) => {
    const a = await authenticate(db, req.body?.username, req.body?.password);
    if (!a) throw new BoardError('账号或密码错误', 401);
    return { token: session(a), account: a };
  });
  app.post('/api/register', async (_req, reply) =>
    reply.code(403).send({ message: '未开放账号注册，请使用已有账号登录' }),
  );
}
