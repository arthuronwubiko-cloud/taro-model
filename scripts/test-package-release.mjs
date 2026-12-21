import {
  chmodSync,
  existsSync,
  mkdirSync,
  mkdtempSync,
  readFileSync,
  rmSync,
  statSync,
  writeFileSync,
} from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { spawnSync } from 'node:child_process';

const root = process.cwd();
const projectGodot = readFileSync(join(root, 'lotm_vertical_slice/project.godot'), 'utf8');
const versionMatch = projectGodot.match(/^config\/version="([^"]+)"/m);
if (!versionMatch) {
  throw new Error('lotm_vertical_slice/project.godot is missing config/version');
}
const version = versionMatch[1];
const prefix = `LegendsOfTheTaros-v${version}`;

const workspace = mkdtempSync(join(tmpdir(), 'taros-package-test-'));
const buildDir = join(workspace, 'build');
const distDir = join(workspace, 'dist');

function assert(condition, message) {
  if (!condition) {
    throw new Error(message);
  }
}

function writeBinary(path, bytes) {
  mkdirSync(dirname(path), { recursive: true });
  writeFileSync(path, Buffer.from(bytes));
  chmodSync(path, 0o755);
}

try {
  writeBinary(join(buildDir, 'windows/LegendsOfTheTaros.exe'), [0x4d, 0x5a, 0x90, 0x00]);
  writeBinary(join(buildDir, 'linux/LegendsOfTheTaros.x86_64'), [0x7f, 0x45, 0x4c, 0x46, 0x02]);

  const appDir = join(buildDir, 'macos/Legends of the Taros.app');
  const macExecutable = join(appDir, 'Contents/MacOS/Legends of the Taros');
  mkdirSync(join(appDir, 'Contents/MacOS'), { recursive: true });
  writeFileSync(
    join(appDir, 'Contents/Info.plist'),
    '<plist><dict><key>CFBundleExecutable</key><string>Legends of the Taros</string></dict></plist>'
  );
  writeBinary(macExecutable, [0xca, 0xfe, 0xba, 0xbe, 0x00, 0x00]);

  const result = spawnSync(
    process.execPath,
    [
      join(root, 'scripts/package-release.mjs'),
      '--build-dir',
      buildDir,
      '--dist-dir',
      distDir,
    ],
    { cwd: root, encoding: 'utf8' }
  );
  if (result.status !== 0) {
    throw new Error(result.stderr || result.stdout);
  }

  const expected = [
    `${prefix}-Windows-x64.exe`,
    `${prefix}-Windows-x64.zip`,
    `${prefix}-Linux-x86_64.tar.gz`,
    `${prefix}-macOS-Universal.zip`,
    `${prefix}-macOS-Universal.tar`,
  ];
  for (const file of expected) {
    assert(existsSync(join(distDir, file)), `Missing packaged artifact: ${file}`);
  }

  const manifest = JSON.parse(readFileSync(join(distDir, 'release-manifest.json'), 'utf8'));
  assert(manifest.version === version, `Manifest version mismatch: expected ${version}, got ${manifest.version}`);
  assert(manifest.tag === `v${version}`, `Manifest tag mismatch: expected v${version}, got ${manifest.tag}`);
  assert(manifest.artifacts.length === 4, 'Manifest should contain four packaged artifacts');
  assert(manifest.linuxCompatibility.length === 10, 'Manifest should list ten Linux gaming distributions');
  assert(
    manifest.artifacts.some((entry) => entry.architecture === 'arm64+x86_64'),
    'Manifest should identify the macOS universal architecture'
  );
  for (const entry of manifest.artifacts) {
    assert(entry.sha256.length === 64, `Invalid checksum for ${entry.file}`);
    assert(statSync(join(distDir, entry.file)).size === entry.bytes, `Size mismatch for ${entry.file}`);
  }

  const linuxArchive = join(distDir, `${prefix}-Linux-x86_64.tar.gz`);
  const linuxMode = statSync(linuxArchive).mode & 0o777;
  assert(linuxMode !== 0, 'Linux archive should be readable');
  const linuxListing = spawnSync(
    'tar',
    ['-tvzf', linuxArchive],
    { encoding: 'utf8' }
  );
  assert(linuxListing.status === 0, 'Linux archive should be readable by tar');
  assert(/^-rwxr-xr-x/.test(linuxListing.stdout), 'Linux executable should retain executable permissions');

  const fakeBin = join(workspace, 'fake-bin');
  mkdirSync(fakeBin, { recursive: true });
  const fakeGenIso = join(fakeBin, 'genisoimage');
  writeFileSync(fakeGenIso, '#!/bin/sh\nfor arg in "$@"; do if [ "$prev" = "-o" ]; then : > "$arg"; fi; prev="$arg"; done\n');
  chmodSync(fakeGenIso, 0o755);
  const fakeDmg = join(fakeBin, 'dmg');
  writeFileSync(fakeDmg, '#!/bin/sh\n: > "$2"\n');
  chmodSync(fakeDmg, 0o755);
  const dmgResult = spawnSync(
    process.execPath,
    [
      join(root, 'scripts/package-release.mjs'),
      '--dmg-only',
      '--app-tar',
      join(distDir, `${prefix}-macOS-Universal.tar`),
      '--dist-dir',
      distDir,
    ],
    {
      cwd: root,
      encoding: 'utf8',
      env: { ...process.env, PATH: `${fakeBin}:${process.env.PATH}`, DMG_TOOL: fakeDmg },
    }
  );
  assert(dmgResult.status === 0, dmgResult.stderr || dmgResult.stdout);
  assert(existsSync(join(distDir, `${prefix}-macOS-Universal.dmg`)), 'DMG-only packaging should create the versioned macOS disk image');
  const dmgManifest = JSON.parse(readFileSync(join(distDir, 'release-manifest.json'), 'utf8'));
  assert(dmgManifest.version === version, 'DMG manifest should preserve version');
  assert(dmgManifest.tag === `v${version}`, 'DMG manifest should preserve tag');
  assert(dmgManifest.artifacts.some((entry) => entry.format === 'dmg' && entry.file === `${prefix}-macOS-Universal.dmg`), 'Manifest should include the versioned DMG artifact');

  // Verify full and platform-filtered verify-release.mjs manifest modes
  const verifyScript = join(root, 'scripts/verify-release.mjs');
  const manifestPath = join(distDir, 'release-manifest.json');
  for (const args of [
    ['--manifest', manifestPath],
    ['--manifest', manifestPath, '--platform', 'windows', '--platform', 'linux'],
    ['--manifest', manifestPath, '--platform', 'macos'],
  ]) {
    const vRes = spawnSync(process.execPath, [verifyScript, ...args], { cwd: root, encoding: 'utf8' });
    assert(vRes.status === 0, `verify-release.mjs ${args.join(' ')} failed: ${vRes.stderr || vRes.stdout}`);
  }

  // Prove macos-only verification passes even when Windows/Linux files are absent
  rmSync(join(distDir, `${prefix}-Windows-x64.exe`));
  rmSync(join(distDir, `${prefix}-Windows-x64.zip`));
  rmSync(join(distDir, `${prefix}-Linux-x86_64.tar.gz`));
  const macOnlyRes = spawnSync(
    process.execPath,
    [verifyScript, '--manifest', manifestPath, '--platform', 'macos'],
    { cwd: root, encoding: 'utf8' }
  );
  assert(macOnlyRes.status === 0, `verify-release.mjs macOS-only check failed with missing Win/Linux: ${macOnlyRes.stderr || macOnlyRes.stdout}`);

  const fullShouldFailRes = spawnSync(
    process.execPath,
    [verifyScript, '--manifest', manifestPath],
    { cwd: root, encoding: 'utf8' }
  );
  assert(fullShouldFailRes.status !== 0, 'Unfiltered verify-release.mjs should fail when Win/Linux artifacts are missing');

  // Verify --skip-macos and --manifest-name for parallel Windows/Linux packaging without macOS build dir
  const wlWorkspace = mkdtempSync(join(tmpdir(), 'taros-package-wl-test-'));
  try {
    const wlBuildDir = join(wlWorkspace, 'build');
    const wlDistDir = join(wlWorkspace, 'dist');
    writeBinary(join(wlBuildDir, 'windows/LegendsOfTheTaros.exe'), [0x4d, 0x5a, 0x90, 0x00]);
    writeBinary(join(wlBuildDir, 'linux/LegendsOfTheTaros.x86_64'), [0x7f, 0x45, 0x4c, 0x46, 0x02]);
    const wlRes = spawnSync(
      process.execPath,
      [
        join(root, 'scripts/package-release.mjs'),
        '--build-dir',
        wlBuildDir,
        '--dist-dir',
        wlDistDir,
        '--skip-macos',
        '--manifest-name',
        'release-manifest-win-linux.json',
      ],
      { cwd: root, encoding: 'utf8' }
    );
    assert(wlRes.status === 0, `--skip-macos packaging failed: ${wlRes.stderr || wlRes.stdout}`);
    const wlManifestPath = join(wlDistDir, 'release-manifest-win-linux.json');
    assert(existsSync(wlManifestPath), 'Missing release-manifest-win-linux.json');
    const wlManifest = JSON.parse(readFileSync(wlManifestPath, 'utf8'));
    assert(wlManifest.artifacts.length === 3, `Expected 3 win/linux artifacts, got ${wlManifest.artifacts.length}`);
    assert(!wlManifest.artifacts.some((e) => e.platform === 'macos'), 'win/linux manifest must not include macos artifacts');
    const wlVerify = spawnSync(
      process.execPath,
      [verifyScript, '--manifest', wlManifestPath, '--platform', 'windows', '--platform', 'linux'],
      { cwd: root, encoding: 'utf8' }
    );
    assert(wlVerify.status === 0, `verify-release.mjs win/linux manifest check failed: ${wlVerify.stderr || wlVerify.stdout}`);
  } finally {
    rmSync(wlWorkspace, { recursive: true, force: true });
  }

  console.log(`Release packager test passed (version ${version}, platform-filtered manifest verification OK, --skip-macos OK).`);
} finally {
  rmSync(workspace, { recursive: true, force: true });
}
