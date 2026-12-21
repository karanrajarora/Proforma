const { app, BrowserWindow, Menu, nativeTheme, shell, session } = require('electron');
const path = require('path');

nativeTheme.themeSource = 'dark';
if (!app.requestSingleInstanceLock()) app.quit();

let win;
function createWindow() {
  // A normal Mac title bar: the page starts below it, so no button sits under the strip that drags the window.
  win = new BrowserWindow({
    width: 1240, height: 860, minWidth: 420, minHeight: 560,
    backgroundColor: '#1c1d1e', title: 'Stock Register', titleBarStyle: 'default', show: false,
    webPreferences: { contextIsolation: true, sandbox: true, nodeIntegration: false, spellcheck: false }
  });
  win.once('ready-to-show', () => win.show());
  win.on('closed', () => { win = null; });
  win.webContents.on('did-change-theme-color', (_e, c) => { if (c) nativeTheme.themeSource = parseInt(c.slice(1, 3), 16) > 128 ? 'light' : 'dark'; });
  win.webContents.setWindowOpenHandler(({ url }) => { if (/^https?:/.test(url)) shell.openExternal(url); return { action: 'deny' }; });
  win.webContents.on('will-navigate', e => e.preventDefault());
  win.loadFile(path.join(__dirname, 'app', 'index.html'));
}

// Menu items press the same button as in the window.
const press = sel => () => {
  if (!win) return createWindow();
  win.show();
  win.webContents.executeJavaScript(`(()=>{const d=document.querySelector('dialog[open]');if(d)d.close();const b=document.querySelector(${JSON.stringify(sel)});if(b){b.click();return true}return false})()`, true).catch(() => {});
};
function buildMenu() {
  Menu.setApplicationMenu(Menu.buildFromTemplate([
    { label: app.name, submenu: [{ role: 'about' }, { type: 'separator' }, { label: 'Settings…', accelerator: 'CmdOrCtrl+,', click: press('nav [data-set]') }, { type: 'separator' }, { role: 'hide' }, { role: 'hideOthers' }, { role: 'unhide' }, { type: 'separator' }, { role: 'quit' }] },
    { label: 'File', submenu: [{ label: 'Upload Page…', accelerator: 'CmdOrCtrl+O', click: press('.up button') }, { label: 'Share Image…', accelerator: 'CmdOrCtrl+Shift+S', click: press('[data-img]') }, { type: 'separator' }, { role: 'close' }] },
    { role: 'editMenu' },
    { label: 'View', submenu: [{ label: 'Stock', accelerator: 'CmdOrCtrl+1', click: press('nav [data-v=stock]') }, { label: 'Calendar', accelerator: 'CmdOrCtrl+2', click: press('nav [data-v=cal]') }, { label: 'Insights', accelerator: 'CmdOrCtrl+3', click: press('nav [data-v=avg]') }, { type: 'separator' }, { label: 'Show or Hide Side Menu', accelerator: 'CmdOrCtrl+B', click: press('[data-fold]') }, { type: 'separator' }, { role: 'resetZoom' }, { role: 'zoomIn' }, { role: 'zoomOut' }, { role: 'togglefullscreen' }] },
    { role: 'windowMenu' }
  ]));
}

app.whenReady().then(() => {
  // Nothing leaves this Mac: the app has no online part, so all web requests are refused.
  session.defaultSession.webRequest.onBeforeRequest({ urls: ['http://*/*', 'https://*/*', 'ws://*/*', 'wss://*/*'] }, (_d, cb) => cb({ cancel: true }));
  session.defaultSession.on('will-download', (_e, item) => item.setSaveDialogOptions({ defaultPath: path.join(app.getPath('downloads'), item.getFilename()) }));
  buildMenu(); createWindow();
  app.on('activate', () => { if (!win) createWindow(); });
});
app.on('second-instance', () => { if (win) { if (win.isMinimized()) win.restore(); win.focus(); } });
app.on('window-all-closed', () => app.quit());
