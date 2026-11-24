import { contextBridge, ipcRenderer } from 'electron';

contextBridge.exposeInMainWorld('qsDesktop', {
  isDesktop: true,
  platform: process.platform,
  setWindowMode: (mode: 'login' | 'workspace') => ipcRenderer.invoke('app:window-mode', mode),
  minimizeToTray: () => ipcRenderer.invoke('main:minimize-to-tray'),
  onTrayLogout: (callback: () => void) => {
    const listener = () => callback();
    ipcRenderer.on('auth:logout', listener);
    return () => ipcRenderer.removeListener('auth:logout', listener);
  },
  openMain: (id?: string) => ipcRenderer.invoke('main:open', id),
  onOpenTask: (callback: (id: string) => void) => {
    const listener = (_event: unknown, id: string) => callback(id);
    ipcRenderer.on('task:open', listener);
    return () => ipcRenderer.removeListener('task:open', listener);
  },
  showMini: () => ipcRenderer.invoke('mini:show'),
  hideMini: () => ipcRenderer.invoke('mini:hide'),
  toggleMini: () => ipcRenderer.invoke('mini:toggle'),
  isMiniPinned: () => ipcRenderer.invoke('mini:is-pinned'),
  toggleMiniPin: () => ipcRenderer.invoke('mini:toggle-pin'),
  syncWorkspace: () => ipcRenderer.invoke('workspace:sync'),
  onWorkspaceRefresh: (callback: () => void) => {
    const listener = () => callback();
    ipcRenderer.on('workspace:refresh', listener);
    return () => ipcRenderer.removeListener('workspace:refresh', listener);
  },
  onMiniVisibility: (callback: (visible: boolean) => void) => {
    const listener = (_event: unknown, visible: boolean) => callback(visible);
    ipcRenderer.on('mini:visibility', listener);
    return () => ipcRenderer.removeListener('mini:visibility', listener);
  },
});
