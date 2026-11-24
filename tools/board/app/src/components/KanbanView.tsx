import { useState } from 'react';
import {
  ArrowDownRight,
  Check,
  GitBranch,
  GitPullRequest,
  Lock,
  Play,
  Plus,
  Send,
} from 'lucide-react';
import {
  blockers,
  dependentTasks,
  reviewerFor,
  type Board,
  type Item,
} from '../../server/src/board';
import {
  canClaimTask,
  errorText,
  percent,
  pushToast,
  save,
  visualStage,
} from '../lib/board-store';
import type { VisualStage } from '../types';
import { Avatar, shortTaskKey, StatusIcon } from './ui';

const COLUMNS: { id: VisualStage; title: string; subtitle: string }[] = [
  { id: 'waiting', title: '等前置', subtitle: '依赖未验收' },
  { id: 'todo', title: '待开始', subtitle: '自由认领' },
  { id: 'doing', title: '进行中', subtitle: '同步进度' },
  { id: 'review', title: '待审阅', subtitle: '交叉验收' },
  { id: 'done', title: '已完成', subtitle: '100% 归档' },
];

export function KanbanView({
  board,
  items,
  actor,
  selectedId,
  open,
  createNew,
}: {
  board: Board;
  items: Item[];
  actor: string;
  selectedId: string | null;
  open: (id: string) => void;
  createNew: () => void;
}) {
  const [dragId, setDragId] = useState<string | null>(null);
  const [overCol, setOverCol] = useState<VisualStage | null>(null);
  const [busyId, setBusyId] = useState<string | null>(null);

  async function runTransition(task: Item, target: VisualStage) {
    const current = visualStage(board, task);
    if (current === target || busyId) return;

    if (target === 'waiting') {
      pushToast('「等前置」由前置任务依赖关系自动决定', 'info');
      return;
    }
    if (current === 'waiting' && target !== 'todo') {
      pushToast('前置任务尚未全部验收，暂无法认领开工', 'error');
      return;
    }
    if (current === 'review' && target === 'doing') {
      open(task.id);
      pushToast('退回修改请填写审阅意见后确认', 'info');
      return;
    }
    if (current === 'doing' && target === 'done') {
      pushToast('请先拖入「待审阅」，由同伴审阅验收通过', 'info');
      return;
    }

    setBusyId(task.id);
    try {
      if (target === 'doing' && (task.stage === 'todo' || (task.stage === 'doing' && !task.owner))) {
        await save({ kind: 'claim', task: task.id }, board.revision);
        pushToast(`已认领并开始「${task.title}」`, 'success');
      } else {
        await save({ kind: 'stage', task: task.id, stage: target }, board.revision);
        pushToast(`状态已更新为「${COLUMNS.find((c) => c.id === target)?.title}」`, 'success');
      }
    } catch (err) {
      pushToast(errorText(err), 'error');
    } finally {
      setBusyId(null);
    }
  }

  return (
    <div className="kanban-scroll">
      <div className="kanban-board">
        {COLUMNS.map((col) => {
          const colTasks = items.filter((t) => visualStage(board, t) === col.id);
          const isOver = overCol === col.id;
          return (
            <section
              key={col.id}
              className={`kanban-col col-${col.id} ${isOver ? 'is-drop-target' : ''}`}
              onDragOver={(e) => {
                e.preventDefault();
                if (overCol !== col.id) setOverCol(col.id);
              }}
              onDragLeave={(e) => {
                if (!e.currentTarget.contains(e.relatedTarget as Node | null)) {
                  setOverCol(null);
                }
              }}
              onDrop={(e) => {
                e.preventDefault();
                setOverCol(null);
                const id = e.dataTransfer.getData('text/plain') || dragId;
                setDragId(null);
                const task = board.tasks.find((t) => t.id === id);
                if (task) void runTransition(task, col.id);
              }}
            >
              <header className="kanban-col-head">
                <div className="kanban-col-title">
                  <StatusIcon stage={col.id} size={14} />
                  <strong>{col.title}</strong>
                  <span className="tally">{colTasks.length}</span>
                </div>
                {col.id === 'todo' ? (
                  <button
                    type="button"
                    className="icon-button ghost xs"
                    onClick={createNew}
                    title="发布新任务"
                    aria-label="发布新任务"
                  >
                    <Plus size={14} />
                  </button>
                ) : (
                  <small className="kanban-col-sub">{col.subtitle}</small>
                )}
              </header>

              <div className="kanban-cards">
                {colTasks.map((task) => {
                  const owner = board.members.find((m) => m.id === task.owner);
                  const reviewerId = reviewerFor(task);
                  const reviewer = board.members.find((m) => m.id === reviewerId);
                  const unfinished = blockers(board, task);
                  const downstream = dependentTasks(board, task.id);
                  const pct = percent(task);
                  const claimable = canClaimTask(board, task, actor);
                  const canSubmit = task.stage === 'doing' && task.owner === actor;
                  const canApprove = task.stage === 'review' && reviewerId === actor;

                  return (
                    <article
                      key={task.id}
                      draggable
                      tabIndex={0}
                      role="button"
                      className={`kanban-card ${selectedId === task.id ? 'is-selected' : ''} ${dragId === task.id ? 'is-dragging' : ''} ${canApprove ? 'needs-review' : ''}`}
                      onDragStart={(e) => {
                        setDragId(task.id);
                        e.dataTransfer.setData('text/plain', task.id);
                        e.dataTransfer.effectAllowed = 'move';
                      }}
                      onDragEnd={() => {
                        setDragId(null);
                        setOverCol(null);
                      }}
                      onClick={() => open(task.id)}
                      onKeyDown={(e) => {
                        if (e.key === 'Enter' || e.key === ' ') {
                          e.preventDefault();
                          open(task.id);
                        }
                      }}
                    >
                      <div className="kanban-card-top">
                        <span className="kanban-rel-tags">
                          <span className="rel-micro-tag">
                            <GitBranch size={10} />
                            {task.deps.length ? `前置 ${task.deps.length}` : '独立起点'}
                          </span>
                          {downstream.length > 0 && (
                            <span className="rel-micro-tag is-unlock">
                              <ArrowDownRight size={10} />
                              解锁 {downstream.length}
                            </span>
                          )}
                        </span>
                        <span className="kanban-meta-right">
                          {task.pr && (
                            <span className="pr-chip" title={task.pr}>
                              <GitPullRequest size={11} />
                            </span>
                          )}
                          <span className="days-chip">{task.days || 1}d</span>
                        </span>
                      </div>

                      <h3 className="kanban-card-title">{task.title}</h3>

                      {unfinished.length > 0 ? (
                        <div className="kanban-blocker-box">
                          <Lock size={11} />
                          <span>
                            等待：{board.tasks.find((x) => x.id === unfinished[0])?.title}
                            {unfinished.length > 1 ? ` 等 ${unfinished.length} 项` : ''}
                          </span>
                        </div>
                      ) : task.description ? (
                        <p className="kanban-story-line">{task.description}</p>
                      ) : null}

                      {(task.stage === 'doing' || task.stage === 'review' || pct > 0) && (
                        <div className="kanban-progress">
                          <div className="kanban-progress-bar">
                            <i style={{ width: `${pct}%` }} />
                          </div>
                          <small>{pct}%</small>
                        </div>
                      )}

                      <footer className="kanban-card-foot">
                        <div className="kanban-owners">
                          {owner ? (
                            <span className="owner-pill" title={`负责人：${owner.name}`}>
                              <Avatar member={owner} size="xs" />
                              <span>{owner.name}</span>
                            </span>
                          ) : (
                            <span className="unassigned-label">
                              {task.stage === 'done' ? shortTaskKey(task.id) : '公开待认领'}
                            </span>
                          )}
                          {task.stage === 'review' && reviewer && (
                            <span className="reviewer-pill" title={`待 ${reviewer.name} 审阅`}>
                              → <Avatar member={reviewer} size="xs" />
                            </span>
                          )}
                        </div>

                        {claimable && (
                          <button
                            type="button"
                            className="micro-action-btn primary-soft"
                            disabled={busyId === task.id}
                            onClick={(e) => {
                              e.stopPropagation();
                              void runTransition(task, 'doing');
                            }}
                          >
                            <Play size={11} />
                            认领
                          </button>
                        )}
                        {canSubmit && (
                          <button
                            type="button"
                            className="micro-action-btn"
                            disabled={busyId === task.id}
                            onClick={(e) => {
                              e.stopPropagation();
                              void runTransition(task, 'review');
                            }}
                          >
                            <Send size={11} />
                            提审
                          </button>
                        )}
                        {canApprove && (
                          <button
                            type="button"
                            className="micro-action-btn review-solid"
                            disabled={busyId === task.id}
                            onClick={(e) => {
                              e.stopPropagation();
                              void runTransition(task, 'done');
                            }}
                          >
                            <Check size={11} />
                            通过
                          </button>
                        )}
                      </footer>
                    </article>
                  );
                })}

                {!colTasks.length && <div className="kanban-empty">暂无任务</div>}
              </div>
            </section>
          );
        })}
      </div>
    </div>
  );
}
