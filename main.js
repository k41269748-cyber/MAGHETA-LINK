const { app, BrowserWindow, ipcMain } = require('electron');
const path = require('path');
const dns = require('dns').promises;

function createWindow() {
  const win = new BrowserWindow({
    width: 1600,
    height: 1000,
    minWidth: 1050,
    minHeight: 700,
    backgroundColor: '#090a12',
    title: 'MAGHETA LINK 3.0',
    webPreferences: {
      preload: path.join(__dirname, 'preload.js'),
      contextIsolation: true,
      nodeIntegration: false,
      sandbox: true
    }
  });

  win.loadFile(path.join(__dirname, 'app', 'index.html'));
}

ipcMain.handle('osint:resolve', async (_event, input) => {
  const host = String(input || '')
    .trim()
    .replace(/^https?:\/\//i, '')
    .split('/')[0];

  if (!host || host.length > 253 ||
      !/^[a-z0-9.-]+$/i.test(host)) {
    throw new Error('Некорректный домен или IP');
  }

  const result = {
    query: host,
    records: [],
    certificates: [],
    sources: [],
    errors: []
  };

  const tasks = [
    ['A', () => dns.resolve4(host)],
    ['AAAA', () => dns.resolve6(host)],
    ['MX', () => dns.resolveMx(host)],
    ['NS', () => dns.resolveNs(host)],
    ['TXT', () => dns.resolveTxt(host)],
    ['CNAME', () => dns.resolveCname(host)]
  ];

  for (const [type, fn] of tasks) {
    try {
      const values = await fn();

      for (const value of values) {
        result.records.push({
          type,
          value: typeof value === 'object'
            ? JSON.stringify(value)
            : String(value)
        });
      }
    } catch (error) {
      result.errors.push(type + ': ' + error.message);
    }
  }

  const isDomain =
    /^[a-z0-9.-]+\.[a-z]{2,}$/i.test(host) &&
    !/^\d{1,3}(\.\d{1,3}){3}$/.test(host);

  if (isDomain) {
    const safeFetch = async url => {
      const controller = new AbortController();
      const timer = setTimeout(
        () => controller.abort(),
        12000
      );

      try {
        const response = await fetch(url, {
          signal: controller.signal,
          headers: {
            'User-Agent': 'MAGHETA-LINK/3.0'
          }
        });

        if (!response.ok) {
          throw new Error('HTTP ' + response.status);
        }

        return await response.json();
      } finally {
        clearTimeout(timer);
      }
    };

    try {
      const url =
        'https://rdap.org/domain/' +
        encodeURIComponent(host);

      const data = await safeFetch(url);

      result.rdap = {
        name: data.ldhName || host,
        status: data.status || [],
        nameservers: (data.nameservers || [])
          .map(item => item.ldhName)
          .filter(Boolean),
        events: (data.events || []).map(item => ({
          action: item.eventAction,
          date: item.eventDate
        }))
      };

      result.sources.push(url);
    } catch (error) {
      result.errors.push('RDAP: ' + error.message);
    }

    try {
      const url =
        'https://crt.sh/?q=%25.' +
        encodeURIComponent(host) +
        '&output=json';

      const data = await safeFetch(url);
      const seen = new Set();

      for (const item of Array.isArray(data) ? data : []) {
        for (const name of String(item.name_value || '').split('\n')) {
          const clean = name.trim().replace(/^\*\./, '').toLowerCase();

          if (
            clean.endsWith('.' + host.toLowerCase()) &&
            !seen.has(clean)
          ) {
            seen.add(clean);
            result.certificates.push(clean);
          }
        }

        if (result.certificates.length >= 150) break;
      }

      result.sources.push(url);
    } catch (error) {
      result.errors.push('Сертификаты: ' + error.message);
    }
  }

  return result;
});

app.whenReady().then(createWindow);

app.on('window-all-closed', () => {
  if (process.platform !== 'darwin') app.quit();
});

app.on('activate', () => {
  if (BrowserWindow.getAllWindows().length === 0) {
    createWindow();
  }
});
