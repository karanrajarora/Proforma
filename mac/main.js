const { app, BrowserWindow, Menu, shell, nativeTheme, dialog, net } = require('electron');
const path = require('path');
const fs = require('fs');
const crypto = require('crypto');

nativeTheme.themeSource = 'dark';
if (!app.requestSingleInstanceLock()) app.quit();

/* ───────────── in-app updates ─────────────
   The app's screens (one HTML file) update by themselves from GitHub Pages.
   No new DMG is needed for screen changes. Invoices are kept on this Mac and are never touched. */
const UPDATE_BASE = process.env.PROFORMA_UPDATE_BASE || 'https://karanrajarora.github.io/Proforma/mac-ui/';
const TEST = process.env.PROFORMA_UPDATE_TEST === '1';
const BUNDLED = path.join(__dirname, 'app');
const UI_DIR = path.join(app.getPath('userData'), 'ui');
const readVer = dir => { try { return JSON.parse(fs.readFileSync(path.join(dir, 'version.json'), 'utf8')).v | 0; } catch { return 0; } };
function currentUI() {
  const b = readVer(BUNDLED), u = readVer(UI_DIR);
  if (u > b && fs.existsSync(path.join(UI_DIR, 'index.html'))) return { file: path.join(UI_DIR, 'index.html'), v: u, updated: true };
  return { file: path.join(BUNDLED, 'index.html'), v: b, updated: false };
}
const log = (...a) => { if (TEST) console.log('[update]', ...a); };

let win, checking = false, readyV = 0;
function createWindow() {
  win = new BrowserWindow({
    width: 1280, height: 820, minWidth: 900, minHeight: 600,
    backgroundColor: '#1c1c1e',
    title: 'Proforma Invoices',
    show: false,
    webPreferences: { contextIsolation: true, sandbox: true, spellcheck: false }
  });
  win.once('ready-to-show', () => win.show());
  const ui = currentUI();
  log('loading', ui.updated ? 'downloaded' : 'built-in', 'v' + ui.v);
  win.loadFile(ui.file);
  // If a downloaded version ever fails to open, fall back to the built-in one.
  win.webContents.on('did-fail-load', (_e, code, _d, url, isMainFrame) => {
    if (!isMainFrame || code === -3) return;   // only the page itself, not something inside it
    let u = url || ''; try { u = decodeURIComponent(u); } catch {}
    if (u.includes(UI_DIR)) { log('fallback to built-in'); win.loadFile(path.join(BUNDLED, 'index.html')); }
  });
  // Links open in the normal browser, never inside the app window.
  win.webContents.setWindowOpenHandler(({ url }) => { if (/^https?:/.test(url)) shell.openExternal(url); return { action: 'deny' }; });
  win.webContents.on('will-navigate', (e, url) => { if (!url.startsWith('file:')) { e.preventDefault(); if (/^https?:/.test(url)) shell.openExternal(url); } });
  // Exports (PDF / PNG / JPG / backup) ask where to save, like any Mac app.
  win.webContents.session.on('will-download', (_e, item) => {
    item.setSaveDialogOptions({ defaultPath: path.join(app.getPath('downloads'), item.getFilename()) });
  });
}

async function getText(url) {
  const r = await net.fetch(url + (url.includes('?') ? '&' : '?') + 't=' + Date.now(), { cache: 'no-store' });
  if (!r.ok) throw new Error('HTTP ' + r.status);
  return r.text();
}

async function restartIntoUpdate() {
  // save anything being typed, then open the new screens
  try { await win.webContents.executeJavaScript("typeof flush === 'function' && flush(); typeof persist === 'function' && persist(); true"); } catch {}
  win.loadFile(currentUI().file);
}

async function checkForUpdate(manual) {
  if (checking) return; checking = true;
  try {
    const have = Math.max(currentUI().v, readyV);
    const meta = JSON.parse(await getText(UPDATE_BASE + 'version.json'));
    log('online v' + meta.v, 'have v' + have);
    if (!(meta.v > have)) {
      if (manual) dialog.showMessageBox(win, { type: 'info', message: 'Proforma Invoices is up to date.', detail: `Version ${currentUI().v}.`, buttons: ['OK'] });
      return;
    }
    const html = await getText(UPDATE_BASE + 'index.html');
    const sum = crypto.createHash('sha256').update(html, 'utf8').digest('hex');
    if (sum !== meta.sha256 || html.length < 50000 || !/<html/i.test(html)) throw new Error('download incomplete');
    fs.mkdirSync(UI_DIR, { recursive: true });
    fs.writeFileSync(path.join(UI_DIR, 'index.tmp'), html, 'utf8');
    fs.renameSync(path.join(UI_DIR, 'index.tmp'), path.join(UI_DIR, 'index.html'));
    fs.writeFileSync(path.join(UI_DIR, 'version.json'), JSON.stringify({ v: meta.v, sha256: sum }), 'utf8');
    readyV = meta.v; log('downloaded v' + meta.v);
    if (TEST) { await restartIntoUpdate(); log('restarted into v' + meta.v); return; }
    const { response } = await dialog.showMessageBox(win, {
      type: 'info', buttons: ['Restart now', 'Later'], defaultId: 0, cancelId: 1,
      message: 'A new version of Proforma Invoices is ready.',
      detail: (meta.notes ? meta.notes + '\n\n' : '') + 'Your invoices stay as they are. If you choose Later, it opens next time you start the app.'
    });
    if (response === 0) restartIntoUpdate();
  } catch (e) {
    log('check failed:', e.message);
    if (manual) dialog.showMessageBox(win, { type: 'warning', message: 'Could not check for updates.', detail: 'Check the internet connection and try again.', buttons: ['OK'] });
  } finally { checking = false; }
}

function buildMenu() {
  const t = [
    { label: app.name, submenu: [{ role: 'about' }, { label: 'Check for Updates…', click: () => checkForUpdate(true) }, { type: 'separator' }, { role: 'hide' }, { role: 'hideOthers' }, { role: 'unhide' }, { type: 'separator' }, { role: 'quit' }] },
    { label: 'Edit', submenu: [{ role: 'undo' }, { role: 'redo' }, { type: 'separator' }, { role: 'cut' }, { role: 'copy' }, { role: 'paste' }, { role: 'selectAll' }] },
    { label: 'View', submenu: [{ role: 'resetZoom' }, { role: 'zoomIn' }, { role: 'zoomOut' }, { type: 'separator' }, { role: 'togglefullscreen' }] },
    { label: 'Window', submenu: [{ role: 'minimize' }, { role: 'zoom' }, { role: 'close' }] }
  ];
  Menu.setApplicationMenu(Menu.buildFromTemplate(t));
}

app.whenReady().then(() => {
  app.setAboutPanelOptions({ applicationName: 'Proforma Invoices', applicationVersion: 'Version ' + currentUI().v, version: '' });
  buildMenu(); createWindow();
  // look for a new version shortly after opening, then every 6 hours while the app is open
  setTimeout(() => checkForUpdate(false), TEST ? 1500 : 8000);
  setInterval(() => checkForUpdate(false), 6 * 3600e3);
  app.on('activate', () => { if (BrowserWindow.getAllWindows().length === 0) createWindow(); });
});
app.on('second-instance', () => { if (win) { if (win.isMinimized()) win.restore(); win.focus(); } });
app.on('window-all-closed', () => app.quit());
