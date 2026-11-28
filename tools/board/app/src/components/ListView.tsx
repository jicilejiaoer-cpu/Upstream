import { useState } from 'react';
import {
  ArrowDownRight,
  Check,
  ChevronDown,
  ChevronRight,
  GitBranch,
  GitPullRequest,
  Lock,
  Play,
  Plus,
} from 'lucide-react';
import {
  blockers,
  dependentTasks,
  reviewerFor,
  statusLabel,
  type Board,
  type Item,
} from '../../server/src/board';
import {
  canClaimTask,
  errorText,
  pushToast,
  save,
  visualStage,
} from '../lib/board-store';
import type { VisualStage } from '../types';
import { Avatar, Badge, Meter, shortTaskKey, StatusIcon } from './ui';

function TaskRow({
  board,
  task,
  actor,
  selectedId,
  open,
}: {
  board: Board;
  task: Item;
  actor: string;
  selectedId: string | null;
  open: (id: string) => void;
}) {
  const [busy, setBusy] = useState(false);
  const member = board.members.find((m) => m.id === task.owner);
  const reviewerId = reviewerFor(task);
  const reviewer = board.members.find((m) => m.id === reviewerId);
  const unfinishedIds = blockers(board, task);
  const previous = task.deps
    .map((id) => board.tasks.find((t) => t.id === id))
    .filter((t): t is Item => !!t);
  const downstream = dependentTasks(board, task.id);
  const stage = visualStage(board, task);
  const claimable = canClaimTask(board, task, actor);
  const needsMyReview = task.stage === 'review' && reviewerId === actor;

  async function quickClaim(e: React.MouseEvent) {
    e.stopPropagation();
    if (busy) return;
    setBusy(true);
    try {
      await save({ kind: 'claim', task: task.id }, board.revision);
      pushToast(`已认领「${task.title}」`, 'success');
    } catch (err) {
      pushToast(errorText(err), 'error');
    } finally {
      setBusy(false);
    }
  }

  return (
    <div
      role="button"
      tabIndex={0}
      className={`task-row stage-${stage} ${selectedId === task.id ? 'is-selected' : ''} ${needsMyReview ? 'needs-review' : ''}`}
      onClick={() => open(task.id)}
      onKeyDown={(e) => {
        if (e.key === 'Enter' || e.key === ' ') {
          e.preventDefault();
          open(task.id);
        }
      }}
    >
      <div className="task-cell-main">
        <StatusIcon stage={stage} size={16} />
        <span className="task-key">{shortTaskKey(task.id)}</span>
        <span className="task-title-text">{task.title}</span>
        {task.pr && (
          <span className="pr-chip" title={task.pr}>
            <GitPullRequest size={11} />
            PR
          </span>
        )}
      </div>

      <div
        className="task-cell-deps"
        title={
          previous.length
            ? '前置任务：' + previous.map((t) => `${t.title}（${statusLabel(board, t)}）`).join('、')
            : '无前置依赖，可独立认领推进'
        }
      >
        {unfinishedIds.length > 0 ? (
          <span className="dep-pill is-blocked">
            <Lock size={11} />
            <span>
              等 {unfinishedIds.length} 项 ·{' '}
              {board.tasks.find((t) => t.id === unfinishedIds[0])?.title || unfinishedIds[0]}
            </span>
          </span>
        ) : previous.length > 0 ? (
          <span className="dep-pill is-ready">
            <Check size={11} />
            <span>
              {previous.length > 1
                ? `${previous.length} 项前置已就绪`
                : previous[0].title}
            </span>
          </span>
        ) : (
          <span className="dep-pill is-none">
            <GitBranch size={11} />
            <span>独立起点</span>
          </span>
        )}
      </div>

      <div
        className="task-cell-downstream"
        title={
          downstream.length
            ? '后续任务：' + downstream.map((t) => t.title).join('、')
            : '无后续依赖项'
        }
      >
        {downstream.length > 0 ? (
          <span className="downstream-pill">
            <ArrowDownRight size={11} />
            <span>解锁 {downstream.length} 项</span>
          </span>
        ) : (
          <span className="dep-pill is-none">—</span>
        )}
      </div>

      <div className="task-cell-progress">
        <Meter board={board} task={task} />
      </div>

      <div className="task-cell-status">
        <Badge board={board} task={task} />
      </div>

      <div className="task-cell-owner">
        {claimable ? (
          <div className="owner-with-quick">
            <span className="owner-info">
              {member ? (
                <>
                  <Avatar member={member} size="xs" />
                  <span>{member.name}</span>
                </>
              ) : (
                <span className="unassigned-label">公开待认领</span>
              )}
            </span>
            <button
              type="button"
              className="micro-action-btn primary-soft"
              disabled={busy}
              onClick={(e) => void quickClaim(e)}
            >
              <Play size={11} />
              认领
            </button>
          </div>
        ) : needsMyReview ? (
          <div className="owner-with-quick">
            <span className="owner-info">
              <Avatar member={member} size="xs" />
              <span>{member?.name || task.owner}</span>
            </span>
            <span className="review-callout-chip">待你审阅</span>
          </div>
        ) : (
          <span className="owner-info">
            {member ? (
              <>
                <Avatar member={member} size="xs" />
                <span>{member.name}</span>
                {task.stage === 'review' && reviewer && (
                  <small className="reviewer-sub">→ {reviewer.name}</small>
                )}
              </>
            ) : (
              <span className="unassigned-label">
                {task.stage === 'done' ? '已交付' : '公开待认领'}
              </span>
            )}
          </span>
        )}
      </div>

      <div className="task-cell-days" title={`预计 ${task.days || 1} 个工作日`}>
        {task.days || 1}d
      </div>
    </div>
  );
}

function StageSection({
  board,
  stage,
  title,
  hint,
  rows,
  actor,
  selectedId,
  defaultOpen = true,
  open,
  onCreate,
}: {
  board: Board;
  stage: VisualStage;
  title: string;
  hint: string;
  rows: Item[];
  actor: string;
  selectedId: string | null;
  defaultOpen?: boolean;
  open: (id: string) => void;
  onCreate?: () => void;
}) {
  const [expanded, setExpanded] = useState(defaultOpen);
  return (
    <section className="stream-group">
      <div className="stream-head">
        <button
          type="button"
          className="stream-toggle"
          aria-expanded={expanded}
          onClick={() => setExpanded(!expanded)}
        >
          {expanded ? <ChevronDown size={15} /> : <ChevronRight size={15} />}
          <StatusIcon stage={stage} size={14} />
          <strong className="stream-title">{title}</strong>
          <span className="stream-story-chip">{hint}</span>
          <span className="tally">{rows.length}</span>
        </button>
        {onCreate && (
          <button
            type="button"
            onClick={onCreate}
            className="icon-button ghost sm"
            title="发布新任务"
            aria-label="发布新任务"
          >
            <Plus size={15} />
          </button>
        )}
      </div>
      {expanded && (
        <div className="stream-rows">
          {rows.map((task) => (
            <TaskRow
              key={task.id}
              board={board}
              task={task}
              actor={actor}
              selectedId={selectedId}
              open={open}
            />
          ))}
        </div>
      )}
    </section>
  );
}

export function ListView({
  board,
  items,
  actor,
  mode,
  selectedId,
  open,
  createNew,
}: {
  board: Board;
  items: Item[];
  actor: string;
  mode: 'task' | 'mine';
  selectedId: string | null;
  open: (id: string) => void;
  createNew: () => void;
}) {
  const [mineBucket, setMineBucket] = useState<'all' | 'review' | 'doing' | 'ready' | 'blocked'>('all');

  if (mode === 'mine') {
    const reviewItems = items.filter((t) => t.stage === 'review' && reviewerFor(t) === actor);
    const doingItems = items.filter((t) => t.stage === 'doing' && t.owner === actor);
    const readyItems = items.filter(
      (t) =>
        t.stage !== 'done' &&
        t.stage !== 'review' &&
        !(t.stage === 'doing' && t.owner === actor) &&
        canClaimTask(board, t, actor),
    );
    const blockedItems = items.filter(
      (t) => t.stage !== 'done' && t.owner === actor && blockers(board, t).length > 0,
    );
    const doneItems = items.filter((t) => t.stage === 'done' && t.owner === actor);

    const sections = [
      { id: 'review' as const, stage: 'review' as VisualStage, title: '待我审阅验收', hint: '同伴已完成提交，等待核对验收', list: reviewItems },
      { id: 'doing' as const, stage: 'doing' as VisualStage, title: '我正在开发推进', hint: '实时更新百分比、PR 链接与备注', list: doingItems },
      { id: 'ready' as const, stage: 'todo' as VisualStage, title: '可立即认领开工', hint: '前置已就绪的公开任务或指派给我的待办', list: readyItems },
      { id: 'blocked' as const, stage: 'waiting' as VisualStage, title: '名下等待前置完成', hint: '前置任务完成后自动解锁', list: blockedItems },
      { id: 'done' as const, stage: 'done' as VisualStage, title: '我已完成交付', hint: '100% 完成归档', list: doneItems },
    ].filter((sec) => (mineBucket === 'all' ? sec.list.length > 0 : sec.id === mineBucket));

    return (
      <div className="mine-workbench">
        <div className="focus-cards">
          {[
            { id: 'review' as const, label: '待我审阅', count: reviewItems.length, tone: 'review', sub: reviewItems.length ? '同伴提审待确认' : '当前无积压审阅' },
            { id: 'doing' as const, label: '我正在做', count: doingItems.length, tone: 'doing', sub: '同步百分比与 PR' },
            { id: 'ready' as const, label: '可自由认领', count: readyItems.length, tone: 'done', sub: '前置已全部就绪' },
            { id: 'blocked' as const, label: '名下等前置', count: blockedItems.length, tone: 'waiting', sub: '上游完成后解锁' },
          ].filter((card) => card.id !== 'review' || reviewItems.length > 0).map((card) => {
            const active = mineBucket === card.id;
            return (
              <button
                key={card.id}
                type="button"
                className={`focus-card tone-${card.tone} ${active ? 'is-active' : ''}`}
                onClick={() => setMineBucket(active ? 'all' : card.id)}
              >
                <div className="focus-card-top">
                  <span>{card.label}</span>
                  <strong>{card.count}</strong>
                </div>
                <small>{card.sub}</small>
              </button>
            );
          })}
        </div>

        <div className="list-surface">
          <div className="list-col-head">
            <span>任务名称 / 编号</span>
            <span>前置依赖</span>
            <span>后续影响</span>
            <span>进度</span>
            <span>状态</span>
            <span>负责人 / 操作</span>
            <span>工期</span>
          </div>
          {sections.map((sec) => (
            <StageSection
              key={sec.id}
              board={board}
              stage={sec.stage}
              title={sec.title}
              hint={sec.hint}
              rows={sec.list}
              actor={actor}
              selectedId={selectedId}
              open={open}
            />
          ))}
          {!sections.length && (
            <div className="empty-state">
              <p>当前没有符合筛选条件的任务</p>
              {mineBucket !== 'all' && (
                <button type="button" onClick={() => setMineBucket('all')}>
                  查看全部相关任务
                </button>
              )}
            </div>
          )}
        </div>
      </div>
    );
  }

  // Task Hall: grouped purely by execution readiness & dependency state (zero chapter grouping)
  const allGroups: { stage: VisualStage; title: string; hint: string; rows: Item[]; create?: boolean }[] = [
    {
      stage: 'todo',
      title: '可认领与待开始',
      hint: '前置依赖已满足，团队成员可自由认领开工',
      rows: items.filter((t) => visualStage(board, t) === 'todo'),
      create: true,
    },
    {
      stage: 'doing',
      title: '进行中',
      hint: '成员正在开发并同步进度',
      rows: items.filter((t) => visualStage(board, t) === 'doing'),
    },
    {
      stage: 'review',
      title: '待审阅验收',
      hint: '已提交交付，等待同伴验收确认',
      rows: items.filter((t) => visualStage(board, t) === 'review'),
    },
    {
      stage: 'waiting',
      title: '等待前置任务完成',
      hint: '存在未完成的前置依赖，上游完成后自动解锁',
      rows: items.filter((t) => visualStage(board, t) === 'waiting'),
    },
    {
      stage: 'done',
      title: '已完成归档',
      hint: '已完成（100%）',
      rows: items.filter((t) => visualStage(board, t) === 'done'),
    },
  ];
  const groups = allGroups.filter((g) => g.rows.length > 0);

  return (
    <div className="list-surface">
      <div className="list-col-head">
        <span>任务名称 / 编号</span>
        <span>前置依赖</span>
        <span>后续影响</span>
        <span>进度</span>
        <span>状态</span>
        <span>负责人 / 认领</span>
        <span>工期</span>
      </div>
      {groups.map((g) => (
        <StageSection
          key={g.stage}
          board={board}
          stage={g.stage}
          title={g.title}
          hint={g.hint}
          rows={g.rows}
          actor={actor}
          selectedId={selectedId}
          open={open}
          onCreate={g.create ? createNew : undefined}
        />
      ))}
      {!items.length && (
        <div className="empty-state">
          <p>没有匹配当前筛选条件的任务</p>
        </div>
      )}
    </div>
  );
}
