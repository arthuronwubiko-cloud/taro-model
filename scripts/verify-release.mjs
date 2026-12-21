import { createHash } from 'node:crypto';
import { closeSync, existsSync, openSync, readdirSync, readFileSync, readSync, statSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = dirname(fileURLToPath(import.meta.url));
const root = resolve(__dirname, '..');
const projectDir = join(root, 'lotm_vertical_slice');

const project = readFileSync(join(projectDir, 'project.godot'), 'utf8');
const presets = readFileSync(join(projectDir, 'export_presets.cfg'), 'utf8');

function requireProjectMatch(pattern, label) {
  if (!pattern.test(project)) {
    throw new Error(`Missing release requirement in project.godot: ${label}`);
  }
}

function requirePresetMatch(pattern, label) {
  if (!pattern.test(presets)) {
    throw new Error(`Missing release requirement in export_presets.cfg: ${label}`);
  }
}

function requireGlbHeader(filePath, label) {
  if (!existsSync(filePath) || !statSync(filePath).isFile()) {
    throw new Error(`Missing GLB file (${label}): ${filePath}`);
  }
  const buf = readFileSync(filePath);
  if (buf.length < 20) {
    throw new Error(`Invalid/truncated GLB file (${label}): ${filePath}`);
  }
  const magic = buf.subarray(0, 4).toString('ascii');
  if (magic !== 'glTF') {
    throw new Error(`Invalid glTF binary magic '${magic}' (${label}): ${filePath}`);
  }
}

function sha256File(filePath) {
  const hash = createHash('sha256');
  const fd = openSync(filePath, 'r');
  try {
    const chunkSize = 8 * 1024 * 1024;
    const buffer = Buffer.allocUnsafe(chunkSize);
    while (true) {
      const bytesRead = readSync(fd, buffer, 0, chunkSize, null);
      if (bytesRead <= 0) break;
      hash.update(bytesRead === chunkSize ? buffer : buffer.subarray(0, bytesRead));
    }
  } finally {
    closeSync(fd);
  }
  return hash.digest('hex');
}

const versionMatch = project.match(/^config\/version="([^"]+)"/m);
if (!versionMatch) {
  throw new Error('Missing release requirement in project.godot: application version');
}
const projectVersion = versionMatch[1];
if (!/^\d+\.\d+(?:\.\d+)?$/.test(projectVersion)) {
  throw new Error(`Invalid project.godot config/version format '${projectVersion}' (expected X.Y or X.Y.Z)`);
}

requirePresetMatch(/^name="Windows Desktop"/m, 'Windows export preset');
requirePresetMatch(/^name="macOS"/m, 'macOS export preset');
requirePresetMatch(/^name="Linux"/m, 'Linux export preset');

const macPresetMatch = presets.match(/\[preset\.1\.options\]([\s\S]*?)(?=\n\[preset\.|$)/);
if (!macPresetMatch) {
  throw new Error('Missing [preset.1.options] section for macOS export preset');
}
const macOptions = macPresetMatch[1];
if (!/^binary_format\/architecture="universal"/m.test(macOptions)) {
  throw new Error('macOS export preset must configure binary_format/architecture="universal"');
}
if (!/^display\/high_res=true/m.test(macOptions)) {
  throw new Error('macOS export preset must configure display/high_res=true');
}
const macShortVer = macOptions.match(/^application\/short_version="([^"]+)"/m)?.[1];
const macVer = macOptions.match(/^application\/version="([^"]+)"/m)?.[1];
if (macShortVer !== projectVersion || macVer !== projectVersion) {
  throw new Error(
    `macOS preset version mismatch: short_version='${macShortVer}', version='${macVer}', expected '${projectVersion}' from project.godot`
  );
}

// Validate 145 Manifest GLBs
const manifestPath = join(projectDir, 'tools/asset_3d_manifest.json');
const manifestJson = JSON.parse(readFileSync(manifestPath, 'utf8'));
const assets = manifestJson.assets || {};
const assetEntries = Object.entries(assets);
if (assetEntries.length !== 145) {
  throw new Error(`Expected 145 manifest GLB entries, found ${assetEntries.length}`);
}
for (const [assetId, spec] of assetEntries) {
  const glbRel = String(spec?.glb_path || '').replace(/^res:\/\//, '');
  if (!glbRel) {
    throw new Error(`Manifest asset ${assetId} is missing glb_path`);
  }
  requireGlbHeader(join(projectDir, glbRel), `manifest:${assetId}`);
}

// Validate 40 Studio GLBs
const studioDir = join(projectDir, 'assets/models/studio');
if (!existsSync(studioDir)) {
  throw new Error(`Missing studio GLB directory: ${studioDir}`);
}
const studioGlbs = readdirSync(studioDir).filter((f) => f.endsWith('.glb')).sort();
if (studioGlbs.length !== 40) {
  throw new Error(`Expected 40 Studio GLBs in assets/models/studio, found ${studioGlbs.length}`);
}
for (const file of studioGlbs) {
  requireGlbHeader(join(studioDir, file), `studio:${file}`);
}

// Optional --manifest <dist/release-manifest.json> with repeatable --platform <name> filter
const argv = process.argv.slice(2);
const manifestArgs = [];
const platformFilters = new Set();
for (let i = 0; i < argv.length; i += 1) {
  if (argv[i] === '--manifest') {
    const relOrAbs = argv[i + 1];
    if (!relOrAbs) {
      throw new Error('Missing path argument after --manifest');
    }
    i += 1;
    manifestArgs.push(relOrAbs);
  } else if (argv[i] === '--platform') {
    const plat = argv[i + 1];
    if (!plat) {
      throw new Error('Missing value after --platform');
    }
    i += 1;
    platformFilters.add(plat.toLowerCase());
  }
}

for (const relOrAbs of manifestArgs) {
  const distManifestPath = resolve(relOrAbs);
  const distDir = dirname(distManifestPath);
  const distManifest = JSON.parse(readFileSync(distManifestPath, 'utf8'));
  const artifacts = Array.isArray(distManifest.artifacts) ? distManifest.artifacts : [];
  if (artifacts.length === 0) {
    throw new Error(`Release manifest contains no artifacts: ${distManifestPath}`);
  }
  const selected = platformFilters.size > 0
    ? artifacts.filter((entry) => platformFilters.has(String(entry.platform || '').toLowerCase()))
    : artifacts;
  if (selected.length === 0) {
    throw new Error(
      `Release manifest ${distManifestPath} contains no artifacts matching platforms: ${[...platformFilters].join(', ')}`
    );
  }
  for (const entry of selected) {
    const artifactPath = join(distDir, String(entry.file || ''));
    if (!existsSync(artifactPath) || !statSync(artifactPath).isFile()) {
      throw new Error(`Missing artifact listed in manifest: ${artifactPath}`);
    }
    const actualBytes = statSync(artifactPath).size;
    if (actualBytes !== Number(entry.bytes)) {
      throw new Error(`Byte size mismatch for ${entry.file}: expected ${entry.bytes}, got ${actualBytes}`);
    }
    const actualSha = sha256File(artifactPath);
    if (actualSha !== String(entry.sha256 || '').toLowerCase()) {
      throw new Error(`SHA-256 mismatch for ${entry.file}: expected ${entry.sha256}, got ${actualSha}`);
    }
  }
}

if (process.env.RELEASE_SIGNING_REQUIRED === '1') {
  const required = [
    ['WINDOWS_CERTIFICATE_BASE64', 'Windows signing certificate'],
    ['WINDOWS_CERTIFICATE_PASSWORD', 'Windows signing certificate password'],
    ['MACOS_SIGNING_IDENTITY', 'macOS signing identity'],
    ['APPLE_ID', 'Apple ID'],
    ['APPLE_TEAM_ID', 'Apple team ID'],
    ['APPLE_APP_SPECIFIC_PASSWORD', 'Apple app-specific password'],
  ];
  const missing = required.filter(([key]) => !process.env[key]?.trim()).map(([, label]) => label);
  if (missing.length) {
    throw new Error(`Missing release signing credentials: ${missing.join(', ')}`);
  }
}

console.log('Release readiness verification passed (145 Manifest GLBs + 40 Studio GLBs + macOS Universal HiDPI).');
