export interface DesktopBridge {
  isDesktop: true;
  platform: string;
  setWindowMode?: (mode: 'login' | 'workspace') => Promise<void>;
  minimizeToTray?: () => Promise<boolean>;
  onTrayLogout?: (callback: () => void) => () => void;
  onOpenTask: (callback: (id: string) => void) => () => void;
  openMain: (taskId?: string) => Promise<void>;
  showMini: () => Promise<boolean>;
  hideMini: () => Promise<boolean>;
  toggleMini: () => Promise<boolean>;
  isMiniPinned?: () => Promise<boolean>;
  toggleMiniPin: () => Promise<boolean>;
  syncWorkspace: () => Promise<void>;
  onWorkspaceRefresh: (callback: () => void) => () => void;
  onMiniVisibility: (callback: (visible: boolean) => void) => () => void;
}

export type NavPage = 'task' | 'mine' | 'plan' | 'log';
export type TaskLayout = 'list' | 'kanban';
export type VisualStage = 'waiting' | 'todo' | 'doing' | 'review' | 'done';

declare global {
  interface Window {
    qsDesktop?: DesktopBridge;
  }
}
