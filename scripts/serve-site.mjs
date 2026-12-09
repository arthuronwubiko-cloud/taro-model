#!/usr/bin/env node
import http from 'node:http';
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(__dirname, '..');
const siteRoot = path.join(repoRoot, 'site');
const port = Number.parseInt(process.env.PORT || '4173', 10);

const MIME_TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.mjs': 'application/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.svg': 'image/svg+xml',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.png': 'image/png',
  '.webp': 'image/webp',
  '.txt': 'text/plain; charset=utf-8',
  '.xml': 'application/xml; charset=utf-8'
};

const SECURITY_HEADERS = {
  'Content-Security-Policy':
    "default-src 'self'; img-src 'self' data:; style-src 'self'; script-src 'self'; object-src 'none'; base-uri 'self'; frame-ancestors 'none'; form-action 'self'",
  'X-Content-Type-Options': 'nosniff',
  'X-Frame-Options': 'DENY',
  'Referrer-Policy': 'strict-origin-when-cross-origin',
  'Permissions-Policy': 'camera=(), microphone=(), geolocation=()'
};

async function resolveTarget(urlPath) {
  let reqPath = '/';
  try {
    reqPath = decodeURIComponent((urlPath || '/').split('?')[0]);
  } catch {
    return null;
  }

  const normalized = reqPath === '/' ? 'index.html' : reqPath.replace(/^\/+/, '');
  const candidates = [normalized];
  if (!path.extname(normalized)) {
    candidates.push(`${normalized}.html`);
    candidates.push(path.join(normalized, 'index.html'));
  }

  for (const rel of candidates) {
    const resolved = path.resolve(siteRoot, rel);
    if (resolved !== siteRoot && !resolved.startsWith(siteRoot + path.sep)) {
      return null;
    }
    try {
      const stat = await fs.stat(resolved);
      if (stat.isFile()) {
        return resolved;
      }
    } catch {
      // continue checking next cleanUrl candidate
    }
  }
  return undefined;
}

const server = http.createServer(async (req, res) => {
  if (!req.method || !['GET', 'HEAD'].includes(req.method.toUpperCase())) {
    res.writeHead(405, { 'Content-Type': 'text/plain; charset=utf-8', ...SECURITY_HEADERS });
    res.end('Method Not Allowed');
    return;
  }

  const target = await resolveTarget(req.url || '/');
  if (target === null) {
    res.writeHead(403, { 'Content-Type': 'text/plain; charset=utf-8', ...SECURITY_HEADERS });
    res.end('Forbidden');
    return;
  }
  if (!target) {
    res.writeHead(404, { 'Content-Type': 'text/html; charset=utf-8', ...SECURITY_HEADERS });
    res.end('<!doctype html><meta charset="utf-8"><title>404 — Not Found</title><h1>404 · Page Not Found</h1><p><a href="/">Return to Legends of the Taros</a></p>');
    return;
  }

  try {
    const data = await fs.readFile(target);
    const ext = path.extname(target).toLowerCase();
    res.writeHead(200, {
      'Content-Type': MIME_TYPES[ext] || 'application/octet-stream',
      'Cache-Control': target.includes(`${path.sep}assets${path.sep}`) ? 'public, max-age=86400' : 'no-cache',
      ...SECURITY_HEADERS
    });
    if (req.method.toUpperCase() === 'HEAD') {
      res.end();
    } else {
      res.end(data);
    }
  } catch {
    res.writeHead(500, { 'Content-Type': 'text/plain; charset=utf-8', ...SECURITY_HEADERS });
    res.end('Internal Server Error');
  }
});

server.listen(port, '0.0.0.0', () => {
  console.log(`Legends of the Taros preview server listening on http://localhost:${port}`);
});
