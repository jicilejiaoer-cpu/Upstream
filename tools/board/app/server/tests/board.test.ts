import assert from 'node:assert/strict';
import test from 'node:test';
import { applyChange, blockers, type Board, type Command } from '../src/board.js';
import { projectBoard } from '../src/project.js';
import { upgrade } from '../src/upgrade.js';
import baseline from '../src/legacy-seed.json' with { type: 'json' };

function apply(board: Board, command: Command, actor = 'A') {
  return applyChange(board, { id: crypto.randomUUID(), revision: board.revision, actor, command });
}
test('A and C unlock spring independently of B; an active successor protects its prerequisite', () => {
  let b = projectBoard();
  const stage = (task: string, stage: 'doing' | 'review' | 'done', actor: string) => {
    b = apply(b, { kind: 'stage', task, stage }, actor);
  };
  assert.throws(() => stage('spring', 'doing', 'A'), /前置/);
  for (const [id, owner] of [
    ['chen-scene', 'A'],
    ['chen-test', 'A'],
    ['charter-scene', 'C'],
    ['charter-test', 'C'],
  ]) {
    stage(id, 'doing', owner);
    stage(id, 'done', owner);
  }
  stage('spring', 'doing', 'A');
  assert.throws(() => stage('chen-test', 'doing', 'A'), /后续/);
  assert.throws(() => stage('spring', 'done', 'B'), /负责人/);
  assert.equal(b.tasks.find((t) => t.id === 'water-scene')?.stage, 'todo');
});
test('dependency edits reject cycles, self-links and missing prerequisites atomically', () => {
  const board = projectBoard(),
    task = board.tasks[0];
  for (const deps of [['chen-test'], [task.id], ['missing']]) {
    assert.throws(() => apply(board, { kind: 'edit', task: task.id, fields: { ...task, deps } }));
  }
  assert.deepEqual(blockers(board, task), []);
  assert.equal(board.revision, 0);
});
test('journal is idempotent and rejects stale revisions', () => {
  const board = projectBoard();
  const change = {
    id: crypto.randomUUID(),
    revision: 0,
    actor: 'B',
    command: { kind: 'note', task: 'water-scene', text: '  核对取样点  ' } as Command,
  };
  const next = applyChange(board, change);
  assert.equal(applyChange(next, change), next);
  assert.throws(() => applyChange(next, { ...change, id: crypto.randomUUID() }), /已更新/);
  assert.equal(next.log[0].text, '核对取样点');
  assert.equal(next.log[0].actor, 'B');
  assert.ok(Date.parse(next.log[0].time));
  assert.equal(next.revision, 1);
});
test('untouched examples disappear; edited legacy work keeps its owner, dependencies and notes', () => {
  assert.deepEqual(upgrade(baseline), projectBoard());
  const old = structuredClone(baseline);
  old.tasks.find((t) => t.id === 'QS-020')!.title = '保存用户改动';
  const next = upgrade(old);
  assert.equal(next.tasks.find((t) => t.id === 'QS-020')?.owner, 'linxi');
  assert.ok(next.tasks.some((t) => t.id === 'QS-016'));
  assert.ok(next.log.some((e) => e.task === 'QS-020'));
  assert.ok(!next.tasks.some((t) => t.id === 'QS-027'));
});
test('claim, direct completion and deletion preserve original snapshots and actor history', () => {
  const id = 'acceptance-child',
    fields = { owner: '', group: 'water', deps: [], title: '演练', description: '' };
  let b = apply(projectBoard(), { kind: 'create', task: id, fields });
  const created = structuredClone(b.log[0]);
  assert.throws(() => apply(b, { kind: 'stage', task: id, stage: 'done' }));
  b = apply(b, { kind: 'claim', task: id });
  assert.throws(() => apply(b, { kind: 'claim', task: id }), /待开始/);
  assert.throws(() => apply(b, { kind: 'progress', task: id, value: 45 }, 'C'), /负责人/);
  b = apply(b, { kind: 'progress', task: id, value: 45 });
  assert.throws(() => apply(b, { kind: 'stage', task: id, stage: 'done' }, 'B'), /负责人/);
  b = apply(b, { kind: 'stage', task: id, stage: 'done' });
  assert.equal(b.log[0].before?.stage, 'doing');
  assert.equal(b.log[0].after?.stage, 'done');
  assert.equal(b.log[0].after?.reviewer, undefined);
  assert.equal(b.tasks.find((t) => t.id === id)?.progress, 100);
  b = apply(b, { kind: 'delete', task: id });
  assert.deepEqual(
    b.log.find((e) => e.id === created.id),
    created,
  );
  assert.equal(b.log[0].before?.progress, 100);
  assert.equal(b.log[0].removedTask, id);
  assert.throws(() => apply(b, { kind: 'create', task: id, fields }), /不可复用/);
});
test('profile changes preserve member identity and validate avatar URLs', () => {
  const b = apply(
    projectBoard(),
    { kind: 'profile', name: '茶棚开发', avatar: 'https://github.com/octocat.png' },
    'B',
  );
  assert.equal(b.log[0].profileAfter?.id, 'B');
  assert.equal(b.log[0].profileBefore?.name, '成员 B');
  assert.throws(() => apply(b, { kind: 'profile', avatar: 'file:///local' }, 'B'), /HTTPS/);
});

test('all predecessors must finish before a multi-dependency task can start', () => {
  let b = projectBoard();
  const id = 'two-predecessors';
  const fields = { group: 'base', title: '并行联调', description: '', owner: 'A', deps: ['chen-scene', 'water-scene'] };
  b = apply(b, { kind: 'create', task: id, fields });
  assert.deepEqual(blockers(b, b.tasks.at(-1)!), fields.deps);
  for (const [task, owner] of [['chen-scene', 'A'], ['water-scene', 'B']]) {
    b = apply(b, { kind: 'claim', task }, owner);
    assert.throws(() => apply(b, { kind: 'claim', task: id }), /前置/);
    b = apply(b, { kind: 'stage', task, stage: 'done' }, owner);
  }
  b = apply(b, { kind: 'edit', task: id, fields: { ...fields, title: '联调验收' } });
  assert.deepEqual(b.log[0].after?.deps, fields.deps);
  assert.equal(b.log[0].before?.title, fields.title);
  b = apply(b, { kind: 'claim', task: id });
  assert.equal(b.tasks.at(-1)?.stage, 'doing');
});

test('older clients finish on submission and existing review records can be closed by their owner', () => {
  const task = 'chen-scene';
  const doing = apply(projectBoard(), { kind: 'claim', task });
  const legacySubmission: Command = { kind: 'stage', task, stage: 'review' };
  assert.throws(() => apply(doing, legacySubmission, 'C'), /负责人/);
  assert.equal(apply(doing, legacySubmission).log[0].after?.progress, 100);
  const pending = doing.tasks.find((t) => t.id === task)!;
  pending.stage = 'review';
  pending.reviewer = 'B';
  const close: Command = { kind: 'stage', task, stage: 'done' };
  assert.throws(() => apply(doing, close, 'C'), /负责人/);
  for (const actor of ['A', 'B']) {
    const entry = apply(doing, close, actor).log[0];
    assert.equal(entry.before?.stage, 'review');
    assert.equal(entry.after?.stage, 'done');
    assert.equal(entry.after?.progress, 100);
    assert.equal(entry.actor, actor);
  }
});
