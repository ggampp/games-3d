// O pouco que o jogo pode pedir ao programa: sair, tela cheia e guardar a partida antes de fechar.
const { contextBridge, ipcRenderer } = require('electron');
let guarda = null;
ipcRenderer.on('guarda', async () => {
  try {
    await guarda?.();
  } finally {
    ipcRenderer.send('guardado');
  }
});
contextBridge.exposeInMainWorld('LinhaPC', {
  sair: () => ipcRenderer.send('sair'),
  telaCheia: (liga) => ipcRenderer.invoke('tela-cheia', liga),
  cheia: () => ipcRenderer.invoke('cheia'),
  aoFechar: (f) => {
    guarda = f;
  },
});
