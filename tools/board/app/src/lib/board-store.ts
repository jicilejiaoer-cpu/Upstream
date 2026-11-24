import { create } from 'zustand';
import {
  blockers,
  type Board,
  type Change,
  type Command,
  type Item,
} from '../../server/src/board';
import type { VisualStage } from '../types';

export const CLOUD_URL = 'https://zhaozhaoyue.top/qingshan/board';
type Snapshot = Board & { memberId: string };
const CONNECTION = 'qingshan-board-connection';

interface Connection {
  url: string;
  token: string;
}

function connection(): Connection {
  try {
    const saved = JSON.parse(localStorage.getItem(CONNECTION) || 'null');
    if (saved?.url === CLOUD_URL && typeof saved.token === 'string' && saved.token.trim())
      return { url: CLOUD_URL, token: saved.token };
  } catch {
    // Old or incomplete session data requires a new cloud login.
  }
  return { url: CLOUD_URL, token: '' };
}

export function isSessionActive(): boolean {
  return Boolean(connection().token);
}

class ApiError extends Error {
  constructor(
    message: string,
    readonly status: number,
  ) {
    super(message);
  }
}

function transientConnectionError(error: unknown) {
  return error instanceof TypeError ||
    (error instanceof DOMException && error.name === 'TimeoutError') ||
    (error instanceof ApiError && [502, 503, 504].includes(error.status));
}

// Login issues a session and board loading is read-only.
async function retryConnection<T>(operation: () => Promise<T>): Promise<T> {
  for (const delay of [300, 900]) {
    try {
      return await operation();
    } catch (error) {
      if (!transientConnectionError(error)) throw error;
      await new Promise((resolve) => setTimeout(resolve, delay));
    }
  }
  return operation();
}

async function request(config: Connection, change?: Change): Promise<Snapshot> {
  const response = await fetch(config.url + '/api/board' + (change ? '/changes' : ''), {
    method: change ? 'POST' : 'GET',
    signal: AbortSignal.timeout(6000),
    cache: 'no-store',
    headers: {
      'X-Board-Client': window.qsDesktop ? 'desktop' : 'web',
      Authorization: 'Bearer ' + config.token,
      ...(change && { 'Content-Type': 'application/json' }),
    },
    body: change ? JSON.stringify(change) : undefined,
  });
  if (!response.ok)
    throw new ApiError(
      (await response.json().catch(() => null))?.message || '团队服务暂不可用',
      response.status,
    );
  const board = (await response.json()) as Board;
  if (
    !board || !Array.isArray(board.tasks) ||
    !Array.isArray(board.members) ||
    !Array.isArray(board.log) ||
    !Array.isArray(board.groups) ||
    !Number.isInteger(board.revision)
  ) {
    throw new Error('此地址未提供项目看板');
  }
  const memberId = response.headers.get('X-Board-Actor');
  if (!memberId) throw new Error('云端未返回当前账号身份，请重新登录');
  return { ...board, memberId };
}

function same(a: Connection, b: Connection) {
  return a.url === b.url && a.token === b.token;
}

export function errorText(e: unknown) {
  return e instanceof TypeError || (e instanceof DOMException && e.name === 'TimeoutError')
    ? '连接失败，请检查服务地址和网络'
    : e instanceof Error
      ? e.message
      : '操作失败';
}

export interface ToastItem {
  id: string;
  text: string;
  tone: 'success' | 'error' | 'info';
}

interface State {
  authenticated: boolean;
  board: Board | null;
  actor: string;
  error: string;
  syncing: boolean;
  lastSyncedAt: number | null;
  toasts: ToastItem[];
}

export const useBoard = create<State>(() => ({
  authenticated: false,
  board: null,
  actor: '',
  error: '',
  syncing: false,
  lastSyncedAt: null,
  toasts: [],
}));

export function pushToast(text: string, tone: ToastItem['tone'] = 'info') {
  const id = crypto.randomUUID();
  useBoard.setState((s) => ({ toasts: [...s.toasts.slice(-1), { id, text, tone }] }));
  window.setTimeout(() => {
    useBoard.setState((s) => ({ toasts: s.toasts.filter((t) => t.id !== id) }));
  }, 3000);
}

export function dismissToast(id: string) {
  useBoard.setState((s) => ({ toasts: s.toasts.filter((t) => t.id !== id) }));
}

function show(board: Snapshot, cfg: Connection) {
  if (!same(connection(), cfg)) return;
  const state = useBoard.getState();
  if (state.board && state.board.revision > board.revision) return;
  useBoard.setState({
    authenticated: true,
    board,
    error: '',
    syncing: false,
    lastSyncedAt: Date.now(),
    actor: board.memberId,
  });
}

async function authenticate(username: string, password: string) {
  const response = await fetch(CLOUD_URL + '/api/login', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ username, password }),
    signal: AbortSignal.timeout(10000),
  });
  if (!response.ok) {
    const body = await response.json().catch(() => null);
    throw new ApiError(body?.message || '登录失败', response.status);
  }
  const data = await response.json().catch((error: unknown) => {
    if (error instanceof SyntaxError) throw new Error('服务地址未返回有效的账号信息');
    throw error;
  });
  if (typeof data?.token !== 'string' || !data.token.trim() || typeof data?.account?.username !== 'string')
    throw new Error('服务地址未返回有效的账号信息');
  return { token: data.token as string, username: data.account.username as string };
}

export async function login(username: string, password: string) {
  let session;
  try {
    session = await retryConnection(() => authenticate(username, password));
  } catch (error) {
    if (transientConnectionError(error))
      throw new Error('暂时连不上账号服务，已自动重试，请稍后再试');
    throw error;
  }
  const cfg = { url: CLOUD_URL, token: session.token };
  let board: Snapshot;
  try {
    board = await retryConnection(() => request(cfg));
  } catch (error) {
    if (transientConnectionError(error))
      throw new Error('账号已验证，但暂时无法载入团队看板，请稍后使用「账号登录」重试');
    throw error;
  }
  localStorage.setItem(CONNECTION, JSON.stringify(cfg));
  useBoard.setState({ board: null });
  show(board, cfg);
  localStorage.setItem('qingshan-board-account', session.username);
  void window.qsDesktop?.syncWorkspace();
}

export function logout(reason = '') {
  localStorage.removeItem(CONNECTION);
  useBoard.setState({
    authenticated: false,
    board: null,
    actor: '',
    syncing: false,
    error: reason,
  });
  void window.qsDesktop?.syncWorkspace();
}

export async function readTeam(path: string) {
  const cfg = connection();
  if (!cfg.token) throw new Error('请登录云端账号');
  const r = await fetch(cfg.url + path, {
    headers: {
      Authorization: 'Bearer ' + cfg.token,
      'X-Board-Client': window.qsDesktop ? 'desktop' : 'web',
    },
    signal: AbortSignal.timeout(8000),
  });
  if (!r.ok) throw new Error('读取记录失败');
  return r.json();
}

export async function refreshBoard() {
  if (!isSessionActive()) {
    useBoard.setState({ authenticated: false, board: null, actor: '', syncing: false });
    return;
  }
  const cfg = connection();
  useBoard.setState({ syncing: true });
  try {
    show(await request(cfg), cfg);
  } catch (e) {
    if (same(cfg, connection()) && e instanceof ApiError && e.status === 401) {
      logout('登录已过期，请重新登录');
      return;
    }
    if (same(cfg, connection())) {
      useBoard.setState({ error: errorText(e), syncing: false });
    }
  }
}

export async function save(command: Command, revision = useBoard.getState().board?.revision) {
  if (revision === undefined) throw new Error('看板尚未载入');
  const cfg = connection();
  if (!cfg.token || !useBoard.getState().authenticated) throw new Error('请登录云端账号');
  const change: Change = { id: crypto.randomUUID(), actor: useBoard.getState().actor, revision, command };
  try {
    let board: Snapshot;
    try {
      board = await request(cfg, change);
    } catch (error) {
      if (error instanceof ApiError) throw error;
      board = await request(cfg, change);
    }
    show(board, cfg);
  } catch (error) {
    await refreshBoard();
    throw error;
  }
  void window.qsDesktop?.syncWorkspace();
}

export function startSync() {
  const syncAuthAndBoard = () => { void refreshBoard(); };
  const onStorage = (event: StorageEvent) => {
    if (event.key === CONNECTION || event.key === null) {
      useBoard.setState({ board: null, authenticated: false, actor: '', error: '' });
      syncAuthAndBoard();
    }
  };
  syncAuthAndBoard();
  const timer = window.setInterval(() => {
    if (isSessionActive() && !document.hidden) void refreshBoard();
  }, 4000);
  const unsubscribe = window.qsDesktop?.onWorkspaceRefresh(syncAuthAndBoard);
  window.addEventListener('focus', syncAuthAndBoard);
  window.addEventListener('storage', onStorage);
  return () => {
    clearInterval(timer);
    unsubscribe?.();
    window.removeEventListener('focus', syncAuthAndBoard);
    window.removeEventListener('storage', onStorage);
  };
}

export function percent(task: Item): number {
  return task.stage === 'done' ? 100 : (task.progress ?? 0);
}

export function visualStage(board: Board, task: Item): VisualStage {
  return task.stage !== 'done' && blockers(board, task).length > 0 ? 'waiting' : task.stage;
}

export function canClaimTask(board: Board, task: Item, actor: string): boolean {
  const orphan = task.stage === 'doing' && !task.owner;
  return (
    (task.stage === 'todo' || orphan) &&
    (!task.owner || task.owner === actor) &&
    task.reviewer !== actor &&
    blockers(board, task).length === 0
  );
}

export function wouldCreateCycle(board: Board, selfId: string | undefined, candidateDepId: string): boolean {
  if (!selfId) return false;
  if (selfId === candidateDepId) return true;
  const seen = new Set<string>();
  const pending = [candidateDepId];
  while (pending.length) {
    const next = pending.pop()!;
    if (next === selfId) return true;
    if (seen.has(next)) continue;
    seen.add(next);
    const found = board.tasks.find((t) => t.id === next);
    if (found) pending.push(...found.deps);
  }
  return false;
}
