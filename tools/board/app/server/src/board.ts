export type Stage = 'todo' | 'doing' | 'review' | 'done';
export interface Member {
  role?: string;
  avatar?: string;
  id: string;
  name: string;
}
export interface Group {
  id: string;
  title: string;
}
export interface Item {
  id: string;
  group: string;
  progress?: number;
  pr?: string;
  reviewer?: string;
  character?: string;
  moment?: string;
  gate?: string;
  days?: number;
  title: string;
  description: string;
  owner: string;
  stage: Stage;
  deps: string[];
}
export interface Entry {
  source?: 'desktop' | 'mcp' | 'web';
  account?: string;
  revision?: number;
  operation?: string;
  removedTask?: string;
  before?: Item;
  after?: Item;
  profileBefore?: Member;
  profileAfter?: Member;
  id: string;
  task: string;
  actor: string;
  text: string;
  time: string;
}
export interface Board {
  revision: number;
  members: Member[];
  groups: Group[];
  tasks: Item[];
  log: Entry[];
}
export type Fields = Pick<
  Item,
  | 'group'
  | 'title'
  | 'description'
  | 'owner'
  | 'deps'
  | 'reviewer'
  | 'character'
  | 'moment'
  | 'gate'
  | 'days'
>;
export type Command =
  | { kind: 'create' | 'edit'; task: string; fields: Fields; groupTitle?: string }
  | { kind: 'stage'; task: string; stage: Stage; comment?: string }
  | { kind: 'delete'; task: string }
  | { kind: 'claim'; task: string }
  | { kind: 'note'; task: string; text: string }
  | { kind: 'profile'; name?: string; avatar?: string }
  | { kind: 'progress'; task: string; value: number; pr?: string; note?: string }
  | { kind: 'rename'; name: string };
export interface Change {
  id: string;
  actor: string;
  revision: number;
  command: Command;
}
export const stages: Record<Stage, string> = {
  todo: '待开始',
  doing: '进行中',
  review: '待审阅',
  done: '已完成',
};
export class BoardError extends Error {
  constructor(
    message: string,
    readonly status = 400,
  ) {
    super(message);
  }
}
function insist(test: unknown, message: string): asserts test {
  if (!test) throw new BoardError(message);
}
function field(value: unknown, max: number, required = true): string {
  insist(
    typeof value === 'string' && value.trim().length <= max && (!required || value.trim()),
    '请检查输入内容或长度',
  );
  return value.trim();
}
export function blockers(board: Board, task: Item) {
  return task.deps.filter((id) => board.tasks.find((t) => t.id === id)?.stage !== 'done');
}
export function reviewerFor(task: Item): string {
  return task.reviewer || { A: 'B', B: 'C', C: 'A' }[task.owner] || '';
}
export function dependentTasks(board: Board, id: string) {
  return board.tasks.filter((task) => task.deps.includes(id));
}
export function statusLabel(board: Board, task: Item) {
  return task.stage !== 'done' && blockers(board, task).length ? '等前置' : stages[task.stage];
}
function wouldCycle(board: Board, id: string, deps: string[]) {
  const seen = new Set<string>(),
    pending = [...deps];
  while (pending.length) {
    const next = pending.pop()!;
    if (next === id) return true;
    if (seen.has(next)) continue;
    seen.add(next);
    pending.push(...(board.tasks.find((t) => t.id === next)?.deps || []));
  }
  return false;
}
function validateFields(board: Board, task: Item, input: Fields): Fields {
  insist(input && board.groups.some((g) => g.id === input.group), '请选择工作项');
  insist(input.owner === '' || board.members.some((m) => m.id === input.owner), '请选择负责人');
  insist(task.stage !== 'doing' || input.owner, '进行中的任务需要负责人');
  insist(
    Array.isArray(input.deps) && input.deps.every((id) => board.tasks.some((t) => t.id === id)),
    '前置任务不存在',
  );
  const deps = [...new Set(input.deps)];
  insist(!wouldCycle(board, task.id, deps), '前置关系形成循环');
  insist(
    task.stage === 'todo' || !blockers(board, { ...task, deps }).length,
    '已开工的任务不能添加未完成的前置任务',
  );
  const reviewer = input.reviewer ?? task.reviewer ?? '';
  insist(
    !reviewer || (reviewer !== input.owner && board.members.some((m) => m.id === reviewer)),
    '审阅人须为其他成员',
  );
  const days = input.days ?? task.days ?? 1;
  insist(Number.isInteger(days) && days > 0 && days <= 60, '预计工期为 1–60 天');
  return {
    reviewer,
    days,
    character: field(input.character ?? task.character ?? '', 80, false),
    moment: field(input.moment ?? task.moment ?? '', 160, false),
    gate: field(input.gate ?? task.gate ?? '', 500, false),
    title: field(input.title, 120),
    description: field(input.description, 4000, false),
    group: input.group,
    owner: input.owner,
    deps,
  };
}
// One accepted command produces one revision and one durable journal entry.
export function applyChange(current: Board, change: Change, now = new Date().toISOString()): Board {
  insist(
    change && typeof change.id === 'string' && /^[a-zA-Z0-9-]{8,80}$/.test(change.id),
    '无效的记录编号',
  );
  const prior = current.log.find((entry) => entry.id === change.id);
  if (prior) {
    insist(prior.actor === change.actor, '操作编号已存在');
    return current;
  }
  if (current.revision !== change.revision) throw new BoardError('看板已更新，请核对后再保存', 409);
  const board = structuredClone(current);
  const member = board.members.find((m) => m.id === change.actor);
  insist(member, '请选择记录人');
  const cmd = change.command;
  insist(cmd && typeof cmd === 'object', '无效操作');
  let text = '',
    taskId = '';
  if (cmd.kind === 'profile') {
    const name = cmd.name === undefined ? member.name : field(cmd.name, 32);
    const avatar = cmd.avatar === undefined ? member.avatar || '' : field(cmd.avatar, 1024, false);
    if (avatar) {
      let url: URL;
      try {
        url = new URL(avatar);
      } catch {
        throw new BoardError('头像需为 HTTPS 图片地址');
      }
      insist(url.protocol === 'https:' && !url.username && !url.password, '头像需为 HTTPS 图片地址');
    }
    insist(name !== member.name || avatar !== (member.avatar || ''), '资料没有变化');
    text = '更新个人资料 · ' + name;
    Object.assign(member, { name, avatar });
  } else if (cmd.kind === 'rename') {
    const name = field(cmd.name, 32);
    insist(member.name !== name, '姓名没有变化');
    text = member.name + ' 更名为 ' + name;
    member.name = name;
  } else {
    taskId = field(cmd.task, 90);
    if ((cmd.kind === 'create' || cmd.kind === 'edit') && cmd.groupTitle) {
      const title = field(cmd.groupTitle, 80);
      insist(
        cmd.fields && !board.groups.some((g) => g.title === title || g.id === cmd.fields.group),
        '工作项已存在',
      );
      board.groups.push({ id: field(cmd.fields.group, 90), title });
    }
    let task = board.tasks.find((t) => t.id === taskId);
    if (cmd.kind === 'create') {
      insist(!board.log.some((e) => e.removedTask === taskId), '已删除任务的编号不可复用');
      insist(!task, '任务编号已存在');
      task = { id: taskId, group: '', title: '', description: '', owner: '', deps: [], stage: 'todo' };
      Object.assign(task, validateFields(board, task, cmd.fields));
      board.tasks.push(task);
      text = '创建任务';
    } else {
      insist(task, '任务不存在');
      if (cmd.kind === 'edit') {
        insist(!task.owner || task.owner === member.id, '请由负责人修改任务');
        insist(task.stage !== 'review', '请先完成本次审阅');
        const next = validateFields(board, task, cmd.fields);
        const changes: string[] = [];
        if (reviewerFor({ ...task, ...next }) !== reviewerFor(task)) changes.push('更新审阅人');
        if (next.days !== (task.days || 1)) changes.push('调整预计工期');
        if (
          ['moment', 'gate', 'character'].some(
            (k) => (next[k as keyof Fields] || '') !== (task![k as keyof Item] || ''),
          )
        )
          changes.push('更新剧情条件');
        if (next.title !== task.title) changes.push('标题改为「' + next.title + '」');
        if (next.description !== task.description) changes.push('更新交付说明');
        if (next.group !== task.group)
          changes.push('移至' + board.groups.find((g) => g.id === next.group)!.title);
        if (next.owner !== task.owner)
          changes.push('负责人改为' + (board.members.find((m) => m.id === next.owner)?.name || '待认领'));
        if ([...next.deps].sort().join('|') !== [...task.deps].sort().join('|')) {
          changes.push(
            '前置改为' +
              (next.deps.map((id) => board.tasks.find((t) => t.id === id)!.title).join('、') || '无'),
          );
        }
        insist(changes.length, '任务没有变化');
        Object.assign(task, next);
        text = changes.join('，');
      } else if (cmd.kind === 'progress') {
        insist(task.owner === member.id && task.stage === 'doing', '请由负责人更新进行中的任务');
        insist(
          Number.isInteger(cmd.value) && cmd.value >= 0 && cmd.value < 100,
          '进行中可填 0–99%，验收通过后为 100%',
        );
        const previous = task.progress || 0;
        if (cmd.pr !== undefined) {
          const pr = field(cmd.pr, 500, false);
          insist(
            !pr || /^https:\/\/github\.com\/[\w.-]+\/[\w.-]+\/pull\/[1-9]\d*\/?$/.test(pr),
            '请输入完整的 GitHub PR 链接',
          );
          task.pr = pr;
        }
        task.progress = cmd.value;
        text =
          '进度 ' +
          previous +
          '% → ' +
          cmd.value +
          '%' +
          (cmd.note ? ' · ' + field(cmd.note, 1000) : '') +
          (cmd.pr ? ' · ' + cmd.pr : '');
      } else if (cmd.kind === 'delete') {
        insist(!task.owner || task.owner === member.id, '只有负责人可以删除已分配任务');
        insist(!dependentTasks(board, task.id).length, '仍有后续任务依赖本项，请先调整前置关系');
        board.tasks = board.tasks.filter((t) => t.id !== taskId);
        text = '删除「' + task.title + '」';
      } else if (cmd.kind === 'note') {
        text = field(cmd.text, 4000);
      } else if (cmd.kind === 'stage' || cmd.kind === 'claim') {
        const orphan = cmd.kind === 'claim' && task.stage === 'doing' && !task.owner;
        if (cmd.kind === 'claim')
          insist(task.stage === 'todo' || orphan, '只能申领待开始任务或接手未分配的在制任务');
        const comment = cmd.kind === 'stage' ? cmd.comment : undefined;
        const from = task.stage,
          to = cmd.kind === 'claim' ? 'doing' : cmd.stage;
        if (from === 'review') {
          insist(member.id === reviewerFor(task) && member.id !== task.owner, '请由指定审阅人验收');
          insist(to === 'done' || to === 'doing', '审阅可通过或退回');
          if (to === 'doing') field(comment, 1000);
        } else {
          insist(!task.owner || task.owner === member.id, '请由负责人更新状态');
          insist(task.owner || task.reviewer !== member.id, '审阅人不能认领自己的审阅任务');
          insist(
            orphan ||
              (from === 'todo' && to === 'doing') ||
              (from === 'doing' && (to === 'review' || to === 'todo')) ||
              (from === 'done' && to === 'doing'),
            '请先开工并提交审阅，由审阅人完成验收',
          );
          if (!task.owner) task.owner = member.id;
          if (!reviewerFor(task))
            task.reviewer =
              ({ A: 'B', B: 'C', C: 'A' } as Record<string, string>)[member.role || member.id] ||
              board.members.find((m) => m.id !== task!.owner)?.id;
          if (to === 'review')
            insist(reviewerFor(task) && reviewerFor(task) !== member.id, '请先指定其他成员审阅');
        }
        insist(to === 'todo' || !blockers(board, task).length, '请先完成前置任务');
        insist(
          from !== 'done' || !dependentTasks(board, taskId).some((t) => t.stage !== 'todo'),
          '请先退回已开工的后续任务',
        );
        task.stage = to;
        if (to === 'done') task.progress = 100;
        else if (from === 'done') task.progress = 99;
        else if (to === 'todo') task.progress = 0;
        text = orphan
          ? '接手进行中的任务'
          : stages[from] + ' → ' + stages[to] + (comment ? ' · ' + field(comment, 1000) : '');
      } else throw new BoardError('未知操作');
    }
  }
  board.revision++;
  const entry: Entry = {
    id: change.id,
    task: taskId,
    actor: member.id,
    time: now,
    text,
    revision: board.revision,
    operation: cmd.kind,
  };
  if (cmd.kind !== 'note' && cmd.kind !== 'rename' && cmd.kind !== 'profile') {
    entry.before = structuredClone(current.tasks.find((t) => t.id === taskId));
    entry.after = structuredClone(board.tasks.find((t) => t.id === taskId));
  }
  if (cmd.kind === 'profile' || cmd.kind === 'rename') {
    entry.profileBefore = current.members.find((m) => m.id === member.id);
    entry.profileAfter = structuredClone(member);
  }
  if (cmd.kind === 'delete') {
    entry.removedTask = taskId;
    entry.task = '';
  }
  board.log.unshift(entry);
  return board;
}
