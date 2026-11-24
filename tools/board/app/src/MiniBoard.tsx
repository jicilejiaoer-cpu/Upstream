import { useEffect, useState } from 'react';
import {
  ArrowUpRight,
  Check,
  Layers2,
  Lock,
  Maximize2,
  Pin,
  PinOff,
  Play,
  Plus,
  Send,
  X,
} from 'lucide-react';
import { blockers, dependentTasks, reviewerFor, type Item } from '../server/src/board';
import { Avatar, Badge, ToastViewport } from './components/ui';
import {
  canClaimTask,
  errorText,
  percent,
  pushToast,
  save,
  useBoard,
} from './lib/board-store';

export default function MiniBoard() {
  const { board, actor, error } = useBoard();
  const [pinned, setPinned] = useState(true);
  const [busyId, setBusyId] = useState<string | null>(null);

  useEffect(() => {
    void window.qsDesktop?.isMiniPinned?.().then(setPinned);
  }, []);

  const currentMember = board?.members.find((m) => m.id === actor);

  const priority = (t: Item) =>
    t.stage === 'review' && reviewerFor(t) === actor
      ? 0
      : t.stage === 'doing' && t.owner === actor
        ? 1
        : board && canClaimTask(board, t, actor)
          ? 2
          : 3;

  const mine =
    board?.tasks
      .filter(
        (t) =>
          t.stage !== 'done' &&
          (t.owner === actor ||
            (t.stage === 'review' && reviewerFor(t) === actor) ||
            (!t.owner && canClaimTask(board, t, actor))),
      )
      .sort((a, b) => priority(a) - priority(b)) || [];

  const reviewCount = mine.filter((t) => t.stage === 'review' && reviewerFor(t) === actor).length;
  const doingCount = mine.filter((t) => t.stage === 'doing' && t.owner === actor).length;
  const readyCount = board ? mine.filter((t) => canClaimTask(board, t, actor)).length : 0;

  const openMain = (id?: string) =>
    window.qsDesktop
      ? void window.qsDesktop.openMain(id)
      : location.assign('./?window=main' + (id ? '&task=' + encodeURIComponent(id) : ''));

  async function togglePin() {
    if (!window.qsDesktop) return;
    const next = await window.qsDesktop.toggleMiniPin();
    setPinned(next);
    pushToast(next ? '小窗已保持置顶' : '已取消窗口置顶', 'info');
  }

  async function quickAction(
    e: React.MouseEvent,
    taskId: string,
    fn: () => Promise<void>,
    okMsg: string,
  ) {
    e.stopPropagation();
    if (busyId) return;
    setBusyId(taskId);
    try {
      await fn();
      pushToast(okMsg, 'success');
    } catch (err) {
      pushToast(errorText(err), 'error');
    } finally {
      setBusyId(null);
    }
  }

  const shortcutHint =
    window.qsDesktop?.platform === 'darwin' ? '⌘⇧Space 显隐' : 'Ctrl+Shift+Space 显隐';

  return (
    <main className="mini-hud">
      <header className="mini-hud-head">
        <div className="mini-brand">
          <span className="mini-brand-glyph">
            <Layers2 size={14} />
          </span>
          <strong>上游 · 随手看板</strong>
          <i
            className={`connection-dot ${error ? 'offline' : 'online'}`}
            title={error ? '连接异常' : '云端实时同步'}
          />
        </div>

        <div className="mini-window-tools">
          {window.qsDesktop && (
            <button
              type="button"
              className={`icon-button ghost xs ${pinned ? 'is-pinned' : ''}`}
              onClick={() => void togglePin()}
              aria-label={pinned ? '取消置顶' : '窗口置顶'}
              title={pinned ? '已置顶（点击取消）' : '点击固定在最前'}
            >
              {pinned ? <Pin size={13} /> : <PinOff size={13} />}
            </button>
          )}
          <button
            type="button"
            className="icon-button ghost xs"
            onClick={() => openMain()}
            aria-label="展开主窗口"
            title="展开完整协作台"
          >
            <Maximize2 size={13} />
          </button>
          <button
            type="button"
            className="icon-button ghost xs"
            aria-label="关闭小窗"
            title="隐藏小窗"
            onClick={() => (window.qsDesktop ? void window.qsDesktop.hideMini() : openMain())}
          >
            <X size={14} />
          </button>
        </div>
      </header>

      {error && <p className="mini-error">{error}</p>}

      {board && (
        <section className="mini-summary-strip">
          <div className="mini-operator">
            <Avatar member={currentMember} size="sm" />
            <div>
              <b>{currentMember?.name || actor}</b>
              <small>{mine.length} 项相关或可认领</small>
            </div>
          </div>
          <div className="mini-counters">
            <span className={reviewCount ? 'is-review' : ''}>
              <b>{reviewCount}</b>待审
            </span>
            <span className={doingCount ? 'is-doing' : ''}>
              <b>{doingCount}</b>在制
            </span>
            <span>
              <b>{readyCount}</b>可领
            </span>
          </div>
        </section>
      )}

      <div className="mini-list">
        {board &&
          mine.map((t) => {
            const p = priority(t);
            const pct = percent(t);
            const unfinished = blockers(board, t);
            const downCount = dependentTasks(board, t.id).length;
            const claimable = canClaimTask(board, t, actor);
            const busy = busyId === t.id;

            const relSummary = [
              !t.owner ? '公开待认领' : '',
              t.deps.length ? `前置 ${t.deps.length} 项` : '独立起点',
              downCount ? `解锁 ${downCount} 项` : '',
            ]
              .filter(Boolean)
              .join(' · ');

            return (
              <div
                key={t.id}
                role="button"
                tabIndex={0}
                className={`mini-card ${p === 0 ? 'needs-review' : ''}`}
                onClick={() => openMain(t.id)}
                onKeyDown={(e) => {
                  if (e.key === 'Enter' || e.key === ' ') {
                    e.preventDefault();
                    openMain(t.id);
                  }
                }}
              >
                <div className="mini-card-top">
                  <strong className="mini-card-title">{t.title}</strong>
                  <Badge board={board} task={t} />
                </div>

                {t.stage === 'doing' && (
                  <div className="mini-progress-line">
                    <div className="mini-progress-track">
                      <i style={{ width: `${pct}%` }} />
                    </div>
                    <small>{pct}%</small>
                  </div>
                )}

                <div className="mini-card-foot">
                  <small className="mini-card-sub">
                    {p === 0 ? (
                      '同伴已提交 · 请你审阅'
                    ) : unfinished.length > 0 ? (
                      <span className="mini-blocked-text">
                        <Lock size={10} /> 等待{' '}
                        {board.tasks.find((x) => x.id === unfinished[0])?.title}
                      </span>
                    ) : (
                      relSummary
                    )}
                  </small>

                  <div className="mini-card-actions">
                    {p === 0 && (
                      <button
                        type="button"
                        className="micro-action-btn review-solid"
                        disabled={busy}
                        onClick={(e) =>
                          void quickAction(
                            e,
                            t.id,
                            () => save({ kind: 'stage', task: t.id, stage: 'done' }, board.revision),
                            '已验收通过（100%）',
                          )
                        }
                      >
                        <Check size={11} />
                        通过
                      </button>
                    )}

                    {t.stage === 'doing' && t.owner === actor && (
                      <>
                        {pct < 95 && (
                          <button
                            type="button"
                            className="micro-action-btn"
                            disabled={busy}
                            onClick={(e) => {
                              const nextVal = Math.min(99, pct + 15);
                              void quickAction(
                                e,
                                t.id,
                                () =>
                                  save(
                                    { kind: 'progress', task: t.id, value: nextVal },
                                    board.revision,
                                  ),
                                `进度同步为 ${nextVal}%`,
                              );
                            }}
                          >
                            <Plus size={10} />
                            15%
                          </button>
                        )}
                        <button
                          type="button"
                          className="micro-action-btn primary-soft"
                          disabled={busy}
                          onClick={(e) =>
                            void quickAction(
                              e,
                              t.id,
                              () =>
                                save({ kind: 'stage', task: t.id, stage: 'review' }, board.revision),
                              '已提交审阅',
                            )
                          }
                        >
                          <Send size={10} />
                          提审
                        </button>
                      </>
                    )}

                    {claimable && (
                      <button
                        type="button"
                        className="micro-action-btn primary-soft"
                        disabled={busy}
                        onClick={(e) =>
                          void quickAction(
                            e,
                            t.id,
                            () => save({ kind: 'claim', task: t.id }, board.revision),
                            '已认领任务',
                          )
                        }
                      >
                        <Play size={10} />
                        认领
                      </button>
                    )}
                  </div>
                </div>
              </div>
            );
          })}

        {!mine.length && (
          <div className="mini-empty">
            <p>{board ? '当前没有待跟进或可认领的任务' : '正在同步看板…'}</p>
          </div>
        )}
      </div>

      <footer className="mini-hud-foot">
        <button type="button" className="mini-open-btn" onClick={() => openMain()}>
          <span>打开完整协作台</span>
          <ArrowUpRight size={14} />
        </button>
        {window.qsDesktop && <kbd className="mini-kbd">{shortcutHint}</kbd>}
      </footer>

      <ToastViewport />
    </main>
  );
}
