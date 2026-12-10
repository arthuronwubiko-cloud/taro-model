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
    'LegendsOfTheTaros-Windows-x64.exe',
    'LegendsOfTheTaros-Windows-x64.zip',
    'LegendsOfTheTaros-Linux-x86_64.tar.gz',
    'LegendsOfTheTaros-macOS-Universal.zip',
    'LegendsOfTheTaros-macOS-Universal.tar',
  ];
  for (const file of expected) {
    assert(existsSync(join(distDir, file)), `Missing packaged artifact: ${file}`);
  }

  const manifest = JSON.parse(readFileSync(join(distDir, 'release-manifest.json'), 'utf8'));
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

  const linuxMode = statSync(join(distDir, 'LegendsOfTheTaros-Linux-x86_64.tar.gz')).mode & 0o777;
  assert(linuxMode !== 0, 'Linux archive should be readable');
  const linuxListing = spawnSync(
    'tar',
    ['-tvzf', join(distDir, 'LegendsOfTheTaros-Linux-x86_64.tar.gz')],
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
      join(distDir, 'LegendsOfTheTaros-macOS-Universal.tar'),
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
  assert(existsSync(join(distDir, 'LegendsOfTheTaros-macOS-Universal.dmg')), 'DMG-only packaging should create the macOS disk image');
  const dmgManifest = JSON.parse(readFileSync(join(distDir, 'release-manifest.json'), 'utf8'));
  assert(dmgManifest.artifacts.some((entry) => entry.format === 'dmg'), 'Manifest should include the DMG artifact');

  console.log('Release packager test passed.');
} finally {
  rmSync(workspace, { recursive: true, force: true });
}
