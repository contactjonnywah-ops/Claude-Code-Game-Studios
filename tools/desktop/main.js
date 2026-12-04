/* PROTOTYPE - NOT FOR PRODUCTION */
// Desktop shell for KILL SHOW LIVE: opens the game full screen. F11 toggles full screen, Alt+F4 quits.
const { app, BrowserWindow } = require('electron');
const path = require('path');
app.commandLine.appendSwitch('autoplay-policy', 'no-user-gesture-required'); // music can start without a click first
app.whenReady().then(() => {
  const win = new BrowserWindow({ fullscreen: true, autoHideMenuBar: true, backgroundColor: '#000000', title: 'KILL SHOW LIVE', webPreferences: { contextIsolation: true, sandbox: true } });
  win.setMenu(null);
  win.loadFile(path.join(__dirname, 'game', 'index.html'));
  win.webContents.on('before-input-event', (e, i) => { if (i.type === 'keyDown' && i.key === 'F11') { win.setFullScreen(!win.isFullScreen()); e.preventDefault(); } });
});
app.on('window-all-closed', () => app.quit());
