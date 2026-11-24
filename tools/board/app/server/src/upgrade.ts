import baseline from './legacy-seed.json' with { type: 'json' };
import type { Board, Stage } from './board.js';
import { projectBoard } from './project.js';

type OldBoard = typeof baseline;
type OldTask = OldBoard['tasks'][number];

// Original rows remain intact; bring edited work and its prerequisites onto the new board.
export function upgrade(saved?: OldBoard): Board {
  const board = projectBoard();
  if (!saved?.tasks?.length) return board;
  const oldActivityIds = new Set(baseline.activities.map((entry) => entry.id));
  const keep = new Set(
    (saved.activities || []).filter((a) => !oldActivityIds.has(a.id)).map((a) => a.taskId),
  );
  for (const row of saved.tasks) {
    const before = baseline.tasks.find((item) => item.id === row.id);
    if (
      !before ||
      Object.keys(before).some(
        (key) =>
          JSON.stringify(row[key as keyof OldTask] ?? '') !==
          JSON.stringify(before[key as keyof OldTask] ?? ''),
      )
    )
      keep.add(row.id);
  }
  for (const id of keep) saved.tasks.find((t) => t.id === id)?.deps.forEach((dep) => keep.add(dep));
  if (!keep.size) return board;
  const retained = saved.tasks.filter((t) => keep.has(t.id));
  const entries = saved.activities.filter((a) => keep.has(a.taskId));
  const actors = new Set([...retained.map((t) => t.ownerId), ...entries.map((a) => a.userId)]);
  board.members.push(
    ...saved.users.filter((u) => actors.has(u.id)).map((u) => ({ id: u.id, name: u.name })),
  );
  board.groups.push(
    ...saved.stories
      .filter((s) => retained.some((t) => t.storyId === s.id))
      .map((s) => ({ id: s.id, title: s.title })),
  );
  for (const t of retained) {
    const stage: Stage =
      t.status === 'done'
        ? 'done'
        : ['progress', 'review', 'changes'].includes(t.status)
          ? 'doing'
          : 'todo';
    const labels: Record<string, string> = {
      ready: '待认领',
      progress: '进行中',
      changes: '需修改',
      blocked: '已阻塞',
      review: '待审阅',
      done: '已完成',
    };
    const oldStatus = '旧版记录 · ' + (labels[t.status] || t.status) + ' ' + t.progress + '%';
    const description = [
      t.deliverable,
      oldStatus,
      ...t.acceptance,
      ...t.files,
      t.submission,
      t.reviewComment,
      t.blockedReason,
    ]
      .filter(Boolean)
      .join('\n');
    board.tasks.push({
      id: t.id,
      group: t.storyId,
      title: t.title,
      owner: t.ownerId || '',
      deps: t.deps,
      stage,
      description,
    });
  }
  board.log.push(
    ...entries.map((a) => ({
      id: 'legacy-' + a.id,
      task: a.taskId,
      actor: a.userId,
      text: [a.action, a.detail].filter(Boolean).join(' · '),
      time: a.time,
    })),
  );
  return board;
}
