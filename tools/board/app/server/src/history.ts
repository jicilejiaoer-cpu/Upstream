import type { PrismaClient } from '@prisma/client';
import type { Identity } from './accounts.js';
import type { Board } from './board.js';
export async function recordRead(
  db: PrismaClient,
  who: Identity,
  source: string,
  action: string,
  revision: number,
  task?: string,
) {
  await db.boardAccess.create({
    data: { actor: who.memberId, username: who.username, source, action, revision, task },
  });
}
export async function history(
  db: PrismaClient,
  board: Board,
  options: { task?: string; kind?: string; before?: number; limit?: number },
) {
  const take = Math.max(1, Math.min(100, Math.floor(Number(options.limit) || 40)));
  if (options.kind === 'read') {
    const rows = await db.boardAccess.findMany({
      where: { task: options.task, ...(options.before && { id: { lt: options.before } }) },
      orderBy: { id: 'desc' },
      take: take + 1,
    });
    return { entries: rows.slice(0, take), nextBefore: rows.length > take ? rows[take - 1].id : null };
  }
  const entries = board.log
    .map((entry, i) => ({ entry, sequence: board.log.length - i }))
    .filter(
      ({ entry, sequence }) =>
        (!options.task || entry.task === options.task || entry.removedTask === options.task) &&
        (!options.before || sequence < options.before),
    );
  return {
    entries: entries.slice(0, take).map((x) => x.entry),
    nextBefore: entries.length > take ? entries[take - 1].sequence : null,
  };
}
