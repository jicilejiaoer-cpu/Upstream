import { type PrismaClient, Prisma } from '@prisma/client';
import { applyChange, BoardError, type Change, type Board } from './board.js';
import { upgrade } from './upgrade.js';

export async function legacyWorkspace(prisma: PrismaClient) {
  const [users, stories, tasks, activities] = await prisma.$transaction([
    prisma.user.findMany({ orderBy: { id: 'asc' } }),
    prisma.story.findMany({ orderBy: [{ day: 'asc' }, { id: 'asc' }] }),
    prisma.task.findMany({ orderBy: { id: 'asc' } }),
    prisma.activity.findMany({ orderBy: { id: 'desc' } }),
  ]);

  return {
    users,
    stories,
    tasks: tasks.map((task) => ({
      ...task,
      start: task.start.toISOString().slice(0, 10),
      end: task.end.toISOString().slice(0, 10),
    })),
    activities,
  };
}
export async function readBoard(prisma: PrismaClient): Promise<Board> {
  const row = await prisma.projectBoard.findUnique({ where: { id: 'upstream' } });
  if (row) return row.data as unknown as Board;
  const legacy = await legacyWorkspace(prisma);
  const initial = upgrade(legacy as unknown as Parameters<typeof upgrade>[0]);
  await prisma.projectBoard.createMany({
    data: [{ id: 'upstream', revision: 0, data: initial as unknown as Prisma.InputJsonValue }],
    skipDuplicates: true,
  });
  return (await prisma.projectBoard.findUniqueOrThrow({ where: { id: 'upstream' } }))
    .data as unknown as Board;
}

export async function writeBoard(
  prisma: PrismaClient,
  change: Change,
  source?: 'mcp' | 'desktop' | 'web',
  account?: string,
): Promise<Board> {
  const current = await readBoard(prisma);
  const next = applyChange(current, change);
  if (current === next) return current;
  if (source) next.log[0].source = source;
  if (account) next.log[0].account = account;
  const result = await prisma.projectBoard.updateMany({
    where: { id: 'upstream', revision: current.revision },
    data: { revision: next.revision, data: next as unknown as Prisma.InputJsonValue },
  });
  if (!result.count) throw new BoardError('看板已更新，请核对后再保存', 409);
  return next;
}
