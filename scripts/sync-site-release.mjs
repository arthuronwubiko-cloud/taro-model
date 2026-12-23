#!/usr/bin/env node
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = dirname(fileURLToPath(import.meta.url));
const root = resolve(__dirname, '..');

function parseArgs(argv) {
  const opts = {
    version: '',
    tag: '',
    date: '',
    commit: '',
    pendingVersion: '',
    legacyFilenames: false,
  };
  for (let i = 0; i < argv.length; i += 1) {
    const arg = argv[i];
    if (arg === '--version' && argv[i + 1]) {
      opts.version = argv[++i];
    } else if (arg === '--tag' && argv[i + 1]) {
      opts.tag = argv[++i];
    } else if (arg === '--date' && argv[i + 1]) {
      opts.date = argv[++i];
    } else if (arg === '--commit' && argv[i + 1]) {
      opts.commit = argv[++i];
    } else if (arg === '--pending-version' && argv[i + 1]) {
      opts.pendingVersion = argv[++i];
    } else if (arg === '--legacy-filenames') {
      opts.legacyFilenames = true;
    } else {
      throw new Error(`Unknown or incomplete argument: ${arg}`);
    }
  }
  if (!opts.version || !opts.tag || !opts.date || !opts.commit) {
    throw new Error(
      'Usage: node scripts/sync-site-release.mjs --version <ver> --tag <tag> --date <YYYY-MM-DD> --commit <sha7> [--pending-version <nextVer>] [--legacy-filenames]'
    );
  }
  return opts;
}

function escapeHtml(value) {
  return String(value)
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#39;');
}

const opts = parseArgs(process.argv.slice(2));
const repoBase = 'https://github.com/arthuronwubiko-cloud/taro-model/releases';
const baseUrl = opts.legacyFilenames
  ? `${repoBase}/latest/download`
  : `${repoBase}/download/${opts.tag}`;

const filePrefix = opts.legacyFilenames
  ? 'LegendsOfTheTaros'
  : `LegendsOfTheTaros-v${opts.version}`;

const assets = {
  windowsExe: `${filePrefix}-Windows-x64.exe`,
  windowsZip: `${filePrefix}-Windows-x64.zip`,
  macosZip: `${filePrefix}-macOS-Universal.zip`,
  macosDmg: `${filePrefix}-macOS-Universal.dmg`,
  linuxTar: `${filePrefix}-Linux-x86_64.tar.gz`,
};

const releaseMeta = {
  version: opts.version,
  tag: opts.tag,
  buildDate: opts.date,
  commit: opts.commit,
  pendingVersion: opts.pendingVersion || '',
  legacyFilenames: opts.legacyFilenames,
  baseUrl,
  assets,
};

const metaJsPath = join(root, 'site/scripts/release-meta.js');
const metaJsContent = `(function (global) {
  'use strict';
  global.TAROS_RELEASE = ${JSON.stringify(releaseMeta, null, 2)};
})(typeof window !== 'undefined' ? window : globalThis);
`;
writeFileSync(metaJsPath, metaJsContent);

const displayLabel = opts.legacyFilenames
  ? `Legacy build (${opts.tag}, ${opts.date} · ${opts.commit})`
  : `v${opts.version}`;

const bannerText = opts.pendingVersion
  ? `<strong>Live Download: ${escapeHtml(displayLabel)}</strong> — <code>v${escapeHtml(opts.pendingVersion)}</code> is currently building and will replace these links automatically once published.`
  : `<strong>Current Release: ${escapeHtml(displayLabel)}</strong> · Built ${escapeHtml(opts.date)} · Commit <code>${escapeHtml(opts.commit)}</code> · Tag <code>${escapeHtml(opts.tag)}</code>`;

const bannerBlock = `<!-- RELEASE_BANNER_START --><p id="release-version-banner" class="release-version-banner">${bannerText}</p><!-- RELEASE_BANNER_END -->`;

for (const relPath of ['site/index.html', 'site/install.html']) {
  const fullPath = join(root, relPath);
  let html = readFileSync(fullPath, 'utf8');

  const bannerRe = /<!-- RELEASE_BANNER_START -->[\s\S]*?<!-- RELEASE_BANNER_END -->/;
  if (!bannerRe.test(html)) {
    throw new Error(`${relPath} is missing RELEASE_BANNER_START / RELEASE_BANNER_END markers`);
  }
  html = html.replace(bannerRe, bannerBlock);

  html = html.replace(
    /data-dl-asset="([a-zA-Z]+)"(\s+)href="[^"]*"/g,
    (match, key, ws) => {
      if (!Object.hasOwn(assets, key)) {
        throw new Error(`${relPath} references unknown data-dl-asset="${key}"`);
      }
      return `data-dl-asset="${key}"${ws}href="${baseUrl}/${assets[key]}"`;
    }
  );

  html = html.replace(
    /<code\s+data-dl-filename="([a-zA-Z]+)">[^<]*<\/code>/g,
    (match, key) => {
      if (!Object.hasOwn(assets, key)) {
        throw new Error(`${relPath} references unknown data-dl-filename="${key}"`);
      }
      return `<code data-dl-filename="${key}">${assets[key]}</code>`;
    }
  );

  writeFileSync(fullPath, html);
}

// F10: keep the root README release banner in lock-step with the site (README_RELEASE markers).
const readmePath = join(root, 'README.md');
try {
  let readme = readFileSync(readmePath, 'utf8');
  const readmeRe = /<!-- README_RELEASE_START -->[\s\S]*?<!-- README_RELEASE_END -->/;
  if (readmeRe.test(readme)) {
    const repoUrl = repoBase.replace(/\/releases$/, '');
    const readmeBlock = `<!-- README_RELEASE_START -->**Current Release: [\`${opts.tag}\`](${repoUrl}/releases/tag/${opts.tag})** (\`${opts.date}\`, commit \`${opts.commit}\`) · [Download page](https://taro-model.vercel.app/install) · [All releases](${repoUrl}/releases/latest)<!-- README_RELEASE_END -->`;
    readme = readme.replace(readmeRe, readmeBlock);
    writeFileSync(readmePath, readme);
  }
} catch (err) {
  if (err && err.code !== 'ENOENT') throw err;
}

console.log(`Synced site release metadata to ${displayLabel} (${opts.tag}, ${baseUrl})`);
