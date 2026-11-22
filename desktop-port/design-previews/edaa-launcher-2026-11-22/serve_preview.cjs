'use strict';
// Local preview only; built-in Node modules, no package installation.
const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');
const root = __dirname;
const mime = { '.html':'text/html; charset=utf-8', '.css':'text/css; charset=utf-8', '.js':'text/javascript; charset=utf-8', '.png':'image/png' };
http.createServer((request,response) => {
  let pathname;
  try { pathname = decodeURIComponent(new URL(request.url,'http://127.0.0.1').pathname); }
  catch { response.writeHead(400); response.end('Bad request'); return; }
  const file = path.resolve(root, `.${pathname === '/' ? '/index.html' : pathname}`);
  if (!file.startsWith(root + path.sep) || !mime[path.extname(file)]) { response.writeHead(404); response.end('Not found'); return; }
  fs.readFile(file, (error, data) => {
    if (error) { response.writeHead(404); response.end('Not found'); return; }
    response.writeHead(200, { 'Content-Type':mime[path.extname(file)], 'Cache-Control':'no-store' });
    response.end(data);
  });
}).listen(8768, '127.0.0.1', () => process.stdout.write('Preview: http://127.0.0.1:8768\n'));
