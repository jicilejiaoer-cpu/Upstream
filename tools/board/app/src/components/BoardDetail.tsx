import { useEffect, useMemo, useRef, useState } from 'react';
import {
  ArrowDownRight,
  ArrowUpLeft,
  Check,
  ChevronRight,
  Copy,
  ExternalLink,
  GitBranch,
  GitPullRequest,
  Lock,
  Pencil,
  Play,
  RotateCcw,
  Search,
  Send,
  Trash2,
} from 'lucide-react';
import type { Board, Command, Entry, Item } from '../../server/src/board';
import { blockers, dependentTasks, reviewerFor } from '../../server/src/board';
import {
  errorText,
  percent,
  pushToast,
  readTeam,
  save,
  useBoard,
  visualStage,
} from '../lib/board-store';
import { ReadHistory } from './Planning';
import { Avatar, Badge, Drawer, shortTaskKey, StatusIcon } from './ui';

export { Badge };

function timeLabel(time: string) {
  if (!/^\d{4}-\d\d-\d\dT/.test(time)) return time;
  return new Date(time).toLocaleString('zh-CN', {
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
    hour12: false,
  });
}

const OP_LABELS: Record<string, string> = {
  create: '发布',
  edit: '编辑',
  claim: '认领',
  progress: '进度',
  stage: '流转',
  note: '备注',
  delete: '删除',
  profile: '资料',
  rename: '改名',
  register: '加入',
};

export function Journal({
  board,
  entries,
  open,
}: {
  board: Board;
  entries: Entry[];
  open?: (id: string) => void;
}) {
  if (!entries.length) {
    return <p className="empty-state compact">暂无工作记录</p>;
  }
  return (
    <ol className="journal">
      {entries.map((entry) => {
        const member = board.members.find((m) => m.id === entry.actor);
        const liveTask = entry.task ? board.tasks.find((t) => t.id === entry.task) : undefined;
        const removedTitle = entry.removedTask ? entry.before?.title : undefined;

        return (
          <li key={entry.id} className="journal-item">
            <Avatar member={member} fallback={entry.actor} size="sm" />
            <div className="journal-content">
              <div className="entry-meta">
                <div className="entry-author">
                  <b>{member?.name || entry.actor}</b>
                  {entry.operation && OP_LABELS[entry.operation] && (
                    <span className={`op-pill op-${entry.operation}`}>
                      {OP_LABELS[entry.operation]}
                    </span>
                  )}
                  {entry.source && (
                    <span className={`source-pill src-${entry.source}`}>
                      {entry.source === 'mcp' ? 'MCP' : entry.source === 'desktop' ? '桌面端' : 'Web'}
                    </span>
                  )}
                </div>
                <time title={entry.time}>{timeLabel(entry.time)}</time>
              </div>

              {open && liveTask && (
                <button
                  type="button"
                  className="journal-task-link"
                  onClick={() => open(liveTask.id)}
                >
                  <span>{liveTask.title}</span>
                  <code className="mono-dim">{shortTaskKey(liveTask.id)}</code>
                  <ChevronRight size={13} />
                </button>
              )}

              {entry.removedTask && (
                <div className="removed-task-tag">
                  <span>已删除任务：{removedTitle || entry.removedTask}</span>
                  <code>{entry.removedTask}</code>
                </div>
              )}

              <p className="journal-text">{entry.text}</p>

              {entry.operation && (
                <details className="audit">
                  <summary>
                    审计快照 · {entry.account || entry.actor} · {entry.source || '未记录'} · v{entry.revision}
                  </summary>
                  <div className="audit-body">
                    <small className="audit-ids">
                      目标: {entry.removedTask || entry.task || '全局资料'} · 请求 ID: {entry.id}
                    </small>
                    {(entry.before || entry.after || entry.profileAfter) && (
                      <pre>
                        {JSON.stringify(
                          {
                            变更前: entry.before || entry.profileBefore,
                            变更后: entry.after || entry.profileAfter,
                          },
                          null,
                          2,
                        )}
                      </pre>
                    )}
                  </div>
                </details>
              )}
            </div>
          </li>
        );
      })}
    </ol>
  );
}

export function ActivityView({
  board,
  actorFilter,
  open,
}: {
  board: Board;
  actorFilter: string;
  open: (id: string) => void;
}) {
  const [query, setQuery] = useState('');
  const [kindFilter, setKindFilter] = useState('all');

  const filtered = useMemo(() => {
    const q = query.trim().toLowerCase();
    return board.log.filter((e) => {
      if (actorFilter !== 'all' && e.actor !== actorFilter) return false;
      if (kindFilter !== 'all') {
        if (kindFilter === 'stage' && e.operation !== 'stage' && e.operation !== 'claim') return false;
        if (kindFilter === 'progress' && e.operation !== 'progress') return false;
        if (kindFilter === 'edit' && e.operation !== 'create' && e.operation !== 'edit') return false;
        if (kindFilter === 'delete' && e.operation !== 'delete') return false;
        if (kindFilter === 'note' && e.operation && e.operation !== 'note') return false;
      }
      if (!q) return true;
      const liveTitle = board.tasks.find((t) => t.id === e.task)?.title || '';
      const snapTitle = e.before?.title || e.after?.title || '';
      return [e.task, e.removedTask, e.id, e.text, e.actor, e.account, liveTitle, snapTitle]
        .filter(Boolean)
        .some((s) => s!.toLowerCase().includes(q));
    });
  }, [board.log, board.tasks, actorFilter, kindFilter, query]);

  return (
    <div className="activity-page">
      <div className="activity-toolbar">
        <div className="search-input-wrap grow">
          <Search size={14} />
          <input
            type="search"
            placeholder="按任务 ID（含已删除任务原 ID）、标题、提交号或记录内容检索追溯…"
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            aria-label="检索操作记录与历史任务"
          />
        </div>
        <div className="segmented-control sm" role="group" aria-label="记录类型筛选">
          {[
            { id: 'all', label: '全部' },
            { id: 'stage', label: '认领与审阅' },
            { id: 'progress', label: '进度与 PR' },
            { id: 'edit', label: '发布与编辑' },
            { id: 'delete', label: '删除归档' },
            { id: 'note', label: '工作备注' },
          ].map((item) => (
            <button
              key={item.id}
              type="button"
              className={kindFilter === item.id ? 'is-active' : ''}
              onClick={() => setKindFilter(item.id)}
            >
              {item.label}
            </button>
          ))}
        </div>
      </div>

      <ReadHistory />

      <div className="log-panel">
        <header className="log-panel-head">
          <strong>版本变更与协作时间线</strong>
          <small>当前版本 v{board.revision} · 共匹配 {filtered.length} 条记录</small>
        </header>
        <Journal board={board} entries={filtered} open={open} />
      </div>
    </div>
  );
}

export function BoardDetail({
  board,
  task,
  actor,
  open,
  edit,
  close,
}: {
  board: Board;
  task: Item;
  actor: string;
  open: (id: string) => void;
  edit: () => void;
  close: () => void;
}) {
  const [note, setNote] = useState('');
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);
  const [value, setValue] = useState(percent(task));
  const [prInput, setPrInput] = useState(task.pr || '');
  const [confirmDelete, setConfirmDelete] = useState(false);
  const noteInputRef = useRef<HTMLTextAreaElement>(null);

  const unfinishedIds = blockers(board, task);
  const blocked = unfinishedIds.length > 0;
  const mine = !task.owner || task.owner === actor;
  const children = dependentTasks(board, task.id);
  const reviewerId = reviewerFor(task);
  const ownerMember = board.members.find((m) => m.id === task.owner);
  const reviewerMember = board.members.find((m) => m.id === reviewerId);

  useEffect(() => {
    void readTeam('/api/tasks/' + encodeURIComponent(task.id)).catch((e) => setError(errorText(e)));
  }, [task.id]);

  useEffect(() => {
    setValue(percent(task));
    setPrInput(task.pr || '');
  }, [task.progress, task.stage, task.pr]);

  async function change(command: Command, toastMsg?: string) {
    if (busy) return;
    setBusy(true);
    setError('');
    try {
      await save(command, board.revision);
      if (toastMsg) pushToast(toastMsg, 'success');
      if (command.kind === 'delete') close();
      if (command.kind === 'note' || command.kind === 'stage') setNote('');
    } catch (e) {
      setError(errorText(e));
    } finally {
      setBusy(false);
    }
  }

  async function releaseToPool() {
    if (busy) return;
    setBusy(true);
    setError('');
    try {
      await save({ kind: 'stage', task: task.id, stage: 'todo' }, board.revision);
      const latest = useBoard.getState().board;
      const fresh = latest?.tasks.find((t) => t.id === task.id);
      if (latest && fresh && fresh.owner === actor) {
        await save(
          { kind: 'edit', task: task.id, fields: { ...fresh, owner: '' } },
          latest.revision,
        );
      }
      pushToast('已释放回公开待认领池', 'info');
    } catch (e) {
      setError(errorText(e));
    } finally {
      setBusy(false);
    }
  }

  function copyText(text: string, label: string) {
    void navigator.clipboard?.writeText(text).then(() => pushToast(`已复制${label}`, 'info'));
  }

  const prChanged = prInput.trim() !== (task.pr || '');
  const progressValid = Number.isInteger(value) && value >= 0 && value <= 99;
  const canSaveProgress = progressValid && (value !== percent(task) || prChanged);

  return (
    <Drawer
      title={task.title}
      onClose={close}
      eyebrow={
        <>
          <button
            type="button"
            className="copy-id-chip"
            onClick={() => copyText(task.id, '任务 ID')}
            title={`点击复制完整 ID: ${task.id}`}
          >
            <code>{shortTaskKey(task.id)}</code>
            <Copy size={11} />
          </button>
          <span className="drawer-group-badge">
            <GitBranch size={11} />
            前置 {task.deps.length} · 后续 {children.length}
          </span>
        </>
      }
      headerActions={
        mine && task.stage !== 'review' ? (
          <button type="button" className="ghost sm" onClick={edit}>
            <Pencil size={13} />
            编辑任务与关系
          </button>
        ) : null
      }
    >
      <div className="detail-stack">
        <section className={`workflow-banner wf-${visualStage(board, task)}`}>
          {mine && (task.stage === 'todo' || (task.stage === 'doing' && !task.owner)) && (
            <div className="wf-row">
              <div className="wf-copy">
                <strong>
                  {blocked
                    ? `等待 ${unfinishedIds.length} 项前置任务验收后解锁`
                    : task.reviewer === actor
                      ? '你是该任务的指定审阅人'
                      : '前置依赖已就绪，可认领开工'}
                </strong>
                <small>
                  {blocked
                    ? '所有前置任务验收（100%）后即可认领'
                    : task.reviewer === actor
                      ? '请由其他成员认领开发，完成后由你验收'
                      : '认领后转为「进行中」，可实时同步进度百分比与 PR'}
                </small>
              </div>
              <button
                type="button"
                className="primary"
                disabled={busy || blocked || task.reviewer === actor}
                onClick={() =>
                  void change(
                    { kind: 'claim', task: task.id },
                    `已认领「${task.title}」`,
                  )
                }
              >
                {blocked ? <Lock size={14} /> : <Play size={14} />}
                {blocked ? '等待前置完成' : task.stage === 'doing' ? '接手任务' : '认领并开始'}
              </button>
            </div>
          )}

          {task.owner === actor && task.stage === 'doing' && (
            <div className="wf-doing-panel">
              <div className="wf-doing-top">
                <label className="progress-slider-label">
                  <span>同步开发进度</span>
                  <div className="progress-controls-inline">
                    <input
                      type="range"
                      min={0}
                      max={99}
                      value={Number.isFinite(value) ? value : 0}
                      onChange={(e) => setValue(Number(e.target.value))}
                      aria-label="拖动调整完成百分比"
                    />
                    <div className="progress-number-box">
                      <input
                        aria-label="完成百分比"
                        type="number"
                        min={0}
                        max={99}
                        value={Number.isFinite(value) ? value : ''}
                        onChange={(e) => setValue(e.target.valueAsNumber)}
                      />
                      <span>%</span>
                    </div>
                  </div>
                </label>
                <div className="progress-presets">
                  {[25, 50, 75, 90].map((preset) => (
                    <button
                      key={preset}
                      type="button"
                      className={`preset-chip ${value === preset ? 'is-active' : ''}`}
                      onClick={() => setValue(preset)}
                    >
                      {preset}%
                    </button>
                  ))}
                </div>
              </div>

              <label className="pr-input-row">
                <span>
                  <GitPullRequest size={13} />
                  关联 GitHub PR（选填）
                </span>
                <input
                  type="url"
                  placeholder="https://github.com/org/repo/pull/12"
                  value={prInput}
                  onChange={(e) => setPrInput(e.target.value)}
                />
              </label>

              <div className="wf-actions-bar">
                <button
                  type="button"
                  disabled={busy || !canSaveProgress}
                  onClick={() =>
                    void change(
                      {
                        kind: 'progress',
                        task: task.id,
                        value,
                        ...(prChanged ? { pr: prInput.trim() } : {}),
                      },
                      `已同步进度 ${value}%`,
                    )
                  }
                >
                  保存进度
                </button>
                <button
                  type="button"
                  className="primary"
                  disabled={busy}
                  onClick={() =>
                    void change(
                      { kind: 'stage', task: task.id, stage: 'review' },
                      '已提交同伴审阅',
                    )
                  }
                >
                  <Send size={14} />
                  提交审阅
                </button>
                <button
                  type="button"
                  className="ghost muted-btn"
                  disabled={busy}
                  onClick={() => void releaseToPool()}
                >
                  释放回待认领
                </button>
              </div>
            </div>
          )}

          {task.stage === 'review' && reviewerId === actor && (
            <div className="wf-review-panel">
              <div className="wf-copy">
                <strong>轮到你审阅验收</strong>
                <small>通过后自动记为 100% 并解锁后续关联任务；如需退回，请在下方填写修改意见。</small>
              </div>
              <div className="wf-actions-bar">
                <button
                  type="button"
                  className="primary"
                  disabled={busy}
                  onClick={() =>
                    void change(
                      { kind: 'stage', stage: 'done', task: task.id },
                      '验收通过（100%）',
                    )
                  }
                >
                  <Check size={14} />
                  验收通过
                </button>
                <button
                  type="button"
                  disabled={busy || !note.trim()}
                  title={!note.trim() ? '请先在下方输入框填写退回原因' : undefined}
                  onClick={() => {
                    if (!note.trim()) {
                      noteInputRef.current?.focus();
                      return;
                    }
                    void change(
                      { kind: 'stage', stage: 'doing', task: task.id, comment: note },
                      '已退回修改',
                    );
                  }}
                >
                  退回修改
                </button>
              </div>
            </div>
          )}

          {task.stage === 'review' && reviewerId !== actor && (
            <div className="wf-row">
              <div className="wf-copy">
                <strong>正在等待 {reviewerMember?.name || reviewerId || '同伴'} 审阅</strong>
                <small>验收通过后将自动标记为 100% 并解锁后续任务</small>
              </div>
              <Badge board={board} task={task} />
            </div>
          )}

          {task.stage === 'doing' && task.owner && task.owner !== actor && (
            <div className="wf-row">
              <div className="wf-copy">
                <strong>由 {ownerMember?.name || task.owner} 认领开发中</strong>
                <small>当前进度 {percent(task)}%，可在下方追加协作记录</small>
              </div>
              <Badge board={board} task={task} />
            </div>
          )}

          {task.stage === 'done' && (
            <div className="wf-row">
              <div className="wf-copy">
                <strong>已验收归档 · 100%</strong>
                <small>
                  {children.some((t) => t.stage !== 'todo')
                    ? '已有后续依赖任务开工，当前不可直接重开'
                    : '该任务已完成全部交付'}
                </small>
              </div>
              {mine && (
                <button
                  type="button"
                  disabled={busy || children.some((t) => t.stage !== 'todo')}
                  onClick={() =>
                    void change(
                      { kind: 'stage', task: task.id, stage: 'doing' },
                      '已重新打开任务',
                    )
                  }
                >
                  <RotateCcw size={13} />
                  重新打开
                </button>
              )}
            </div>
          )}
        </section>

        {error && (
          <p role="alert" className="error">
            {error}
          </p>
        )}

        {/* Upstream & Downstream Task Relationships (Prominent!) */}
        <section className="relations-grid">
          {[
            {
              title: '前置依赖任务',
              items: board.tasks.filter((t) => task.deps.includes(t.id)),
              icon: ArrowUpLeft,
              emptyText: '无前置依赖，独立起点任务',
            },
            {
              title: '解锁后续任务',
              items: children,
              icon: ArrowDownRight,
              emptyText: '无下游依赖任务',
            },
          ].map(({ title, items: relItems, icon: Icon, emptyText }) => (
            <div key={title} className="relation-box">
              <h3>
                <Icon size={14} />
                <span>{title}</span>
                <span className="tally">{relItems.length}</span>
              </h3>
              {relItems.length ? (
                <div className="relation-list">
                  {relItems.map((rel) => {
                    const relOwner = board.members.find((m) => m.id === rel.owner);
                    return (
                      <button
                        key={rel.id}
                        type="button"
                        className="relation-item"
                        onClick={() => open(rel.id)}
                      >
                        <StatusIcon stage={visualStage(board, rel)} size={14} />
                        <span className="relation-title">{rel.title}</span>
                        {relOwner && <Avatar member={relOwner} size="xs" />}
                        <Badge board={board} task={rel} />
                      </button>
                    );
                  })}
                </div>
              ) : (
                <small className="relation-empty">{emptyText}</small>
              )}
            </div>
          ))}
        </section>

        <section className="prop-grid">
          <div className="prop-item">
            <span className="prop-label">当前状态</span>
            <Badge board={board} task={task} />
          </div>
          <div className="prop-item">
            <span className="prop-label">完成度 / 工期</span>
            <span className="prop-value">
              <b>{percent(task)}%</b> · 预计 {task.days || 1} 天
            </span>
          </div>
          <div className="prop-item">
            <span className="prop-label">认领负责人</span>
            <span className="prop-value">
              {ownerMember ? (
                <>
                  <Avatar member={ownerMember} size="xs" />
                  <b>{ownerMember.name}</b>
                </>
              ) : (
                <span className="muted-text">
                  {task.stage === 'done' ? '见提交记录' : '公开待认领'}
                </span>
              )}
            </span>
          </div>
          <div className="prop-item">
            <span className="prop-label">交叉审阅人</span>
            <span className="prop-value">
              {reviewerMember ? (
                <>
                  <Avatar member={reviewerMember} size="xs" />
                  <b>{reviewerMember.name}</b>
                </>
              ) : (
                <span className="muted-text">认领后自动指派同伴</span>
              )}
            </span>
          </div>
        </section>

        {task.pr && (
          <div className="pr-card">
            <GitPullRequest size={15} className="accent-icon" />
            <a
              href={task.pr}
              target="_blank"
              rel="noreferrer"
              className="pr-link-text"
            >
              {task.pr}
              <ExternalLink size={12} />
            </a>
            <button
              type="button"
              className="icon-button ghost xs"
              onClick={() => copyText(task.pr!, ' PR 链接')}
              title="复制 PR 链接"
              aria-label="复制 PR 链接"
            >
              <Copy size={13} />
            </button>
          </div>
        )}

        {task.description && (
          <section className="spec-card">
            <div className="deliverable-desc">
              <h3>任务说明与验收标准</h3>
              <p className="description">{task.description}</p>
            </div>
          </section>
        )}

        <section className="detail-journal-section">
          <h3>协作进展与审阅记录</h3>
          <form
            className="note-composer"
            onSubmit={(e) => {
              e.preventDefault();
              if (!note.trim()) return;
              void change({ kind: 'note', task: task.id, text: note }, '已添加工作记录');
            }}
          >
            <label className="sr-only" htmlFor="work-note">
              工作记录
            </label>
            <textarea
              ref={noteInputRef}
              id="work-note"
              rows={2}
              maxLength={4000}
              placeholder={
                task.stage === 'review' && reviewerId === actor
                  ? '输入审阅意见（退回修改时必填，按 ⌘+Enter 可发送纯备注）…'
                  : '同步开发进展、提交号或协调备注（⌘+Enter 发送）…'
              }
              value={note}
              onChange={(e) => setNote(e.target.value)}
              onKeyDown={(e) => {
                if ((e.metaKey || e.ctrlKey) && e.key === 'Enter' && note.trim()) {
                  e.preventDefault();
                  void change({ kind: 'note', task: task.id, text: note }, '已添加工作记录');
                }
              }}
            />
            <div className="note-composer-foot">
              <small>实时同步至全员时间线</small>
              <button type="submit" disabled={busy || !note.trim()}>
                <Send size={13} />
                记一条
              </button>
            </div>
          </form>

          <Journal
            board={board}
            entries={board.log.filter((e) => e.task === task.id)}
          />
        </section>

        {mine && (
          <footer className="detail-danger-bar">
            {!children.length ? (
              <div className="delete-confirm-group">
                {confirmDelete && (
                  <span className="danger-hint">删除后仍保留审计快照，确认删除？</span>
                )}
                <button
                  type="button"
                  className="delete-btn"
                  disabled={busy}
                  onClick={() =>
                    confirmDelete
                      ? void change({ kind: 'delete', task: task.id }, '已删除任务')
                      : setConfirmDelete(true)
                  }
                >
                  <Trash2 size={13} />
                  {confirmDelete ? '确认删除' : '删除任务'}
                </button>
                {confirmDelete && (
                  <button type="button" onClick={() => setConfirmDelete(false)}>
                    取消
                  </button>
                )}
              </div>
            ) : (
              <small className="muted-text">
                有 {children.length} 项后续任务依赖本项，调整前置关系前不可删除
              </small>
            )}
          </footer>
        )}
      </div>
    </Drawer>
  );
}
