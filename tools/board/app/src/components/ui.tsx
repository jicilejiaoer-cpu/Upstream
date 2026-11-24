import { useEffect, useRef, useState, type ReactNode } from 'react';
import {
  AlertTriangle,
  CheckCircle2,
  Circle,
  CircleDot,
  Eye,
  Info,
  Lock,
  X,
} from 'lucide-react';
import { statusLabel, type Board, type Item, type Member } from '../../server/src/board';
import { dismissToast, percent, useBoard, visualStage } from '../lib/board-store';
import type { VisualStage } from '../types';

export function roleSlot(member?: Member | null): string {
  if (!member) return '';
  const r = member.role || (member.id.length === 1 ? member.id : '');
  return ['A', 'B', 'C'].includes(r) ? r : 'other';
}

export function Avatar({
  member,
  fallback,
  size = 'sm',
}: {
  member?: Member;
  fallback?: string;
  size?: 'xs' | 'sm' | 'md' | 'lg';
}) {
  const [broken, setBroken] = useState(false);
  useEffect(() => setBroken(false), [member?.avatar]);

  if (!member && !fallback) {
    return (
      <span className={`avatar avatar-${size} avatar-unassigned`} aria-hidden="true">
        ?
      </span>
    );
  }
  const slot = roleSlot(member);
  const label = member
    ? member.id.length === 1 && member.name.startsWith('成员')
      ? member.id
      : member.name.slice(0, 1).toUpperCase()
    : (fallback || '?').slice(0, 1).toUpperCase();

  return (
    <span className={`avatar avatar-${size} role-${slot || 'other'}`} aria-hidden="true">
      {member?.avatar && !broken ? (
        <img
          alt=""
          src={member.avatar}
          referrerPolicy="no-referrer"
          onError={() => setBroken(true)}
        />
      ) : (
        label
      )}
    </span>
  );
}

export function StatusIcon({ stage, size = 15 }: { stage: VisualStage; size?: number }) {
  switch (stage) {
    case 'done':
      return <CheckCircle2 size={size} className="status-glyph done" />;
    case 'review':
      return <Eye size={size} className="status-glyph review" />;
    case 'doing':
      return <CircleDot size={size} className="status-glyph doing" />;
    case 'waiting':
      return <Lock size={size - 1} className="status-glyph waiting" />;
    default:
      return <Circle size={size - 1} className="status-glyph todo" />;
  }
}

export function Badge({ board, task }: { board: Board; task: Item }) {
  const stage = visualStage(board, task);
  const label = statusLabel(board, task);
  return (
    <span className={`badge ${stage}`}>
      <StatusIcon stage={stage} size={12} />
      <span>{label}</span>
    </span>
  );
}

export function Meter({
  task,
  board,
  compact = false,
}: {
  task: Item;
  board?: Board;
  compact?: boolean;
}) {
  const value = percent(task);
  const stage = board ? visualStage(board, task) : task.stage;
  return (
    <span className={`meter ${compact ? 'compact' : ''} stage-${stage}`} aria-label={`完成 ${value}%`}>
      <i className="meter-track">
        <b style={{ width: `${value}%` }} />
      </i>
      <small>{value}%</small>
    </span>
  );
}

export function shortTaskKey(id: string): string {
  if (id.length <= 14) return id;
  if (id.startsWith('task-')) return id.slice(5, 13);
  return id.slice(0, 8);
}

function useDialogFocusAndEscape(
  ref: React.RefObject<HTMLDivElement | null>,
  onClose: () => void,
) {
  const closeRef = useRef(onClose);
  closeRef.current = onClose;

  useEffect(() => {
    const previous = document.activeElement as HTMLElement | null;
    const dialog = ref.current;
    const focusable = () =>
      Array.from(
        dialog?.querySelectorAll<HTMLElement>(
          'input:not(:disabled), select:not(:disabled), textarea:not(:disabled), button:not(:disabled), summary, [href], [tabindex]:not([tabindex="-1"])',
        ) || [],
      ).filter((el) => el.offsetParent !== null);

    const targets = focusable();
    const preferred = dialog?.querySelector<HTMLElement>('[data-autofocus="true"]');
    (preferred || targets[0])?.focus();

    const onKeyDown = (event: KeyboardEvent) => {
      const dialogs = Array.from(document.querySelectorAll<HTMLElement>('[role="dialog"]'));
      if (dialogs.length && dialogs[dialogs.length - 1] !== dialog) return;

      if (event.key === 'Escape') {
        event.preventDefault();
        event.stopPropagation();
        closeRef.current();
        return;
      }
      if (event.key !== 'Tab') return;
      const items = focusable();
      if (!items.length) return;
      const first = items[0];
      const last = items[items.length - 1];
      if (event.shiftKey && document.activeElement === first) {
        event.preventDefault();
        last.focus();
      } else if (!event.shiftKey && document.activeElement === last) {
        event.preventDefault();
        first.focus();
      }
    };

    document.addEventListener('keydown', onKeyDown);
    return () => {
      document.removeEventListener('keydown', onKeyDown);
      previous?.focus();
    };
  }, [ref]);
}

export function Modal({
  title,
  eyebrow,
  onClose,
  children,
  className = '',
}: {
  title: string;
  eyebrow?: string;
  onClose: () => void;
  children: ReactNode;
  className?: string;
}) {
  const ref = useRef<HTMLDivElement>(null);
  useDialogFocusAndEscape(ref, onClose);

  return (
    <div
      className="overlay"
      onMouseDown={(event) => {
        if (event.target === event.currentTarget) onClose();
      }}
    >
      <div
        ref={ref}
        className={`modal ${className}`}
        role="dialog"
        aria-modal="true"
        aria-labelledby="modal-title"
      >
        <div className="modal-head">
          <div className="modal-head-text">
            {eyebrow && <span className="eyebrow">{eyebrow}</span>}
            <h2 id="modal-title">{title}</h2>
          </div>
          <button className="icon-button ghost" onClick={onClose} aria-label="关闭对话框">
            <X size={18} />
          </button>
        </div>
        {children}
      </div>
    </div>
  );
}

export function Drawer({
  title,
  eyebrow,
  headerActions,
  onClose,
  children,
}: {
  title: string;
  eyebrow?: ReactNode;
  headerActions?: ReactNode;
  onClose: () => void;
  children: ReactNode;
}) {
  const ref = useRef<HTMLDivElement>(null);
  useDialogFocusAndEscape(ref, onClose);

  return (
    <div
      className="drawer-backdrop"
      onMouseDown={(event) => {
        if (event.target === event.currentTarget) onClose();
      }}
    >
      <aside
        ref={ref}
        className="drawer"
        role="dialog"
        aria-modal="true"
        aria-label={title}
      >
        <header className="drawer-head">
          <div className="drawer-eyebrow-row">
            <div className="drawer-eyebrow">{eyebrow}</div>
            <div className="drawer-head-tools">
              {headerActions}
              <button className="icon-button ghost" onClick={onClose} aria-label="关闭任务面板" title="关闭 (Esc)">
                <X size={17} />
              </button>
            </div>
          </div>
          <h2 className="drawer-title">{title}</h2>
        </header>
        <div className="drawer-body">{children}</div>
      </aside>
    </div>
  );
}

export function ToastViewport() {
  const toasts = useBoard((s) => s.toasts);
  if (!toasts.length) return null;
  return (
    <div className="toast-viewport" role="status" aria-live="polite">
      {toasts.map((t) => (
        <div key={t.id} className={`toast toast-${t.tone}`}>
          {t.tone === 'success' ? (
            <CheckCircle2 size={15} />
          ) : t.tone === 'error' ? (
            <AlertTriangle size={15} />
          ) : (
            <Info size={15} />
          )}
          <span>{t.text}</span>
          <button
            className="icon-button ghost xs"
            aria-label="关闭提示"
            onClick={() => dismissToast(t.id)}
          >
            <X size={13} />
          </button>
        </div>
      ))}
    </div>
  );
}
