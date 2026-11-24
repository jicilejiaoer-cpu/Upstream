import {
  app,
  BrowserWindow,
  globalShortcut,
  ipcMain,
  Menu,
  nativeImage,
  screen,
  Tray,
} from 'electron';
import path from 'node:path';
import zlib from 'node:zlib';

let mainWindow: BrowserWindow | null = null;
let miniWindow: BrowserWindow | null = null;
let tray: Tray | null = null;
let miniPinned = true;
let isQuitting = false;
let windowMode: 'login' | 'workspace' = 'login';
let initialShown = false;

const bootId = String(Date.now());
const devServerUrl = process.env.VITE_DEV_SERVER_URL;

function crc32(buf: Buffer): number {
  let c = 0xffffffff;
  for (let i = 0; i < buf.length; i++) {
    c ^= buf[i];
    for (let k = 0; k < 8; k++) {
      c = (c >>> 1) ^ (c & 1 ? 0xedb88320 : 0);
    }
  }
  return (c ^ 0xffffffff) >>> 0;
}

function pngChunk(type: string, data: Buffer): Buffer {
  const typeBuf = Buffer.from(type, 'ascii');
  const lenBuf = Buffer.alloc(4);
  lenBuf.writeUInt32BE(data.length, 0);
  const crcBuf = Buffer.alloc(4);
  crcBuf.writeUInt32BE(crc32(Buffer.concat([typeBuf, data])), 0);
  return Buffer.concat([lenBuf, typeBuf, data, crcBuf]);
}

function renderTrayPng(size: number, template: boolean): Buffer {
  const stride = size * 4 + 1;
  const raw = Buffer.alloc(stride * size);
  const clamp01 = (v: number) => Math.max(0, Math.min(1, v));
  const aa = 1.4 / size;

  for (let y = 0; y < size; y++) {
    const rowStart = y * stride;
    raw[rowStart] = 0; // filter: None
    const v = (y + 0.5) / size;

    for (let x = 0; x < size; x++) {
      const u = (x + 0.5) / size;
      const idx = rowStart + 1 + x * 4;

      // Isometric two-layer glyph (matches Layers2 brand icon)
      const dTop = Math.abs(u - 0.5) / 0.34 + Math.abs(v - 0.39) / 0.21;
      const topFill = clamp01((1.0 - dTop) / aa);

      const dBot = Math.abs(u - 0.5) / 0.35 + Math.abs(v - 0.59) / 0.21;
      const botOuter = clamp01((1.02 - dBot) / aa);
      const botInner = clamp01((dBot - 0.68) / aa);
      const botMask = v > 0.45 ? botOuter * botInner : 0;

      const glyph = clamp01(Math.max(topFill, botMask));

      if (template) {
        raw[idx] = 0;
        raw[idx + 1] = 0;
        raw[idx + 2] = 0;
        raw[idx + 3] = Math.round(glyph * 235);
      } else {
        // Rounded square pine badge (#18634b) + white glyph for Windows/Linux tray
        const dx = Math.max(0, Math.abs(u - 0.5) - 0.24);
        const dy = Math.max(0, Math.abs(v - 0.5) - 0.24);
        const dist = Math.hypot(dx, dy);
        const bg = clamp01((0.2 - dist) / aa);

        const r = Math.round(24 + (255 - 24) * glyph);
        const g = Math.round(99 + (255 - 99) * glyph);
        const b = Math.round(75 + (255 - 75) * glyph);
        raw[idx] = r;
        raw[idx + 1] = g;
        raw[idx + 2] = b;
        raw[idx + 3] = Math.round(bg * 255);
      }
    }
  }

  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(size, 0);
  ihdr.writeUInt32BE(size, 4);
  ihdr[8] = 8; // 8-bit
  ihdr[9] = 6; // RGBA
  ihdr[10] = 0;
  ihdr[11] = 0;
  ihdr[12] = 0;

  return Buffer.concat([
    Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
    pngChunk('IHDR', ihdr),
    pngChunk('IDAT', zlib.deflateSync(raw)),
    pngChunk('IEND', Buffer.alloc(0)),
  ]);
}

function createTrayImage() {
  const isMac = process.platform === 'darwin';
  const img = nativeImage.createEmpty();
  img.addRepresentation({
    scaleFactor: 1.0,
    width: 16,
    height: 16,
    buffer: renderTrayPng(16, isMac),
  });
  img.addRepresentation({
    scaleFactor: 2.0,
    width: 32,
    height: 32,
    buffer: renderTrayPng(32, isMac),
  });
  if (isMac) img.setTemplateImage(true);
  return img;
}

function loadRenderer(window: BrowserWindow, kind: 'main' | 'mini') {
  if (devServerUrl) {
    void window.loadURL(`${devServerUrl}/?window=${kind}&boot=${bootId}`);
  } else {
    void window.loadFile(path.join(__dirname, '../dist/index.html'), {
      query: { window: kind, boot: bootId },
    });
  }
}

function rendererOptions() {
  return {
    preload: path.join(__dirname, 'preload.js'),
    contextIsolation: true,
    nodeIntegration: false,
    sandbox: true,
  };
}

function notifyMiniVisibility(visible: boolean) {
  mainWindow?.webContents.send('mini:visibility', visible);
}

function rebuildTrayMenu() {
  if (!tray) return;
  const isMainVisible = Boolean(mainWindow?.isVisible() && !mainWindow?.isMinimized());
  const isMiniVisible = Boolean(miniWindow?.isVisible());

  const menu =
    windowMode === 'workspace'
      ? Menu.buildFromTemplate([
          { label: '上游协作台 · 运行中', enabled: false },
          { type: 'separator' },
          {
            label: isMainVisible ? '聚焦主工作台' : '恢复显示主工作台',
            click: () => restoreMainWindow(),
          },
          {
            label: '最小化主窗口到托盘',
            enabled: isMainVisible,
            click: () => hideMainToTray(),
          },
          { type: 'separator' },
          {
            label: isMiniVisible ? '隐藏随手小窗' : '显示随手小窗',
            accelerator: 'CommandOrControl+Shift+Space',
            click: () => {
              if (miniWindow?.isVisible()) hideMini();
              else showMini();
            },
          },
          {
            label: '随手小窗保持置顶',
            type: 'checkbox',
            checked: miniPinned,
            click: (item) => {
              miniPinned = item.checked;
              miniWindow?.setAlwaysOnTop(miniPinned);
              rebuildTrayMenu();
            },
          },
          { type: 'separator' },
          {
            label: '退出当前账号',
            click: () => {
              restoreMainWindow();
              mainWindow?.webContents.send('auth:logout');
            },
          },
          {
            label: '退出上游协作台',
            click: () => {
              isQuitting = true;
              app.quit();
            },
          },
        ])
      : Menu.buildFromTemplate([
          { label: '上游协作台 · 待登录', enabled: false },
          { type: 'separator' },
          {
            label: '打开登录窗口',
            click: () => restoreMainWindow(),
          },
          { type: 'separator' },
          {
            label: '退出上游协作台',
            click: () => {
              isQuitting = true;
              app.quit();
            },
          },
        ]);

  tray.setContextMenu(menu);
}

function setupTray() {
  if (tray) return;
  tray = new Tray(createTrayImage());
  tray.setToolTip('上游协作台');
  if (process.platform !== 'darwin') {
    tray.on('click', () => restoreMainWindow());
    tray.on('double-click', () => restoreMainWindow());
  }
  rebuildTrayMenu();
}

function hideMainToTray() {
  if (!mainWindow) return false;
  if (process.platform === 'win32') {
    mainWindow.setSkipTaskbar(true);
  }
  mainWindow.hide();
  rebuildTrayMenu();
  return true;
}

function restoreMainWindow() {
  if (!mainWindow) {
    createMainWindow();
    return;
  }
  if (process.platform === 'win32') {
    mainWindow.setSkipTaskbar(false);
  }
  if (mainWindow.isMinimized()) mainWindow.restore();
  mainWindow.show();
  mainWindow.focus();
  rebuildTrayMenu();
}

function applyWindowMode(mode: 'login' | 'workspace') {
  const prevMode = windowMode;
  windowMode = mode;
  if (!mainWindow) return;

  if (process.platform === 'win32') {
    mainWindow.setSkipTaskbar(false);
  }

  if (mode === 'login') {
    hideMini();
    if (mainWindow.isFullScreen()) mainWindow.setFullScreen(false);
    if (mainWindow.isMaximized()) mainWindow.unmaximize();
    mainWindow.setResizable(false);
    mainWindow.setMaximizable(false);
    mainWindow.setMinimumSize(420, 540);
    mainWindow.setSize(440, 575);
    mainWindow.center();
    mainWindow.setTitle('登录 · 上游协作台');
    mainWindow.show();
    mainWindow.focus();
    initialShown = true;
    rebuildTrayMenu();
    return;
  }

  // Workspace mode
  mainWindow.setResizable(true);
  mainWindow.setMaximizable(true);
  mainWindow.setMinimumSize(620, 480);
  if (!initialShown || prevMode === 'login') {
    mainWindow.setSize(1280, 860);
    mainWindow.center();
    mainWindow.maximize();
  }
  mainWindow.setTitle('上游协作台');
  mainWindow.show();
  mainWindow.focus();
  initialShown = true;
  showMini();
  rebuildTrayMenu();
}

function createMainWindow() {
  mainWindow = new BrowserWindow({
    width: 440,
    height: 575,
    minWidth: 420,
    minHeight: 540,
    resizable: false,
    maximizable: false,
    center: true,
    show: false,
    autoHideMenuBar: true,
    title: '登录 · 上游协作台',
    backgroundColor: '#f6f7f9',
    webPreferences: rendererOptions(),
  });

  loadRenderer(mainWindow, 'main');

  // Fallback show in case renderer takes longer to report auth mode
  mainWindow.once('ready-to-show', () => {
    setTimeout(() => {
      if (!initialShown && mainWindow) {
        applyWindowMode(windowMode);
      }
    }, 450);
  });

  mainWindow.on('close', (event) => {
    if (!isQuitting) {
      event.preventDefault();
      hideMainToTray();
    }
  });

  mainWindow.on('show', rebuildTrayMenu);
  mainWindow.on('hide', rebuildTrayMenu);

  mainWindow.on('closed', () => {
    mainWindow = null;
    if (isQuitting) {
      miniWindow?.close();
    }
  });

  mainWindow.webContents.setWindowOpenHandler(() => ({ action: 'deny' }));
}

function createMiniWindow() {
  const workArea = screen.getPrimaryDisplay().workArea;
  const width = 380;
  const height = 460;
  miniWindow = new BrowserWindow({
    width,
    height,
    minWidth: 330,
    minHeight: 300,
    x: workArea.x + workArea.width - width - 24,
    y: workArea.y + workArea.height - height - 24,
    frame: false,
    transparent: false,
    resizable: true,
    maximizable: false,
    minimizable: false,
    skipTaskbar: true,
    alwaysOnTop: miniPinned,
    show: false,
    backgroundColor: '#ffffff',
    webPreferences: rendererOptions(),
  });
  if (process.platform === 'darwin') {
    miniWindow.setVisibleOnAllWorkspaces(true, { visibleOnFullScreen: true });
  }
  loadRenderer(miniWindow, 'mini');
  miniWindow.once('ready-to-show', () => {
    if (windowMode === 'workspace') {
      miniWindow?.showInactive();
      notifyMiniVisibility(true);
      rebuildTrayMenu();
    }
  });
  miniWindow.on('show', rebuildTrayMenu);
  miniWindow.on('hide', rebuildTrayMenu);
  miniWindow.on('closed', () => {
    miniWindow = null;
  });
  miniWindow.webContents.setWindowOpenHandler(() => ({ action: 'deny' }));
}

function showMini() {
  if (windowMode !== 'workspace') return false;
  if (!miniWindow) createMiniWindow();
  else {
    miniWindow.showInactive();
    notifyMiniVisibility(true);
    rebuildTrayMenu();
  }
  return true;
}

function hideMini() {
  miniWindow?.hide();
  notifyMiniVisibility(false);
  rebuildTrayMenu();
  return false;
}

app.on('before-quit', () => {
  isQuitting = true;
});

app.whenReady().then(() => {
  setupTray();
  createMainWindow();

  ipcMain.handle('app:window-mode', (_event, mode: 'login' | 'workspace') => {
    applyWindowMode(mode === 'workspace' ? 'workspace' : 'login');
  });

  ipcMain.handle('main:minimize-to-tray', () => hideMainToTray());

  ipcMain.handle('main:open', (_event, id?: string) => {
    if (!mainWindow) createMainWindow();
    if (id && mainWindow) {
      const target = mainWindow;
      const send = () => target.webContents.send('task:open', id);
      if (target.webContents.isLoading()) target.webContents.once('did-finish-load', send);
      else send();
    }
    restoreMainWindow();
    if (windowMode === 'workspace') {
      mainWindow?.maximize();
    }
  });

  ipcMain.handle('mini:show', showMini);
  ipcMain.handle('mini:hide', hideMini);
  ipcMain.handle('mini:toggle', () => (miniWindow?.isVisible() ? hideMini() : showMini()));
  ipcMain.handle('mini:is-pinned', () => miniPinned);
  ipcMain.handle('mini:toggle-pin', () => {
    miniPinned = !miniPinned;
    miniWindow?.setAlwaysOnTop(miniPinned);
    rebuildTrayMenu();
    return miniPinned;
  });

  ipcMain.handle('workspace:sync', (event) => {
    for (const window of BrowserWindow.getAllWindows()) {
      if (window.webContents.id !== event.sender.id) window.webContents.send('workspace:refresh');
    }
  });

  globalShortcut.register('CommandOrControl+Shift+Space', () => {
    if (windowMode !== 'workspace') {
      restoreMainWindow();
      return;
    }
    if (miniWindow?.isVisible()) hideMini();
    else showMini();
  });

  app.on('activate', () => {
    restoreMainWindow();
  });
});

app.on('will-quit', () => {
  globalShortcut.unregisterAll();
  tray?.destroy();
  tray = null;
});

app.on('window-all-closed', () => {
  if (isQuitting && process.platform !== 'darwin') {
    app.quit();
  }
});
