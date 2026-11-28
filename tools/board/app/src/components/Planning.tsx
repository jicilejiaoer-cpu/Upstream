import { useEffect, useMemo, useRef, useState } from 'react';
import {
  ArrowDownRight,
  ArrowUpLeft,
  CheckCircle2,
  GitFork,
  Layers,
  Workflow,
} from 'lucide-react';
import { dependentTasks, statusLabel, type Board, type Item } from '../../server/src/board';
import {
  errorText,
  percent,
  readTeam,
  visualStage,
} from '../lib/board-store';
import { Avatar, Badge, Meter } from './ui';

export { percent, Meter };

const ROW_HEIGHT = 50;
const BAR_PAD = 12;

export function Planning({
  board,
  items,
  selectedId,
  open,
}: {
  board: Board;
  items: Item[];
  selectedId?: string | null;
  open: (id: string) => void;
}) {
  const [sortMode, setSortMode] = useState<'wave' | 'list'>('wave');
  const [hoverId, setHoverId] = useState<string>('');
  const trackWrapRef = useRef<HTMLDivElement>(null);
  const [trackWidth, setTrackWidth] = useState(720);

  const endMap = useMemo(() => {
    const end = new Map<string, number>();
    const visiting = new Set<string>();
    function finish(id: string): number {
      if (end.has(id)) return end.get(id)!;
      const t = board.tasks.find((x) => x.id === id);
      if (!t || t.stage === 'done' || visiting.has(id)) return 0;
      visiting.add(id);
      const n = Math.max(0, ...t.deps.map(finish)) + (t.days || 1);
      visiting.delete(id);
      end.set(id, n);
      return n;
    }
    for (const t of board.tasks) finish(t.id);
    return end;
  }, [board.tasks]);

  const maxDay = useMemo(
    () => Math.max(1, ...board.tasks.map((t) => endMap.get(t.id) || 0)),
    [board.tasks, endMap],
  );

  const hasBaselineCol = useMemo(
    () => board.tasks.some((t) => t.stage === 'done'),
    [board.tasks],
  );
  const colOffset = hasBaselineCol ? 1 : 0;
  const totalCols = colOffset + maxDay;

  const orderedItems = useMemo(() => {
    if (sortMode === 'list') return items;
    const hasDependents = new Set(board.tasks.flatMap((t) => t.deps));
    return [...items].sort((a, b) => {
      const rank = (t: Item) => {
        if (t.stage === 'done' && hasDependents.has(t.id)) return -2;
        if (t.stage === 'done') return 1000;
        const fin = endMap.get(t.id) || 1;
        return fin - (t.days || 1);
      };
      const diff = rank(a) - rank(b);
      if (diff !== 0) return diff;
      return (endMap.get(a.id) || 0) - (endMap.get(b.id) || 0);
    });
  }, [items, sortMode, board.tasks, endMap]);

  useEffect(() => {
    const el = trackWrapRef.current;
    if (!el) return;
    const update = () => {
      const w = el.getBoundingClientRect().width;
      if (w > 40) setTrackWidth(w);
    };
    update();
    const ro = new ResizeObserver(update);
    ro.observe(el);
    return () => ro.disconnect();
  }, [orderedItems.length, totalCols]);

  const activeId =
    hoverId ||
    (selectedId && orderedItems.some((t) => t.id === selectedId) ? selectedId : '') ||
    orderedItems.find((t) => t.deps.length > 1)?.id ||
    orderedItems[0]?.id ||
    '';

  const active = orderedItems.find((t) => t.id === activeId) || orderedItems[0];

  const connectedIds = useMemo(() => {
    const set = new Set<string>();
    if (!active) return set;
    set.add(active.id);
    const up = [...active.deps];
    while (up.length) {
      const cur = up.pop()!;
      if (set.has(cur)) continue;
      set.add(cur);
      const t = board.tasks.find((x) => x.id === cur);
      if (t) up.push(...t.deps);
    }
    const down = board.tasks.filter((x) => x.deps.includes(active.id)).map((x) => x.id);
    while (down.length) {
      const cur = down.pop()!;
      if (set.has(cur)) continue;
      set.add(cur);
      for (const nxt of board.tasks) {
        if (nxt.deps.includes(cur)) down.push(nxt.id);
      }
    }
    return set;
  }, [active, board.tasks]);

  const colW = trackWidth / Math.max(1, totalCols);
  const totalHeight = orderedItems.length * ROW_HEIGHT;

  function barCols(t: Item): { startCol: number; spanCols: number } {
    if (t.stage === 'done') {
      return { startCol: 0, spanCols: 1 };
    }
    const fin = endMap.get(t.id) || 1;
    const span = t.days || 1;
    return { startCol: colOffset + (fin - span), spanCols: span };
  }

  const rowMap = useMemo(
    () => new Map(orderedItems.map((item, idx) => [item.id, idx])),
    [orderedItems],
  );

  const edges = useMemo(() => {
    return orderedItems
      .flatMap((item, targetIdx) =>
        item.deps.flatMap((depId) => {
          const sourceIdx = rowMap.get(depId);
          const depTask = board.tasks.find((t) => t.id === depId);
          if (sourceIdx === undefined || !depTask) return [];

          const src = barCols(depTask);
          const dst = barCols(item);
          const srcEndCol = src.startCol + src.spanCols;
          const x1 = Math.max(8, srcEndCol * colW - BAR_PAD + 2);
          const x2 = Math.max(x1 + 12, dst.startCol * colW + BAR_PAD - 3);
          const y1 = (sourceIdx + 0.5) * ROW_HEIGHT;
          const y2 = (targetIdx + 0.5) * ROW_HEIGHT;

          let path: string;
          if (Math.abs(y2 - y1) < 1) {
            path = `M ${x1} ${y1} L ${x2} ${y2}`;
          } else {
            const midX = Math.max(x1 + 6, x2 - BAR_PAD + 1);
            const r = Math.min(
              6,
              Math.abs(y2 - y1) / 2,
              Math.max(2, (midX - x1) / 2),
              Math.max(2, (x2 - midX) / 2),
            );
            const dir = y2 > y1 ? 1 : -1;
            path = [
              `M ${x1} ${y1}`,
              `H ${midX - r}`,
              `Q ${midX} ${y1} ${midX} ${y1 + dir * r}`,
              `V ${y2 - dir * r}`,
              `Q ${midX} ${y2} ${midX + r} ${y2}`,
              `H ${x2}`,
            ].join(' ');
          }

          const direct = depId === active?.id || item.id === active?.id;
          const inChain = connectedIds.has(depId) && connectedIds.has(item.id);
          return [
            {
              key: `${depId}|${item.id}`,
              path,
              x1,
              y1,
              direct,
              inChain,
            },
          ];
        }),
      )
      .sort((a, b) => Number(a.inChain) + Number(a.direct) - (Number(b.inChain) + Number(b.direct)));
  }, [orderedItems, rowMap, board.tasks, colW, active?.id, connectedIds, colOffset, endMap]);

  const minGridWidth = Math.max(660, 290 + totalCols * 108);

  return (
    <section className="gantt-card">
      <header className="gantt-toolbar">
        <div className="gantt-toolbar-left">
          <div className="gantt-heading">
            <Workflow size={16} className="accent-icon" />
            <strong>任务依赖关系与并行排期图</strong>
          </div>
          <span className="gantt-subtitle">基于前置任务关系自动推算并行批次 · 悬停高亮完整上下游链路</span>
        </div>

        <div className="gantt-toolbar-right">
          <div className="gantt-legend" aria-label="排期图例">
            <span className="legend-item done"><i />已完成</span>
            <span className="legend-item doing"><i />进行中</span>
            {board.tasks.some((task) => task.stage === 'review') && <span className="legend-item review"><i />待审阅</span>}
            <span className="legend-item todo"><i />可认领</span>
            <span className="legend-item waiting"><i />等前置</span>
          </div>

          <div className="segmented-control sm" role="group" aria-label="排期排序方式">
            <button
              type="button"
              className={sortMode === 'wave' ? 'is-active' : ''}
              onClick={() => setSortMode('wave')}
            >
              <GitFork size={12} />
              拓扑层级
            </button>
            <button
              type="button"
              className={sortMode === 'list' ? 'is-active' : ''}
              onClick={() => setSortMode('list')}
            >
              <Layers size={12} />
              列表原序
            </button>
          </div>
        </div>
      </header>

      <div className="gantt-scroll">
        <div className="gantt-canvas" style={{ minWidth: `${minGridWidth}px` }}>
          <div className="gantt-header-row">
            <div className="gantt-label-col">任务名称 / 依赖关系</div>
            <div
              className="gantt-days-head"
              ref={trackWrapRef}
              style={{ gridTemplateColumns: `repeat(${totalCols}, minmax(0, 1fr))` }}
            >
              {hasBaselineCol && (
                <span className="day-col-head is-baseline">已完成前置</span>
              )}
              {Array.from({ length: maxDay }, (_, i) => (
                <span key={i} className="day-col-head">
                  D{i + 1}
                </span>
              ))}
            </div>
          </div>

          <div className="gantt-body">
            {orderedItems.length > 0 && (
              <svg
                className="dependency-lines"
                aria-hidden="true"
                width={trackWidth}
                height={totalHeight}
                viewBox={`0 0 ${trackWidth} ${totalHeight}`}
              >
                <defs>
                  <marker
                    id="arrow-muted"
                    viewBox="0 0 8 8"
                    refX="6.5"
                    refY="4"
                    markerWidth="6"
                    markerHeight="6"
                    orient="auto"
                  >
                    <path d="M1 1.2 L6.8 4 L1 6.8 Z" fill="#98a2b3" />
                  </marker>
                  <marker
                    id="arrow-chain"
                    viewBox="0 0 8 8"
                    refX="6.5"
                    refY="4"
                    markerWidth="6"
                    markerHeight="6"
                    orient="auto"
                  >
                    <path d="M1 1.2 L6.8 4 L1 6.8 Z" fill="#2b8a68" />
                  </marker>
                  <marker
                    id="arrow-active"
                    viewBox="0 0 8 8"
                    refX="6.5"
                    refY="4"
                    markerWidth="6.5"
                    markerHeight="6.5"
                    orient="auto"
                  >
                    <path d="M0.8 1 L7 4 L0.8 7 Z" fill="#155e46" />
                  </marker>
                </defs>

                {edges.map((edge) => {
                  const cls = edge.direct
                    ? 'active'
                    : edge.inChain
                      ? 'chain'
                      : 'muted';
                  const marker = edge.direct
                    ? 'url(#arrow-active)'
                    : edge.inChain
                      ? 'url(#arrow-chain)'
                      : 'url(#arrow-muted)';
                  return (
                    <g key={edge.key}>
                      <path
                        data-edge={edge.key}
                        d={edge.path}
                        className={`dep-edge ${cls}`}
                        markerEnd={marker}
                      />
                      <circle
                        cx={edge.x1}
                        cy={edge.y1}
                        r={edge.direct ? 3 : 2.2}
                        className={`dep-port ${cls}`}
                      />
                    </g>
                  );
                })}
              </svg>
            )}

            {orderedItems.map((t) => {
              const stage = visualStage(board, t);
              const owner = board.members.find((m) => m.id === t.owner);
              const downCount = dependentTasks(board, t.id).length;
              const { startCol, spanCols } = barCols(t);
              const leftPx = startCol * colW + BAR_PAD;
              const widthPx = Math.max(44, spanCols * colW - BAR_PAD * 2);
              const pct = percent(t);
              const isSelected = t.id === active?.id;
              const isDimmed = active && connectedIds.size > 1 && !connectedIds.has(t.id);

              const relText = [
                owner?.name || (t.stage === 'done' ? '已交付' : '待认领'),
                t.deps.length ? `前置 ${t.deps.length}` : '独立起点',
                downCount ? `解锁 ${downCount}` : '',
              ]
                .filter(Boolean)
                .join(' · ');

              return (
                <button
                  key={t.id}
                  type="button"
                  className={`gantt-row ${isSelected ? 'selected' : ''} ${isDimmed ? 'dimmed' : ''}`}
                  onMouseEnter={() => setHoverId(t.id)}
                  onFocus={() => setHoverId(t.id)}
                  onClick={() => open(t.id)}
                  title={`${t.title} · ${statusLabel(board, t)}${t.description ? ' — ' + t.description : ''}`}
                >
                  <span className="gantt-task-meta">
                    <span className="gantt-task-title-line">
                      <b className={t.stage === 'done' ? 'is-done' : ''}>{t.title}</b>
                    </span>
                    <small>{relText}</small>
                  </span>

                  <span
                    className="gantt-track-cells"
                    style={{
                      backgroundSize: `${100 / Math.max(1, totalCols)}% 100%`,
                    }}
                  >
                    <span
                      className={`gantt-bar bar-${stage} ${isSelected ? 'is-focused' : ''}`}
                      style={{
                        left: `${leftPx}px`,
                        width: `${widthPx}px`,
                      }}
                    >
                      <b className="gantt-bar-fill" style={{ width: `${pct}%` }} />
                      <span className="gantt-bar-content">
                        {owner ? (
                          <Avatar member={owner} size="xs" />
                        ) : t.stage === 'done' ? (
                          <CheckCircle2 size={12} />
                        ) : null}
                        <span className="gantt-bar-label">
                          {t.stage === 'done' ? '已完成 100%' : `${pct}%`}
                          {t.stage !== 'done' && (t.days || 1) > 1 ? ` · ${t.days}d` : ''}
                        </span>
                      </span>
                    </span>
                  </span>
                </button>
              );
            })}

            {!orderedItems.length && (
              <div className="empty-state">没有符合筛选条件的任务</div>
            )}
          </div>
        </div>
      </div>

      {active && (
        <footer className="gantt-inspector-bar">
          <div className="gantt-inspector-task">
            <Badge board={board} task={active} />
            <strong>{active.title}</strong>
          </div>

          <div className="gantt-inspector-links">
            {[
              {
                label: '前置依赖',
                icon: ArrowUpLeft,
                list: board.tasks.filter((t) => active.deps.includes(t.id)),
              },
              {
                label: '解锁后续',
                icon: ArrowDownRight,
                list: board.tasks.filter((t) => t.deps.includes(active.id)),
              },
            ].map(({ label, icon: Icon, list }) => (
              <div key={label} className="gantt-rel-group">
                <span className="gantt-rel-label">
                  <Icon size={13} />
                  {label}:
                </span>
                {list.length ? (
                  list.map((rel) => (
                    <button
                      key={rel.id}
                      type="button"
                      className={`rel-chip stage-${visualStage(board, rel)}`}
                      onClick={() => open(rel.id)}
                    >
                      {rel.title}
                    </button>
                  ))
                ) : (
                  <span className="rel-none">无</span>
                )}
              </div>
            ))}
          </div>
        </footer>
      )}
    </section>
  );
}

type ReadEvent = {
  id: number;
  username: string;
  source: string;
  action: string;
  task: string | null;
  createdAt: string;
};

export function ReadHistory() {
  const [rows, setRows] = useState<ReadEvent[]>([]);
  const [cursor, setCursor] = useState<number | null>();
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);

  async function load() {
    setBusy(true);
    setError('');
    try {
      const data = await readTeam('/api/history?kind=read&limit=20' + (cursor ? '&before=' + cursor : ''));
      if (data) {
        setRows([...rows, ...data.entries]);
        setCursor(data.nextBefore);
      }
    } catch (e) {
      setError(errorText(e));
    } finally {
      setBusy(false);
    }
  }

  return (
    <details className="read-history-card">
      <summary>
        <span>查询与读取访问审计</span>
        <small>独立分页 · 不递增任务版本号</small>
      </summary>
      <div className="read-history-body">
        {rows.length > 0 && (
          <ol className="read-log-list">
            {rows.map((e) => (
              <li key={e.id}>
                <span className="read-actor">{e.username}</span>
                <span className="source-pill">{e.source}</span>
                <code className="read-action">
                  {e.action}
                  {e.task ? ` (${e.task})` : ''}
                </code>
                <time>{new Date(e.createdAt).toLocaleString('zh-CN', { hour12: false })}</time>
              </li>
            ))}
          </ol>
        )}
        {error && (
          <p role="alert" className="error">
            {error}
          </p>
        )}
        {cursor !== null && (
          <button type="button" disabled={busy} onClick={() => void load()}>
            {busy ? '加载中…' : rows.length ? '加载更多访问记录' : '读取访问审计记录'}
          </button>
        )}
      </div>
    </details>
  );
}
