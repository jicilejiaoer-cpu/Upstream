import { useEffect, useMemo, useState, type FormEvent } from 'react';
import {
  Activity,
  ChartGantt,
  Cloud,
  Columns3,
  ListTodo,
  LogOut,
  Minimize2,
  PanelsTopLeft,
  Plus,
  RefreshCw,
  Search,
  Settings2,
  UserRound,
} from 'lucide-react';
import { dependentTasks, type Board, type Fields, type Item } from '../../server/src/board';
import {
  errorText,
  login,
  logout,
  pushToast,
  refreshBoard,
  save,
  useBoard,
  visualStage,
  wouldCreateCycle,
} from '../lib/board-store';
import type { NavPage, TaskLayout } from '../types';
import { Avatar, Badge, Modal, shortTaskKey, StatusIcon } from './ui';

export function TaskForm({
  board,
  task,
  close,
  saved,
}: {
  board: Board;
  task?: Item;
  close: () => void;
  saved: (id: string) => void;
}) {
  const defaultGroup = task?.group || board.groups[0]?.id || 'base';
  const [fields, set] = useState<Fields>(() =>
    task
      ? { ...task }
      : {
          title: '',
          description: '',
          group: defaultGroup,
          owner: '',
          deps: [],
          days: 1,
        },
  );
  const [depQuery, setDepQuery] = useState('');
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);
  const [original] = useState(() => JSON.stringify(task));
  const changed =
    !!task && JSON.stringify(board.tasks.find((t) => t.id === task?.id)) !== original;

  function update<K extends keyof Fields>(key: K, value: Fields[K]) {
    set((old) => ({ ...old, [key]: value }));
  }

  const candidateDeps = useMemo(() => {
    const q = depQuery.trim().toLowerCase();
    return board.tasks
      .filter((t) => t.id !== task?.id)
      .filter((t) => {
        if (!q) return true;
        const ownerName = board.members.find((m) => m.id === t.owner)?.name || '';
        return (
          t.title.toLowerCase().includes(q) ||
          t.id.toLowerCase().includes(q) ||
          ownerName.toLowerCase().includes(q)
        );
      });
  }, [board.tasks, board.members, task?.id, depQuery]);

  async function submit(e: FormEvent) {
    e.preventDefault();
    if (busy || changed) return;
    setBusy(true);
    setError('');
    try {
      const id = task?.id || crypto.randomUUID();
      await save(
        {
          kind: task ? 'edit' : 'create',
          task: id,
          fields: {
            ...fields,
            group: board.groups.some((g) => g.id === fields.group) ? fields.group : defaultGroup,
          },
        },
        board.revision,
      );
      pushToast(task ? '已更新任务信息与依赖关系' : '新任务已发布至协作台', 'success');
      saved(id);
    } catch (e) {
      setError(errorText(e));
    } finally {
      setBusy(false);
    }
  }

  return (
    <Modal
      title={task ? '编辑任务' : '发布新任务'}
      eyebrow={
        task
          ? `任务编号 ${shortTaskKey(task.id)}`
          : '发布后进入任务大厅，团队成员可自由认领并同步进度'
      }
      onClose={close}
      className="modal-wide"
    >
      <form onSubmit={submit} className="stack">
        <label>
          <span>任务名称</span>
          <input
            data-autofocus="true"
            required
            maxLength={120}
            placeholder="简明描述要完成的开发、联调或验证目标…"
            value={fields.title}
            onChange={(e) => update('title', e.target.value)}
          />
        </label>

        <label>
          <span>任务说明与验收要求（选填）</span>
          <textarea
            rows={3}
            maxLength={4000}
            placeholder="补充具体的接口约定、交付物说明或完成标准…"
            value={fields.description}
            onChange={(e) => update('description', e.target.value)}
          />
        </label>

        <div className="triple-row">
          <label>
            <span>指派负责人</span>
            <select value={fields.owner} onChange={(e) => update('owner', e.target.value)}>
              <option value="">公开待认领（自由认领）</option>
              {board.members.map((m) => (
                <option key={m.id} value={m.id}>
                  {m.name}
                </option>
              ))}
            </select>
          </label>

          <label>
            <span>审阅人</span>
            <select
              value={fields.reviewer || ''}
              onChange={(e) => update('reviewer', e.target.value)}
            >
              <option value="">同伴交叉审阅（自动）</option>
              {board.members
                .filter((m) => m.id !== fields.owner)
                .map((m) => (
                  <option key={m.id} value={m.id}>
                    {m.name}
                  </option>
                ))}
            </select>
          </label>

          <label>
            <span>预计工期（天）</span>
            <input
              type="number"
              min={1}
              max={60}
              required
              value={fields.days ?? 1}
              onChange={(e) => update('days', Number(e.target.value))}
            />
          </label>
        </div>

        <fieldset className="deps-fieldset">
          <legend>
            <span>任务关系 · 前置依赖</span>
            <small>
              {fields.deps.length
                ? `已关联 ${fields.deps.length} 项前置任务（全部验收后本项解锁）`
                : '未设前置，发布后即可认领开工'}
            </small>
          </legend>
          <div className="deps-search">
            <Search size={13} />
            <input
              type="search"
              placeholder="搜索任务名称、编号或负责人…"
              value={depQuery}
              onChange={(e) => setDepQuery(e.target.value)}
            />
          </div>
          <div className="choices">
            {candidateDeps.map((t) => {
              const checked = fields.deps.includes(t.id);
              const cycle = wouldCreateCycle(board, task?.id, t.id);
              const activeDisallowed =
                !!task && task.stage !== 'todo' && t.stage !== 'done' && !checked;
              const disabled = cycle || activeDisallowed;
              const ownerName = board.members.find((m) => m.id === t.owner)?.name;

              return (
                <label
                  key={t.id}
                  className={`choice-row ${checked ? 'is-checked' : ''} ${disabled ? 'is-disabled' : ''}`}
                >
                  <input
                    type="checkbox"
                    disabled={disabled}
                    checked={checked}
                    onChange={(e) =>
                      update(
                        'deps',
                        e.target.checked
                          ? [...fields.deps, t.id]
                          : fields.deps.filter((d) => d !== t.id),
                      )
                    }
                  />
                  <StatusIcon stage={visualStage(board, t)} size={13} />
                  <span className="choice-title">{t.title}</span>
                  {ownerName && <small className="choice-group">{ownerName}</small>}
                  {cycle ? (
                    <span className="choice-warn">循环依赖</span>
                  ) : activeDisallowed ? (
                    <span className="choice-warn">未完前置</span>
                  ) : (
                    <Badge board={board} task={t} />
                  )}
                </label>
              );
            })}
            {!candidateDeps.length && (
              <p className="empty-state compact">没有可关联的任务</p>
            )}
          </div>
        </fieldset>

        {(error || changed) && (
          <p role="alert" className="error">
            {changed ? '该任务刚刚已被其他人更新，请关闭后重新打开编辑' : error}
          </p>
        )}

        <div className="actions">
          <button type="button" onClick={close}>
            取消
          </button>
          <button type="submit" className="primary" disabled={busy || changed}>
            {busy ? '正在保存…' : task ? '保存修改' : '发布任务'}
          </button>
        </div>
      </form>
    </Modal>
  );
}

export function Settings({ close }: { close: () => void }) {
  const { board, actor } = useBoard();
  const currentMember = board?.members.find((m) => m.id === actor);
  const [tab, setTab] = useState<'profile' | 'account'>(
    currentMember ? 'profile' : 'account',
  );
  const [username, setUsername] = useState(localStorage.getItem('qingshan-board-account') || '');
  const [password, setPassword] = useState('');
  const [newName, setName] = useState(currentMember?.name || '');
  const [avatarUrl, setAvatarUrl] = useState(currentMember?.avatar || '');
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (currentMember) {
      setName(currentMember.name);
      setAvatarUrl(currentMember.avatar || '');
    }
  }, [currentMember]);

  async function run(fn: () => Promise<void>, successToast?: string) {
    setBusy(true);
    setError('');
    try {
      await fn();
      if (successToast) pushToast(successToast, 'success');
      close();
    } catch (e) {
      setError(errorText(e));
    } finally {
      setBusy(false);
    }
  }

  const profileChanged =
    !!currentMember &&
    (newName.trim() !== currentMember.name || avatarUrl.trim() !== (currentMember.avatar || ''));

  return (
    <Modal
      title="个人资料与账号连接"
      eyebrow={
        `云端团队看板 · 账号 ${localStorage.getItem('qingshan-board-account') || actor}`
      }
      onClose={close}
    >
      <div className="stack">
        {currentMember && (
          <div className="segmented-control full" role="tablist">
            <button
              type="button"
              role="tab"
              aria-selected={tab === 'profile'}
              className={tab === 'profile' ? 'is-active' : ''}
              onClick={() => {
                setError('');
                setTab('profile');
              }}
            >
              <UserRound size={14} />
              个人显示资料
            </button>
            <button
              type="button"
              role="tab"
              aria-selected={tab === 'account'}
              className={tab === 'account' ? 'is-active' : ''}
              onClick={() => {
                setError('');
                setTab('account');
              }}
            >
              <Cloud size={14} />
              切换账号与连接
            </button>
          </div>
        )}

        {tab === 'profile' && currentMember ? (
          <form
            className="stack"
            onSubmit={(e) => {
              e.preventDefault();
              void run(
                () =>
                  save({
                    kind: 'profile',
                    name: newName.trim(),
                    avatar: avatarUrl.trim(),
                  }),
                '个人资料已保存',
              );
            }}
          >
            <div className="profile-preview-card">
              <Avatar
                member={{
                  ...currentMember,
                  name: newName.trim() || currentMember.name,
                  avatar: avatarUrl.trim() || undefined,
                }}
                size="lg"
              />
              <div>
                <strong>{newName.trim() || currentMember.name}</strong>
                <small>成员标识：{currentMember.id}</small>
              </div>
            </div>

            <label>
              <span>显示昵称</span>
              <input
                required
                maxLength={32}
                value={newName}
                onChange={(e) => setName(e.target.value)}
              />
            </label>

            <label>
              <span>头像图片地址（HTTPS 选填）</span>
              <input
                type="url"
                maxLength={1024}
                placeholder="https://github.com/username.png"
                value={avatarUrl}
                onChange={(e) => setAvatarUrl(e.target.value)}
              />
            </label>

            {error && (
              <p role="alert" className="error">
                {error}
              </p>
            )}

            <div className="actions">
              <button type="button" onClick={close}>
                关闭
              </button>
              <button
                type="submit"
                className="primary"
                disabled={busy || !newName.trim() || !profileChanged}
              >
                {busy ? '正在保存…' : '保存资料'}
              </button>
            </div>
          </form>
        ) : (
          <form
            className="stack"
            onSubmit={(e) => {
              e.preventDefault();
              void run(() => login(username, password), '已切换云端账号');
            }}
          >
            <label>
              <span>成员账号</span>
              <input
                data-autofocus="true"
                name="username"
                spellCheck={false}
                autoComplete="username"
                required
                placeholder="输入团队成员账号"
                value={username}
                onChange={(e) => setUsername(e.target.value)}
              />
            </label>

            <label>
              <span>登录密码</span>
              <input
                name="password"
                type="password"
                autoComplete="current-password"
                required
                placeholder="输入登录密码"
                value={password}
                onChange={(e) => setPassword(e.target.value)}
              />
            </label>

            {error && (
              <p role="alert" className="error">
                {error}
              </p>
            )}

            <div className="actions split">
              <div className="actions-left">
                <button
                  type="button"
                  className="ghost"
                  disabled={busy}
                  onClick={() => {
                    close();
                    logout();
                    pushToast('已退出并返回登录窗口', 'info');
                  }}
                >
                  <LogOut size={14} />
                  退出登录
                </button>
              </div>
              <button type="submit" className="primary" disabled={busy}>
                {busy ? '正在连接…' : '切换云端账号'}
              </button>
            </div>
          </form>
        )}
      </div>
    </Modal>
  );
}

interface PaletteCommand {
  id: string;
  section: string;
  label: string;
  sub?: string;
  icon: React.ReactNode;
  run: () => void;
}

export function CommandPalette({
  board,
  close,
  openTask,
  navigate,
  createNew,
  openSettings,
}: {
  board: Board;
  close: () => void;
  openTask: (id: string) => void;
  navigate: (page: NavPage, layout?: TaskLayout) => void;
  createNew: () => void;
  openSettings: () => void;
}) {
  const [query, setQuery] = useState('');
  const [index, setIndex] = useState(0);

  const commands = useMemo<PaletteCommand[]>(() => {
    const q = query.trim().toLowerCase();
    const actions: PaletteCommand[] = [
      {
        id: 'act-new',
        section: '快捷操作',
        label: '发布新任务',
        sub: '发布待认领任务并标注前置依赖关系',
        icon: <Plus size={15} />,
        run: () => {
          close();
          createNew();
        },
      },
      {
        id: 'nav-list',
        section: '视图跳转',
        label: '切换到任务大厅 · 列表视图',
        sub: '直观查看全部任务的前置与后续关系',
        icon: <ListTodo size={15} />,
        run: () => {
          close();
          navigate('task', 'list');
        },
      },
      {
        id: 'nav-kanban',
        section: '视图跳转',
        label: '切换到任务大厅 · 多列看板',
        sub: '拖拽卡片认领与推进开发进度',
        icon: <Columns3 size={15} />,
        run: () => {
          close();
          navigate('task', 'kanban');
        },
      },
      {
        id: 'nav-mine',
        section: '视图跳转',
        label: '打开我的任务与公开待认领池',
        sub: '聚焦待我审阅、我正在做与可自由认领的任务',
        icon: <UserRound size={15} />,
        run: () => {
          close();
          navigate('mine');
        },
      },
      {
        id: 'nav-plan',
        section: '视图跳转',
        label: '打开任务依赖关系图',
        sub: '查看上下游依赖链路与并行排期',
        icon: <ChartGantt size={15} />,
        run: () => {
          close();
          navigate('plan');
        },
      },
      {
        id: 'nav-log',
        section: '视图跳转',
        label: '打开协作动态与历史追溯',
        sub: '按任务 ID 核查变更快照与进度记录',
        icon: <Activity size={15} />,
        run: () => {
          close();
          navigate('log');
        },
      },
      {
        id: 'act-sync',
        section: '快捷操作',
        label: '立即同步最新看板状态',
        sub: `当前版本 v${board.revision}`,
        icon: <RefreshCw size={15} />,
        run: () => {
          close();
          void refreshBoard().then(() => pushToast('已同步最新看板状态', 'info'));
        },
      },
      {
        id: 'act-settings',
        section: '快捷操作',
        label: '个人资料与连接设置',
        sub: '修改显示昵称、头像或切换连接账号',
        icon: <Settings2 size={15} />,
        run: () => {
          close();
          openSettings();
        },
      },
    ];

    if (window.qsDesktop) {
      actions.push(
        {
          id: 'act-mini',
          section: '桌面控制',
          label: '显示 / 隐藏桌面置顶悬浮小窗',
          sub: window.qsDesktop.platform === 'darwin' ? '⌘⇧Space' : 'Ctrl+Shift+Space',
          icon: <PanelsTopLeft size={15} />,
          run: () => {
            close();
            void window.qsDesktop?.toggleMini();
          },
        },
        {
          id: 'act-tray',
          section: '桌面控制',
          label: '最小化主窗口到系统托盘',
          sub: '后台继续保持实时同步与随手小窗',
          icon: <Minimize2 size={15} />,
          run: () => {
            close();
            void window.qsDesktop?.minimizeToTray?.();
          },
        },
      );
    }

    actions.push({
      id: 'act-logout',
      section: '账号会话',
      label: '退出当前账号并返回独立登录窗口',
      sub: '清除当前连接会话',
      icon: <LogOut size={15} />,
      run: () => {
        close();
        logout();
      },
    });

    const taskItems: PaletteCommand[] = board.tasks.map((t) => {
      const owner = board.members.find((m) => m.id === t.owner)?.name || '公开待认领';
      const down = dependentTasks(board, t.id).length;
      const rel = `前置 ${t.deps.length} · 后续 ${down}`;
      return {
        id: `task-${t.id}`,
        section: '开发任务',
        label: t.title,
        sub: `${owner} · ${rel} · ${shortTaskKey(t.id)}`,
        icon: <StatusIcon stage={visualStage(board, t)} size={15} />,
        run: () => {
          close();
          openTask(t.id);
        },
      };
    });

    const all = q ? [...taskItems, ...actions] : [...actions.slice(0, 6), ...taskItems];
    if (!q) return all;
    return all.filter(
      (item) =>
        item.label.toLowerCase().includes(q) ||
        (item.sub && item.sub.toLowerCase().includes(q)),
    );
  }, [board, query, close, createNew, navigate, openSettings, openTask]);

  useEffect(() => {
    setIndex(0);
  }, [query]);

  return (
    <Modal
      title="快速搜索与命令"
      eyebrow="搜索任务名称、编号或操作指令"
      onClose={close}
      className="palette-modal"
    >
      <div
        className="palette-wrap"
        onKeyDown={(e) => {
          if (e.key === 'ArrowDown') {
            e.preventDefault();
            setIndex((i) => (commands.length ? (i + 1) % commands.length : 0));
          } else if (e.key === 'ArrowUp') {
            e.preventDefault();
            setIndex((i) => (commands.length ? (i - 1 + commands.length) % commands.length : 0));
          } else if (e.key === 'Enter' && commands[index]) {
            e.preventDefault();
            commands[index].run();
          }
        }}
      >
        <div className="palette-input-row">
          <Search size={16} />
          <input
            data-autofocus="true"
            type="search"
            placeholder="输入任务关键词、编号或跳转指令…"
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            aria-label="命令面板搜索"
          />
          <kbd>ESC</kbd>
        </div>

        <div className="palette-list" role="listbox">
          {commands.map((cmd, idx) => (
            <button
              key={cmd.id}
              type="button"
              role="option"
              aria-selected={idx === index}
              className={`palette-item ${idx === index ? 'is-active' : ''}`}
              onMouseEnter={() => setIndex(idx)}
              onClick={cmd.run}
            >
              <span className="palette-item-icon">{cmd.icon}</span>
              <span className="palette-item-main">
                <strong>{cmd.label}</strong>
                {cmd.sub && <small>{cmd.sub}</small>}
              </span>
              <span className="palette-section-tag">{cmd.section}</span>
            </button>
          ))}
          {!commands.length && (
            <p className="empty-state compact">没有匹配「{query}」的任务或指令</p>
          )}
        </div>
      </div>
    </Modal>
  );
}
