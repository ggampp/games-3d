// Programa de Windows: uma janela com o jogo, que vem inteiro dentro dela. Não usa internet.
const { app, BrowserWindow, ipcMain, protocol, session, Menu } = require('electron');
const fs = require('node:fs');
const path = require('node:path');

const JOGO = app.isPackaged ? path.join(__dirname, 'jogo') : path.join(__dirname, '..', 'dist');
const TIPOS = { html: 'text/html; charset=utf-8', js: 'text/javascript', css: 'text/css', json: 'application/json', webmanifest: 'application/manifest+json', glb: 'model/gltf-binary', mp3: 'audio/mpeg', webp: 'image/webp', jpg: 'image/jpeg', png: 'image/png', svg: 'image/svg+xml', woff2: 'font/woff2', woff: 'font/woff' };
const CASA = 'jogo://serra/';

// Pasta de salvos própria para os testes: --salvos=caminho
const salvos = app.commandLine.getSwitchValue('salvos');
if (salvos) app.setPath('userData', path.resolve(salvos));
app.commandLine.appendSwitch('force_high_performance_gpu');
app.commandLine.appendSwitch('autoplay-policy', 'no-user-gesture-required');
protocol.registerSchemesAsPrivileged([{ scheme: 'jogo', privileges: { standard: true, secure: true, supportFetchAPI: true, stream: true } }]);

let janela = null;

/** Entrega um arquivo do jogo; a música pede pedaços, por isso o Range. */
async function arquivo(pedido) {
  const nada = new Response('', { status: 404 });
  const url = new URL(pedido.url);
  if (url.host !== 'serra') return nada;
  const alvo = path.normalize(path.join(JOGO, decodeURIComponent(url.pathname === '/' ? '/index.html' : url.pathname)));
  if (!alvo.startsWith(JOGO + path.sep)) return nada;
  let dados;
  try {
    dados = await fs.promises.readFile(alvo);
  } catch {
    return nada;
  }
  const cab = { 'Content-Type': TIPOS[path.extname(alvo).slice(1).toLowerCase()] ?? 'application/octet-stream', 'Accept-Ranges': 'bytes', 'Cache-Control': 'no-cache' };
  const r = /^bytes=(\d*)-(\d*)$/.exec(pedido.headers.get('range') ?? '');
  if (r && (r[1] || r[2])) {
    const de = r[1] ? Number(r[1]) : Math.max(0, dados.length - Number(r[2]));
    const ate = r[1] && r[2] ? Math.min(Number(r[2]), dados.length - 1) : dados.length - 1;
    if (de > ate) return new Response('', { status: 416, headers: { 'Content-Range': `bytes */${dados.length}` } });
    return new Response(dados.subarray(de, ate + 1), { status: 206, headers: { ...cab, 'Content-Range': `bytes ${de}-${ate}/${dados.length}`, 'Content-Length': String(ate - de + 1) } });
  }
  return new Response(dados, { headers: { ...cab, 'Content-Length': String(dados.length) } });
}

function abre() {
  const teste = app.commandLine.hasSwitch('janela');
  janela = new BrowserWindow({
    width: 1440, height: 810, minWidth: 800, minHeight: 500, show: false, fullscreen: !teste, autoHideMenuBar: true, backgroundColor: '#1a120c', title: 'Linha da Serra',
    webPreferences: { preload: path.join(__dirname, 'ponte.cjs'), contextIsolation: true, sandbox: true, nodeIntegration: false, spellcheck: false },
  });
  const w = janela.webContents;
  w.setUserAgent(`${w.getUserAgent()} LinhaDaSerra/${app.getVersion()} windows`);
  if (app.commandLine.hasSwitch('mudo')) w.setAudioMuted(true);
  janela.once('ready-to-show', () => janela.show());
  // O programa só mostra o próprio jogo.
  w.setWindowOpenHandler(() => ({ action: 'deny' }));
  w.on('will-navigate', (e, url) => {
    if (!url.startsWith(CASA)) e.preventDefault();
  });
  w.on('before-input-event', (e, t) => {
    if (t.type === 'keyDown' && (t.key === 'F11' || (t.key === 'Enter' && t.alt))) {
      janela.setFullScreen(!janela.isFullScreen());
      e.preventDefault();
    }
  });
  // Fechar pelo X, Alt+F4 ou pelo menu guarda a partida antes; se o jogo não responder, fecha assim mesmo.
  let guardado = false;
  janela.on('close', (e) => {
    if (guardado) return;
    e.preventDefault();
    const fim = () => {
      if (guardado) return;
      guardado = true;
      ipcMain.removeAllListeners('guardado');
      janela?.close();
    };
    ipcMain.once('guardado', fim);
    setTimeout(fim, 3000);
    w.send('guarda');
  });
  janela.on('closed', () => (janela = null));
  w.on('render-process-gone', (_e, d) => {
    if (d.reason !== 'clean-exit') janela?.loadURL(`${CASA}index.html`);
  });
  janela.loadURL(`${CASA}index.html`);
}

if (!app.requestSingleInstanceLock()) app.quit();
else {
  app.on('second-instance', () => {
    if (janela?.isMinimized()) janela.restore();
    janela?.focus();
  });
  app.whenReady().then(() => {
    Menu.setApplicationMenu(null);
    protocol.handle('jogo', arquivo);
    session.defaultSession.setPermissionRequestHandler((_w, _p, responde) => responde(false));
    ipcMain.on('sair', () => janela?.close());
    ipcMain.handle('tela-cheia', (_e, liga) => {
      janela?.setFullScreen(!!liga);
      return !!liga;
    });
    ipcMain.handle('cheia', () => !!janela?.isFullScreen());
    abre();
  });
  app.on('window-all-closed', () => app.quit());
}
