#!/usr/bin/env node
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = dirname(fileURLToPath(import.meta.url));
const root = resolve(__dirname, '..');
const projectPath = join(root, 'lotm_vertical_slice/project.godot');
const presetsPath = join(root, 'lotm_vertical_slice/export_presets.cfg');

const VERSION_RE = /^\d+\.\d+(?:\.\d+)?$/;

function parseNextVersion(current, arg) {
  if (!arg) {
    throw new Error('Usage: node scripts/bump-version.mjs <X.Y.Z | --patch | --minor>');
  }
  const parts = current.split('.').map((n) => Number.parseInt(n, 10));
  const major = parts[0] ?? 0;
  const minor = parts[1] ?? 0;
  const patch = parts[2] ?? 0;

  if (arg === '--patch') {
    return `${major}.${minor}.${patch + 1}`;
  }
  if (arg === '--minor') {
    return `${major}.${minor + 1}.0`;
  }
  const normalized = arg.startsWith('v') ? arg.slice(1) : arg;
  if (!VERSION_RE.test(normalized)) {
    throw new Error(`Invalid version '${arg}' (expected X.Y or X.Y.Z, --patch, or --minor)`);
  }
  return normalized;
}

const projectText = readFileSync(projectPath, 'utf8');
const match = projectText.match(/^config\/version="([^"]+)"/m);
if (!match) {
  throw new Error('lotm_vertical_slice/project.godot is missing config/version');
}
const current = match[1];
const next = parseNextVersion(current, process.argv[2]);

const updatedProject = projectText.replace(
  /^config\/version="[^"]+"/m,
  `config/version="${next}"`
);

const presetsText = readFileSync(presetsPath, 'utf8');
const macSectionRe = /(\[preset\.1\.options\][\s\S]*?)(?=\n\[preset\.|$)/;
if (!macSectionRe.test(presetsText)) {
  throw new Error('lotm_vertical_slice/export_presets.cfg is missing [preset.1.options]');
}
const updatedPresets = presetsText.replace(macSectionRe, (section) => {
  if (!/^application\/short_version="[^"]+"/m.test(section) || !/^application\/version="[^"]+"/m.test(section)) {
    throw new Error('[preset.1.options] is missing application/short_version or application/version');
  }
  return section
    .replace(/^application\/short_version="[^"]+"/m, `application/short_version="${next}"`)
    .replace(/^application\/version="[^"]+"/m, `application/version="${next}"`);
});

writeFileSync(projectPath, updatedProject);
writeFileSync(presetsPath, updatedPresets);

console.log(`Bumped version: ${current} -> ${next}`);
