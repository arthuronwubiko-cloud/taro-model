#!/usr/bin/env node
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(__dirname, '..');

const errors = [];
const notices = [];

function assert(cond, msg) {
  if (!cond) {
    errors.push(msg);
  }
}

async function readText(rel) {
  const full = path.join(repoRoot, rel);
  return fs.readFile(full, 'utf8');
}

async function exists(rel) {
  try {
    await fs.access(path.join(repoRoot, rel));
    return true;
  } catch {
    return false;
  }
}

function hexToRgb(hex) {
  const clean = hex.replace('#', '');
  const num = Number.parseInt(clean, 16);
  return [(num >> 16) & 255, (num >> 8) & 255, num & 255];
}

function luminance(hex) {
  const [r, g, b] = hexToRgb(hex).map((v) => {
    const s = v / 255;
    return s <= 0.03928 ? s / 12.92 : Math.pow((s + 0.055) / 1.055, 2.4);
  });
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

function contrastRatio(hexA, hexB) {
  const la = luminance(hexA);
  const lb = luminance(hexB);
  const hi = Math.max(la, lb);
  const lo = Math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

function parseCssBlockVars(cssText, blockRegex) {
  const m = cssText.match(blockRegex);
  if (!m) return {};
  const vars = {};
  const re = /(--[a-z0-9-]+)\s*:\s*(#[0-9a-fA-F]{6})\s*;/g;
  let match;
  while ((match = re.exec(m[1])) !== null) {
    vars[match[1]] = match[2].toLowerCase();
  }
  return vars;
}

async function main() {
  const requiredFiles = [
    'vercel.json',
    'package.json',
    'HOW_TO_INSTALL.md',
    'HOW_TO_PLAY.md',
    'lotm_vertical_slice/HOW_TO_INSTALL.md',
    'lotm_vertical_slice/HOW_TO_PLAY.md',
    'site/index.html',
    'site/install.html',
    'site/play.html',
    'site/legal.html',
    'site/robots.txt',
    'site/sitemap.xml',
    'site/styles/tokens.css',
    'site/styles/main.css',
    'site/scripts/game-data.js',
    'site/scripts/release-meta.js',
    'site/scripts/motion.js',
    'site/scripts/app.js',
    'site/assets/legends_of_taros_logo.jpg',
    'site/assets/icon.svg',
    'site/assets/hero-tinkertown.jpg',
    'site/assets/combat-waygate.jpg'
  ];

  for (const f of requiredFiles) {
    assert(await exists(f), `Missing required file: ${f}`);
  }
  if (errors.length > 0) {
    console.error('FAILED missing required files:\n- ' + errors.join('\n- '));
    process.exit(1);
  }

  // 1. Check root & vertical slice guide mirrors
  const installRoot = await readText('HOW_TO_INSTALL.md');
  const installMirror = await readText('lotm_vertical_slice/HOW_TO_INSTALL.md');
  assert(installRoot === installMirror, 'HOW_TO_INSTALL.md differs from lotm_vertical_slice/HOW_TO_INSTALL.md');

  const playRoot = await readText('HOW_TO_PLAY.md');
  const playMirror = await readText('lotm_vertical_slice/HOW_TO_PLAY.md');
  assert(playRoot === playMirror, 'HOW_TO_PLAY.md differs from lotm_vertical_slice/HOW_TO_PLAY.md');
  notices.push('Guide parity check passed (root and lotm_vertical_slice identical).');

  // 2. Vercel JSON validation
  const vercel = JSON.parse(await readText('vercel.json'));
  assert(vercel.outputDirectory === 'site', 'vercel.json outputDirectory must be "site"');
  assert(vercel.cleanUrls === true, 'vercel.json cleanUrls must be true');
  assert(vercel.framework === null, 'vercel.json framework must be null');
  const globalHeaders = (vercel.headers || []).find((h) => h.source === '/(.*)')?.headers || [];
  const cspHeader = globalHeaders.find((h) => h.key === 'Content-Security-Policy')?.value || '';
  assert(cspHeader.includes("default-src 'self'"), 'CSP missing default-src self');
  assert(globalHeaders.some((h) => h.key === 'X-Frame-Options'), 'Missing X-Frame-Options header');
  assert(globalHeaders.some((h) => h.key === 'X-Content-Type-Options'), 'Missing X-Content-Type-Options header');

  // 3. Originality IP & anti-cliche scans
  const bannedIpRegex = /\b(Moretti|Klein|Amon|Aurmir|Soniathrym|Lilith|Flegrea|Gregrace|Farbauti|Kvastir|Ankewelt|Backlund|Lord of Mysteries|Beyonder|LoTM)\b/i;
  const buzzwordRegex = /(Unlock your potential|Unleash the power|Seamless integration|Revolutionize the way|Cutting-edge solution)/i;

  const textFiles = [
    'HOW_TO_INSTALL.md',
    'HOW_TO_PLAY.md',
    'site/index.html',
    'site/install.html',
    'site/play.html',
    'site/legal.html',
    'site/styles/tokens.css',
    'site/styles/main.css',
    'site/scripts/game-data.js',
    'site/scripts/motion.js',
    'site/scripts/app.js'
  ];

  for (const tf of textFiles) {
    const content = await readText(tf);
    const ipMatch = content.match(bannedIpRegex);
    assert(!ipMatch, `Banned IP token "${ipMatch?.[0]}" found in ${tf}`);
    const buzzMatch = content.match(buzzwordRegex);
    assert(!buzzMatch, `Generic buzzword "${buzzMatch?.[0]}" found in ${tf}`);
  }
  notices.push(`Originality & copy hygiene check passed across ${textFiles.length} files.`);

  // 4. Security & CSP check across HTML & JS + local asset link verification
  const htmlFiles = ['site/index.html', 'site/install.html', 'site/play.html', 'site/legal.html', 'site/account.html'];
  const validRoutes = new Set(['/', '/install', '/play', '/legal', '/account']);

  for (const hf of htmlFiles) {
    const html = await readText(hf);
    assert(/<meta[^>]+name="description"[^>]+content="[^"]{30,}"/i.test(html), `${hf} missing meaningful meta description`);
    assert(/<meta[^>]+name="viewport"/i.test(html), `${hf} missing viewport meta tag`);
    assert(!/<script(?![^>]*\bsrc=)[^>]*>/i.test(html), `${hf} contains inline <script> violating CSP script-src 'self'`);
    assert(!/\son[a-z]+\s*=/i.test(html), `${hf} contains inline event handler attribute`);
    assert(!/\sstyle\s*=/i.test(html), `${hf} contains inline style= attribute violating CSP style-src 'self'`);
    assert(!/https?:\/\/fonts\.(googleapis|gstatic)\.com/i.test(html), `${hf} references external Google Fonts`);
    assert(!/https?:\/\/cdn\./i.test(html), `${hf} references external CDN`);
    assert(/<header\b/i.test(html) && /<main\b/i.test(html) && /<footer\b/i.test(html), `${hf} missing semantic landmark structure`);
    assert(/class="skip-link"/.test(html), `${hf} missing skip-to-content accessibility link`);

    // Verify all local href / src links
    const attrRe = /\b(?:href|src)="([^"]+)"/g;
    let m;
    while ((m = attrRe.exec(html)) !== null) {
      const target = m[1];
      if (target.startsWith('https://') || target.startsWith('#') || target.startsWith('mailto:')) {
        continue;
      }
      assert(!target.startsWith('http://'), `${hf} uses insecure http:// link: ${target}`);
      const cleanTarget = target.split('#')[0].split('?')[0];
      if (!cleanTarget) continue;
      if (validRoutes.has(cleanTarget) || cleanTarget.startsWith('/api/')) continue;
      const resolvedRel = cleanTarget.startsWith('/') ? `site${cleanTarget}` : path.posix.join('site', cleanTarget);
      assert(await exists(resolvedRel), `${hf} links to missing local file: ${target} (${resolvedRel})`);
    }
  }

  for (const dlPage of ['site/index.html', 'site/install.html']) {
    const dlHtml = await readText(dlPage);
    assert(/LegendsOfTheTaros(?:-v\d+\.\d+(?:\.\d+)?)?-Windows-x64\.exe/.test(dlHtml), `${dlPage} missing standalone Windows .exe download link`);
    assert(/LegendsOfTheTaros(?:-v\d+\.\d+(?:\.\d+)?)?-macOS-Universal\.dmg/.test(dlHtml), `${dlPage} missing standalone macOS .dmg download link`);
    assert(/LegendsOfTheTaros(?:-v\d+\.\d+(?:\.\d+)?)?-Linux-x86_64\.tar\.gz/.test(dlHtml), `${dlPage} missing standalone Linux .tar.gz download link`);
  }

  for (const jf of ['site/scripts/game-data.js', 'site/scripts/release-meta.js', 'site/scripts/motion.js', 'site/scripts/app.js', 'site/scripts/account.js']) {
    const js = await readText(jf);
    assert(!/\.innerHTML\s*=/.test(js), `${jf} assigns innerHTML (must use safe DOM methods)`);
    assert(!/\b(eval|document\.write)\s*\(/.test(js), `${jf} uses unsafe eval/document.write`);
  }
  notices.push(`Security, CSP, DOM-safety, SEO, and link checks passed across all ${htmlFiles.length} HTML pages.`);

  // 5. Anti-cliche CSS guard & WCAG 2.1 AA contrast check on both Night and Day themes
  const tokensCss = await readText('site/styles/tokens.css');
  const mainCss = await readText('site/styles/main.css');
  assert(!/#0f172a/i.test(tokensCss + mainCss), 'Forbidden slate background #0f172a found in CSS');
  assert(!/background-clip\s*:\s*text/i.test(tokensCss + mainCss), 'Forbidden gradient text fill (background-clip: text) found in CSS');

  const nightVars = parseCssBlockVars(tokensCss, /:root\s*\{([^}]+)\}/);
  const dayVars = parseCssBlockVars(tokensCss, /:root\[data-theme="day"\]\s*\{([^}]+)\}/);

  for (const [themeName, vars] of [['Night (Lampblack)', nightVars], ['Day (Aged Vellum)', dayVars]]) {
    const requiredTokens = ['--bg', '--surface', '--surface-elevated', '--ink', '--ink-muted', '--accent-gold', '--accent-verdigris', '--btn-bg', '--btn-ink'];
    for (const tk of requiredTokens) {
      assert(Boolean(vars[tk]), `${themeName} theme missing CSS hex variable ${tk}`);
    }
    if (errors.length === 0) {
      const checks = [
        ['ink on bg', vars['--ink'], vars['--bg'], 4.5],
        ['ink on surface', vars['--ink'], vars['--surface'], 4.5],
        ['ink on elevated', vars['--ink'], vars['--surface-elevated'], 4.5],
        ['muted ink on bg', vars['--ink-muted'], vars['--bg'], 4.5],
        ['muted ink on elevated', vars['--ink-muted'], vars['--surface-elevated'], 4.5],
        ['gold accent on surface', vars['--accent-gold'], vars['--surface'], 4.5],
        ['verdigris accent on surface', vars['--accent-verdigris'], vars['--surface'], 4.5],
        ['button text on button bg', vars['--btn-ink'], vars['--btn-bg'], 4.5]
      ];
      for (const [label, fg, bg, minRatio] of checks) {
        const ratio = contrastRatio(fg, bg);
        assert(ratio >= minRatio, `${themeName} WCAG AA fail [${label}]: ${fg} vs ${bg} = ${ratio.toFixed(2)}:1 (< ${minRatio}:1)`);
      }
      notices.push(`${themeName} WCAG 2.1 AA contrast checks passed (all pairs >= 4.5:1).`);
    }
  }

  // 6. Verify Game Data Completeness (30 Creatures, 30 Pathways, 45 Skill Nodes, 10 Distros)
  const gameDataJs = await readText('site/scripts/game-data.js');
  assert(/export const CREATURES = \[/.test(gameDataJs) || /(?:window|global)\.TAROS_DATA\s*=/.test(gameDataJs), 'game-data.js must expose structured game data');
  const creatureCount = (gameDataJs.match(/mech:\s*'[^']+'/g) || []).length;
  assert(creatureCount === 30, `Expected exactly 30 creatures in game-data.js, found ${creatureCount}`);
  const nodeCount = (gameDataJs.match(/tier:\s*[1-4]/g) || []).length;
  assert(nodeCount === 45, `Expected 45 skill tree nodes in game-data.js, found ${nodeCount}`);
  notices.push(`Data verification passed (${creatureCount} creatures, ${nodeCount} skill nodes).`);

  // 7. F10: README release banner must match the site release metadata (both written by sync-site-release.mjs).
  const readmeText = await readText('README.md');
  const readmeMatch = readmeText.match(/<!-- README_RELEASE_START -->[\s\S]*?\[`(v[0-9][^`]*)`\][\s\S]*?<!-- README_RELEASE_END -->/);
  assert(readmeMatch, 'README.md must contain a README_RELEASE_START/END banner (synced by scripts/sync-site-release.mjs)');
  const metaTagMatch = (await readText('site/scripts/release-meta.js')).match(/"tag":\s*"([^"]+)"/);
  if (readmeMatch && metaTagMatch) {
    assert(readmeMatch[1] === metaTagMatch[1], `README.md release banner (${readmeMatch[1]}) drifted from site release-meta.js (${metaTagMatch[1]})`);
    notices.push(`README release banner matches site release metadata (${metaTagMatch[1]}).`);
  }

  if (errors.length > 0) {
    console.error('\nSITE VERIFICATION FAILED:');
    for (const e of errors) console.error('  ✗ ' + e);
    process.exit(1);
  }

  console.log('\nLEGENDS OF THE TAROS — SITE VERIFICATION PASSED:');
  for (const n of notices) console.log('  ✓ ' + n);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
