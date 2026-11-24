import { readFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { recordRead, history } from './history.js';
import { registerMcp } from './mcp.js';
import { accounts } from './accounts.js';
import { BoardError, type Change } from './board.js';
import { legacyWorkspace, readBoard, writeBoard } from './persistence.js';
import cors from '@fastify/cors';
import { PrismaClient } from '@prisma/client';
import Fastify from 'fastify';

const app = Fastify({ logger: true });
const prisma = new PrismaClient();
const port = Number(process.env.PORT || 3000);

await app.register(cors, { origin: true, exposedHeaders: ['X-Board-Actor'] });

await accounts(app, prisma);

const webRoot = new URL('../public/', import.meta.url);
app.get('/', async (_req, reply) =>
  reply
    .type('text/html; charset=utf-8')
    .header('Cache-Control', 'no-cache')
    .send(await readFile(new URL('index.html', webRoot))),
);
app.get<{ Params: { name: string } }>('/assets/:name', async (req, reply) => {
  const name = req.params.name;
  if (!/^[a-zA-Z0-9_-]+\.(js|css)$/.test(name)) return reply.code(404).send();
  try {
    return reply
      .type(name.endsWith('.js') ? 'application/javascript' : 'text/css')
      .header('Cache-Control', 'public,max-age=31536000,immutable')
      .send(await readFile(fileURLToPath(new URL('assets/' + name, webRoot))));
  } catch {
    return reply.code(404).send();
  }
});
app.get('/health', async () => {
  await prisma.$queryRaw`SELECT 1`;
  return { status: 'ok', database: 'connected' };
});

app.get('/api/workspace', async () => {
  const data = await legacyWorkspace(prisma);
  return { ...data, activities: data.activities.slice(0, 100) };
});

const channel = (request: { headers: Record<string, unknown> }) =>
  request.headers['x-board-client'] === 'web' ? ('web' as const) : ('desktop' as const);
app.get('/api/board', async (request) => {
  const board = await readBoard(prisma);
  await recordRead(prisma, request.identity!, channel(request), 'list_tasks', board.revision);
  return board;
});
app.get<{ Params: { id: string } }>('/api/tasks/:id', async (req) => {
  const board = await readBoard(prisma);
  await recordRead(prisma, req.identity!, channel(req), 'get_task', board.revision, req.params.id);
  const task = board.tasks.find((t) => t.id === req.params.id);
  if (!task) throw new BoardError('任务不存在', 404);
  return task;
});
app.get<{ Querystring: { task?: string; kind?: string; before?: number; limit?: number } }>(
  '/api/history',
  async (req) => {
    const board = await readBoard(prisma);
    const output = await history(prisma, board, {
      ...req.query,
      before: Number(req.query.before) || undefined,
    });
    await recordRead(prisma, req.identity!, channel(req), 'list_history', board.revision, req.query.task);
    return output;
  },
);
app.post<{ Body: Change }>('/api/board/changes', async (request) => {
  if (request.body?.actor !== request.identity!.memberId)
    throw new BoardError('记录人必须与登录账号一致', 403);
  return writeBoard(prisma, request.body, channel(request), request.identity!.username);
});
registerMcp(app, prisma);

app.setErrorHandler((error, request, reply) => {
  if (error instanceof BoardError) return reply.code(error.status).send({ message: error.message });
  request.log.error(error);
  void reply
    .status(500)
    .send({ statusCode: 500, error: 'Internal Server Error', message: '服务暂时不可用。' });
});

async function shutdown() {
  await app.close();
  await prisma.$disconnect();
}

process.on('SIGINT', () => void shutdown());
process.on('SIGTERM', () => void shutdown());

try {
  await app.listen({ port, host: '0.0.0.0' });
} catch (error) {
  app.log.error(error);
  await prisma.$disconnect();
  process.exit(1);
}
