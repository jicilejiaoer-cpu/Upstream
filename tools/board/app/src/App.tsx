import { useEffect, useMemo, useState } from 'react';
import {
  Activity,
  AlertTriangle,
  ChartGantt,
  Columns3,
  Layers2,
  ListTodo,
  LogOut,
  Menu,
  Minimize2,
  PanelLeftClose,
  PanelLeftOpen,
  PanelsTopLeft,
  Plus,
  RefreshCw,
  Search,
  Settings2,
  UserRound,
  X,
} from 'lucide-react';
import { blockers, dependentTasks, reviewerFor, statusLabel, type Item } from '../server/src/board';
import { ActivityView, BoardDetail } from './components/BoardDetail';
import { CommandPalette, Settings, TaskForm } from './components/BoardForms';
import { KanbanView } from './components/KanbanView';
import { ListView } from './components/ListView';
import { percent, Planning } from './components/Planning';
import { Avatar, ToastViewport } from './components/ui';
import { canClaimTask, logout, pushToast, refreshBoard, useBoard } from './lib/board-store';
import type { NavPage, TaskLayout } from './types';

type RelFilter = 'all' | 'open_claim' | 'independent' | 'has_dependents' | 'blocked';

const REL_FILTERS: { id: RelFilter; label: string; dot: string }[] = [
  { id: 'open_claim', label: '公开可认领', dot: 'done' },
  { id: 'independent', label: '独立起点任务', dot: 'neutral' },
  { id: 'has_dependents', label: '关键前置（有后续）', dot: 'doing' },
  { id: 'blocked', label: '等待前置完成', dot: 'waiting' },
];

export default function App() {
  const { board, actor, error, syncing } = useBoard();
  const [page, setPage] = useState<NavPage>('task');
  const [layout, setLayout] = useState<TaskLayout>('list');
  const [sidebarCollapsed, setSidebarCollapsed] = useState(false);
  const [mobileNavOpen, setMobileNavOpen] = useState(false);

  const [ownerFilter, setOwnerFilter] = useState('all');
  const [statusFilter, setStatusFilter] = useState('全部状态');
  const [relFilter, setRelFilter] = useState<RelFilter>('all');
  const [searchQuery, setSearchQuery] = useState('');

  const [taskId, setTask] = useState<string | null>(
    new URLSearchParams(location.search).get('task'),
  );
  const [form, setForm] = useState<{ edit?: Item } | null>(null);
  const [paletteOpen, setPaletteOpen] = useState(false);
  const [settings, setSettings] = useState(false);

  useEffect(
    () =>
      window.qsDesktop?.onOpenTask?.((id) => {
        setForm(null);
        setSettings(false);
        setPaletteOpen(false);
        setTask(id);
      }),
    [],
  );

  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'k') {
        e.preventDefault();
        if (board) setPaletteOpen((v) => !v);
        return;
      }
      if (
        e.key.toLowerCase() === 'c' &&
        !e.metaKey &&
        !e.ctrlKey &&
        !e.altKey &&
        board &&
        !form &&
        !settings &&
        !paletteOpen &&
        !taskId
      ) {
        const tag = (e.target as HTMLElement | null)?.tagName;
        if (tag && ['INPUT', 'TEXTAREA', 'SELECT'].includes(tag)) return;
        e.preventDefault();
        setForm({});
      }
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, [board, form, settings, paletteOpen, taskId]);

  const clearFilters = () => {
    setOwnerFilter('all');
    setStatusFilter('全部状态');
    setRelFilter('all');
    setSearchQuery('');
  };

  const switchPage = (next: NavPage, nextLayout?: TaskLayout) => {
    setPage(next);
    if (nextLayout) setLayout(nextLayout);
    setMobileNavOpen(false);
  };

  const activeTask = board?.tasks.find((t) => t.id === taskId) || null;
  const currentMember = board?.members.find((m) => m.id === actor);

  const isMyRelevantTask = (t: Item) => {
    if (!board) return false;
    if (t.owner === actor) return true;
    if (t.stage === 'review' && reviewerFor(t) === actor) return true;
    if (!t.owner && canClaimTask(board, t, actor)) return true;
    return false;
  };

  const matchRelFilter = (t: Item, rf: RelFilter): boolean => {
    if (!board || rf === 'all') return true;
    if (rf === 'open_claim') return !t.owner && canClaimTask(board, t, actor);
    if (rf === 'independent') return t.deps.length === 0;
    if (rf === 'has_dependents') return dependentTasks(board, t.id).length > 0;
    if (rf === 'blocked') return t.stage !== 'done' && blockers(board, t).length > 0;
    return true;
  };

  const myActionCount = useMemo(() => {
    if (!board) return 0;
    return board.tasks.filter(
      (t) =>
        t.stage !== 'done' &&
        (t.owner === actor || (t.stage === 'review' && reviewerFor(t) === actor)),
    ).length;
  }, [board, actor]);

  const myReviewCount = useMemo(() => {
    if (!board) return 0;
    return board.tasks.filter((t) => t.stage === 'review' && reviewerFor(t) === actor).length;
  }, [board, actor]);

  const filteredTasks = useMemo(() => {
    if (!board) return [];
    const q = searchQuery.trim().toLowerCase();
    return board.tasks.filter((t) => {
      if (page === 'mine' && !isMyRelevantTask(t)) return false;
      if (!matchRelFilter(t, relFilter)) return false;
      if (ownerFilter !== 'all' && t.owner !== ownerFilter) return false;
      if (statusFilter !== '全部状态' && statusLabel(board, t) !== statusFilter) return false;
      if (!q) return true;
      const ownerName = board.members.find((m) => m.id === t.owner)?.name || '';
      return [t.title, t.id, t.description, ownerName]
        .filter(Boolean)
        .some((s) => s!.toLowerCase().includes(q));
    });
  }, [board, page, relFilter, ownerFilter, statusFilter, searchQuery, actor]);

  const teamPct = useMemo(() => {
    if (!board || !board.tasks.length) return 0;
    return Math.round(
      board.tasks.reduce((sum, t) => sum + percent(t), 0) / board.tasks.length,
    );
  }, [board]);

  const doneTotal = useMemo(
    () => (board ? board.tasks.filter((t) => t.stage === 'done').length : 0),
    [board],
  );

  const hasActiveFilter =
    ownerFilter !== 'all' ||
    statusFilter !== '全部状态' ||
    relFilter !== 'all' ||
    searchQuery.trim() !== '';

  const shortcutSymbol =
    typeof navigator !== 'undefined' && /Mac|iPhone|iPad/i.test(navigator.platform)
      ? '⌘K'
      : 'Ctrl+K';

  return (
    <div className={`app-shell ${sidebarCollapsed ? 'sidebar-collapsed' : ''}`}>
      <a className="skip" href="#board-main">
        跳到任务列表
      </a>

      {mobileNavOpen && (
        <div
          className="mobile-nav-backdrop"
          onClick={() => setMobileNavOpen(false)}
          aria-hidden="true"
        />
      )}

      <aside className={`sidebar ${mobileNavOpen ? 'is-open' : ''}`} aria-label="工作空间导航">
        <div className="sidebar-top">
          <div className="brand">
            <span className="brand-icon">
              <Layers2 size={18} />
            </span>
            {!sidebarCollapsed && (
              <div className="brand-copy">
                <b>上游协作台</b>
                <span>任务关系与进度同步</span>
              </div>
            )}
          </div>
          <button
            type="button"
            className="icon-button ghost sm desktop-only"
            onClick={() => setSidebarCollapsed(!sidebarCollapsed)}
            aria-label={sidebarCollapsed ? '展开侧边栏' : '收起侧边栏'}
            title={sidebarCollapsed ? '展开侧边栏' : '收起侧边栏'}
          >
            {sidebarCollapsed ? <PanelLeftOpen size={16} /> : <PanelLeftClose size={16} />}
          </button>
          <button
            type="button"
            className="icon-button ghost sm mobile-only"
            onClick={() => setMobileNavOpen(false)}
            aria-label="关闭导航菜单"
          >
            <X size={16} />
          </button>
        </div>

        {board && (
          <div className="sidebar-quick-actions">
            <button
              type="button"
              className="primary create-btn"
              onClick={() => {
                setMobileNavOpen(false);
                setForm({});
              }}
              title="发布新任务 (快捷键 C)"
            >
              <Plus size={15} />
              {!sidebarCollapsed && <span>发布任务</span>}
            </button>
            {!sidebarCollapsed && (
              <button
                type="button"
                className="cmd-trigger-btn"
                onClick={() => setPaletteOpen(true)}
                title="全局搜索与快捷跳转"
              >
                <Search size={14} />
                <kbd>{shortcutSymbol}</kbd>
              </button>
            )}
          </div>
        )}

        <nav className="sidebar-nav" aria-label="看板主视图">
          {[
            {
              id: 'task' as const,
              label: '任务大厅',
              icon: ListTodo,
              badge: board ? String(board.tasks.length) : undefined,
              urgent: false,
            },
            {
              id: 'mine' as const,
              label: '我的任务',
              icon: UserRound,
              badge: board ? String(myActionCount) : undefined,
              urgent: myReviewCount > 0,
            },
            {
              id: 'plan' as const,
              label: '任务关系图',
              icon: ChartGantt,
              badge: undefined,
              urgent: false,
            },
            {
              id: 'log' as const,
              label: '协作动态',
              icon: Activity,
              badge: board ? `v${board.revision}` : undefined,
              urgent: false,
            },
          ].map(({ id, label, icon: Icon, badge, urgent }) => (
            <button
              key={id}
              type="button"
              className={`nav-item ${page === id ? 'is-active' : ''}`}
              aria-current={page === id ? 'page' : undefined}
              onClick={() => switchPage(id)}
              title={sidebarCollapsed ? label : undefined}
            >
              <Icon size={16} />
              {!sidebarCollapsed && <span className="nav-label">{label}</span>}
              {!sidebarCollapsed && badge && (
                <span className={`nav-badge ${urgent ? 'is-urgent' : ''}`}>{badge}</span>
              )}
            </button>
          ))}
        </nav>

        {board && !sidebarCollapsed && (
          <div className="sidebar-streams">
            <div className="sidebar-section-head">
              <span>任务关系速筛</span>
              {relFilter !== 'all' && (
                <button type="button" className="text-reset" onClick={() => setRelFilter('all')}>
                  全部
                </button>
              )}
            </div>
            <div className="stream-nav-list">
              {REL_FILTERS.map((rf) => {
                const count = board.tasks.filter((t) => matchRelFilter(t, rf.id)).length;
                const active = relFilter === rf.id && page !== 'log';
                return (
                  <button
                    key={rf.id}
                    type="button"
                    className={`stream-nav-item ${active ? 'is-active' : ''}`}
                    onClick={() => {
                      if (page === 'log') setPage('task');
                      setRelFilter(active ? 'all' : rf.id);
                      setMobileNavOpen(false);
                    }}
                  >
                    <span className={`stream-dot dot-${rf.dot}`} />
                    <span className="stream-nav-title">{rf.label}</span>
                    <small>{count}</small>
                  </button>
                );
              })}
            </div>
          </div>
        )}

        <div className="sidebar-foot">
          <div className="conn-bar">
            <button
              type="button"
              className="conn-pill"
              onClick={() => setSettings(true)}
              title="连接与个人资料设置"
            >
              <i className={`connection-dot ${error ? 'offline' : 'online'}`} />
              {!sidebarCollapsed && (
                <span>
                  {error ? '云端连接异常' : '云端实时同步'}
                </span>
              )}
            </button>
            {!sidebarCollapsed && (
              <button
                type="button"
                className={`icon-button ghost xs ${syncing ? 'is-spinning' : ''}`}
                onClick={() => void refreshBoard()}
                title="立即同步刷新"
                aria-label="立即同步刷新"
              >
                <RefreshCw size={13} />
              </button>
            )}
          </div>

          {board && (
            <div className="operator-bar">
              <Avatar member={currentMember} size="sm" />
              {!sidebarCollapsed && (
                <div className="operator-meta">
                  <strong>{currentMember?.name || actor}</strong>
                  <small>已登录团队账号</small>
                </div>
              )}
              <div className="operator-actions">
                <button
                  type="button"
                  className="icon-button ghost xs"
                  onClick={() => setSettings(true)}
                  title="个人资料与账号设置"
                  aria-label="个人资料与账号设置"
                >
                  <Settings2 size={14} />
                </button>
                <button
                  type="button"
                  className="icon-button ghost xs"
                  title="退出当前会话并返回登录窗口"
                  aria-label="退出登录"
                  onClick={() => {
                    logout();
                    pushToast('已返回登录窗口', 'info');
                  }}
                >
                  <LogOut size={14} />
                </button>
              </div>
            </div>
          )}
        </div>
      </aside>

      <div className="workspace-main">
        <header className="topbar">
          <div className="topbar-left">
            <button
              type="button"
              className="icon-button ghost sm mobile-only"
              onClick={() => setMobileNavOpen(true)}
              aria-label="打开导航菜单"
            >
              <Menu size={18} />
            </button>

            <div className="view-breadcrumb">
              <h1>
                {page === 'task'
                  ? '任务大厅'
                  : page === 'mine'
                    ? '我的任务'
                    : page === 'plan'
                      ? '任务关系图'
                      : '协作动态'}
              </h1>
              {relFilter !== 'all' && page !== 'log' && (
                <button
                  type="button"
                  className="active-stream-pill"
                  onClick={() => setRelFilter('all')}
                  title="点击清除关系筛选"
                >
                  <span>{REL_FILTERS.find((r) => r.id === relFilter)?.label}</span>
                  <X size={12} />
                </button>
              )}
            </div>

            {board && (
              <div className="team-progress-pill" title="全部任务平均进度与已完成项数">
                <span className="tp-bar" aria-hidden="true">
                  <i style={{ width: `${teamPct}%` }} />
                </span>
                <strong>{teamPct}%</strong>
                <span className="tp-label">整体进度</span>
                <span className="tp-sep">·</span>
                <b>
                  {doneTotal}/{board.tasks.length}
                </b>
                <span className="tp-label">已完成</span>
              </div>
            )}
          </div>

          {board && (
            <div className="topbar-right">
              {page !== 'log' && (
                <div className="search-input-wrap compact">
                  <Search size={13} />
                  <input
                    type="search"
                    placeholder="搜索任务名称、编号…"
                    value={searchQuery}
                    onChange={(e) => setSearchQuery(e.target.value)}
                    aria-label="搜索任务"
                  />
                </div>
              )}

              <select
                className="filter-select"
                aria-label={page !== 'log' ? '筛选负责人' : '筛选记录人'}
                value={ownerFilter}
                onChange={(e) => setOwnerFilter(e.target.value)}
              >
                <option value="all">{page !== 'log' ? '全部成员' : '全部记录人'}</option>
                {board.members.map((m) => (
                  <option key={m.id} value={m.id}>
                    {m.name}
                  </option>
                ))}
                {page === 'log' &&
                  Array.from(new Set(board.log.map((e) => e.actor)))
                    .filter((id) => !board.members.some((m) => m.id === id))
                    .map((id) => (
                      <option key={id} value={id}>
                        {id}
                      </option>
                    ))}
                {page !== 'log' && <option value="">公开待认领</option>}
              </select>

              {page !== 'log' && (
                <select
                  className="filter-select"
                  aria-label="筛选状态"
                  value={statusFilter}
                  onChange={(e) => setStatusFilter(e.target.value)}
                >
                  {['全部状态', '待开始', '等前置', '进行中', ...(board.tasks.some((task) => task.stage === 'review') ? ['待审阅'] : []), '已完成'].map((s) => (
                    <option key={s} value={s}>
                      {s}
                    </option>
                  ))}
                </select>
              )}

              {hasActiveFilter && page !== 'log' && (
                <button
                  type="button"
                  className="ghost sm reset-btn"
                  onClick={clearFilters}
                  title="清空筛选条件"
                >
                  <X size={13} />
                  重置
                </button>
              )}

              {(page === 'task' || page === 'mine') && (
                <div className="segmented-control sm" role="group" aria-label="视图布局切换">
                  <button
                    type="button"
                    className={layout === 'list' ? 'is-active' : ''}
                    onClick={() => setLayout('list')}
                  >
                    <ListTodo size={13} />
                    列表
                  </button>
                  <button
                    type="button"
                    className={layout === 'kanban' ? 'is-active' : ''}
                    onClick={() => setLayout('kanban')}
                  >
                    <Columns3 size={13} />
                    看板
                  </button>
                </div>
              )}

              {window.qsDesktop && (
                <div className="desktop-window-btns">
                  <button
                    type="button"
                    className="sm"
                    title={
                      window.qsDesktop.platform === 'darwin'
                        ? '显示 / 隐藏置顶悬浮小窗 · ⌘⇧Space'
                        : '显示 / 隐藏置顶悬浮小窗 · Ctrl+Shift+Space'
                    }
                    onClick={() => void window.qsDesktop?.toggleMini()}
                  >
                    <PanelsTopLeft size={13} />
                    <span>小窗</span>
                  </button>
                  <button
                    type="button"
                    className="sm"
                    title="最小化主窗口到系统托盘（点击窗口关闭按钮也会自动驻留托盘）"
                    onClick={() => void window.qsDesktop?.minimizeToTray?.()}
                  >
                    <Minimize2 size={13} />
                    <span>托盘</span>
                  </button>
                </div>
              )}
            </div>
          )}
        </header>

        <main className="board-main" id="board-main" tabIndex={-1}>
          {error && (
            <div className="offline-banner" role="alert">
              <AlertTriangle size={15} />
              <span>{error}</span>
              <div className="offline-banner-actions">
                <button type="button" className="sm" onClick={() => void refreshBoard()}>
                  <RefreshCw size={12} />
                  立即重试
                </button>
                <button type="button" className="sm" onClick={() => setSettings(true)}>
                  连接设置
                </button>
              </div>
            </div>
          )}

          {board ? (
            page === 'plan' ? (
              <Planning
                board={board}
                items={filteredTasks}
                selectedId={taskId}
                open={setTask}
              />
            ) : page === 'log' ? (
              <ActivityView
                board={board}
                actorFilter={ownerFilter}
                open={setTask}
              />
            ) : layout === 'kanban' ? (
              <KanbanView
                board={board}
                items={filteredTasks}
                actor={actor}
                selectedId={taskId}
                open={setTask}
                createNew={() => setForm({})}
              />
            ) : (
              <ListView
                board={board}
                items={filteredTasks}
                actor={actor}
                mode={page}
                selectedId={taskId}
                open={setTask}
                createNew={() => setForm({})}
              />
            )
          ) : (
            <div className="loading-panel">
              <p>{error ? '无法连接云端看板，请稍后重试' : '正在同步任务数据…'}</p>
              {error && (
                <button type="button" className="primary" onClick={() => setSettings(true)}>
                  打开连接设置
                </button>
              )}
            </div>
          )}
        </main>
      </div>

      {board && activeTask && (
        <BoardDetail
          key={activeTask.id}
          board={board}
          task={activeTask}
          actor={actor}
          open={setTask}
          close={() => setTask(null)}
          edit={() => setForm({ edit: activeTask })}
        />
      )}

      {board && form && (
        <TaskForm
          board={board}
          task={form.edit}
          close={() => setForm(null)}
          saved={(id) => {
            setForm(null);
            setTask(id);
          }}
        />
      )}

      {board && paletteOpen && (
        <CommandPalette
          board={board}
          close={() => setPaletteOpen(false)}
          openTask={(id) => setTask(id)}
          navigate={switchPage}
          createNew={() => setForm({})}
          openSettings={() => setSettings(true)}
        />
      )}

      {settings && <Settings close={() => setSettings(false)} />}

      <ToastViewport />
    </div>
  );
}
