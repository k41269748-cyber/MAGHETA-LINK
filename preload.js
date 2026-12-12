const { contextBridge, ipcRenderer } = require('electron');

contextBridge.exposeInMainWorld('magheta', {
  analyzeDomain: (value) =>
    ipcRenderer.invoke('osint:resolve', value)
});
