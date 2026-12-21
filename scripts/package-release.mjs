import {
  chmodSync,
  closeSync,
  copyFileSync,
  existsSync,
  mkdtempSync,
  mkdirSync,
  openSync,
  readdirSync,
  readFileSync,
  readlinkSync,
  readSync,
  rmSync,
  statSync,
  symlinkSync,
  writeFileSync,
} from 'node:fs';
import { createHash } from 'node:crypto';
import { tmpdir } from 'node:os';
import { basename, dirname, join, resolve } from 'node:path';
import { spawnSync } from 'node:child_process';

const APP_NAME = 'LegendsOfTheTaros';
const MAC_APP_NAME = 'Legends of the Taros.app';
const TOP_TEN_LINUX_DISTROS = [
  'SteamOS / HoloISO / Bazzite',
  'Nobara Linux',
  'Pop!_OS',
  'CachyOS',
  'Garuda Linux',
  'Arch Linux',
  'Fedora Workstation / KDE',
  'Linux Mint',
  'Ubuntu',
  'openSUSE Tumbleweed',
];

function parseArgs(argv) {
  const args = {
    buildDir: 'build',
    distDir: 'dist',
    dmgOnly: false,
    skipMacos: false,
    manifestName: 'release-manifest.json',
    appTar: '',
  };
  for (let index = 0; index < argv.length; index += 1) {
    const key = argv[index];
    const value = argv[index + 1];
    if (key === '--build-dir' && value) {
      args.buildDir = value;
      index += 1;
    } else if (key === '--dist-dir' && value) {
      args.distDir = value;
      index += 1;
    } else if (key === '--app-tar' && value) {
      args.appTar = value;
      index += 1;
    } else if (key === '--manifest-name' && value) {
      args.manifestName = value;
      index += 1;
    } else if (key === '--skip-macos') {
      args.skipMacos = true;
    } else if (key === '--dmg-only') {
      args.dmgOnly = true;
    } else {
      throw new Error(`Unknown argument: ${key}`);
    }
  }
  return args;
}

function run(command, args, options = {}) {
  const result = spawnSync(command, args, {
    cwd: options.cwd,
    encoding: 'utf8',
    stdio: options.capture ? ['ignore', 'pipe', 'pipe'] : 'inherit',
  });
  if (result.error) {
    throw result.error;
  }
  if (result.status !== 0) {
    throw new Error(
      `${command} failed (${result.status}): ${result.stderr || result.stdout || 'no output'}`
    );
  }
  return result.stdout || '';
}

function requireFile(path, label) {
  if (!existsSync(path) || !statSync(path).isFile()) {
    throw new Error(`Missing ${label}: ${path}`);
  }
}

function requireMagic(path, expected, label) {
  const bytes = readFileSync(path).subarray(0, expected.length);
  if (!bytes.equals(Buffer.from(expected))) {
    throw new Error(`${label} has an unexpected binary format: ${path}`);
  }
}

function sha256(path) {
  const hash = createHash('sha256');
  const fd = openSync(path, 'r');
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

function manifestEntry(path, platform, architecture, format) {
  return {
    file: basename(path),
    platform,
    architecture,
    format,
    bytes: statSync(path).size,
    sha256: sha256(path),
  };
}

function writeManifest(distDir, entries, version, manifestName = 'release-manifest.json') {
  const manifest = {
    schemaVersion: 1,
    application: APP_NAME,
    version,
    tag: `v${version}`,
    generatedAt: new Date().toISOString(),
    artifacts: entries,
    linuxCompatibility: TOP_TEN_LINUX_DISTROS,
  };
  writeFileSync(join(distDir, manifestName), `${JSON.stringify(manifest, null, 2)}\n`);
}

function readVersion() {
  const project = readFileSync(resolve('lotm_vertical_slice/project.godot'), 'utf8');
  const match = project.match(/^config\/version="([^"]+)"/m);
  if (!match) {
    throw new Error('lotm_vertical_slice/project.godot has no config/version');
  }
  return match[1];
}

function findMacExecutable(appDir) {
  const plistPath = join(appDir, 'Contents/Info.plist');
  requireFile(plistPath, 'macOS app Info.plist');
  const plist = readFileSync(plistPath, 'utf8');
  const match = plist.match(/<key>CFBundleExecutable<\/key>\s*<string>([^<]+)<\/string>/);
  const executableName = match ? match[1] : '';
  const executable = join(appDir, 'Contents/MacOS', executableName);
  requireFile(executable, 'macOS app executable');
  return executable;
}

function packageMacDmg(appDir, distDir, outputPath) {
  const stagingDir = mkdtempSync(join(tmpdir(), 'taros-dmg-'));
  let rawIso = '';
  try {
    copyDirectory(appDir, join(stagingDir, MAC_APP_NAME));
    symlinkSync('/Applications', join(stagingDir, 'Applications'));
    if (process.platform === 'darwin') {
      run('hdiutil', [
        'create',
        '-volname',
        'Legends of the Taros',
        '-srcfolder',
        stagingDir,
        '-ov',
        '-format',
        'UDZO',
        outputPath,
      ]);
    } else {
      const dmgTool = process.env.DMG_TOOL;
      if (!dmgTool) {
        throw new Error('DMG creation requires macOS hdiutil or DMG_TOOL');
      }
      rawIso = join(dirname(stagingDir), `${basename(stagingDir)}.raw.iso`);
      run('genisoimage', [
        '-V',
        'Legends of the Taros',
        '-D',
        '-R',
        '-apple',
        '-no-pad',
        '-o',
        rawIso,
        stagingDir,
      ]);
      run(dmgTool, [rawIso, outputPath]);
      rmSync(rawIso, { force: true });
    }
  } finally {
    if (rawIso) {
      rmSync(rawIso, { force: true });
    }
    rmSync(stagingDir, { recursive: true, force: true });
  }
}

function copyDirectory(source, destination) {
  mkdirSync(destination, { recursive: true });
  for (const entry of readdirSync(source, { withFileTypes: true })) {
    const sourcePath = join(source, entry.name);
    const destinationPath = join(destination, entry.name);
    if (entry.isDirectory()) {
      copyDirectory(sourcePath, destinationPath);
    } else if (entry.isSymbolicLink()) {
      symlinkSync(readlinkSync(sourcePath), destinationPath);
    } else {
      copyFileSync(sourcePath, destinationPath);
    }
  }
}

function extractAppTar(appTar, destination) {
  requireFile(appTar, 'macOS app tar');
  mkdirSync(destination, { recursive: true });
  run('tar', ['-xf', appTar, '-C', destination]);
}

function packageAll(buildDir, distDir, version, options = {}) {
  const skipMacos = Boolean(options.skipMacos);
  const manifestName = options.manifestName || 'release-manifest.json';
  mkdirSync(distDir, { recursive: true });
  const windowsExe = join(buildDir, 'windows', `${APP_NAME}.exe`);
  const linuxBinary = join(buildDir, 'linux', `${APP_NAME}.x86_64`);

  requireFile(windowsExe, 'Windows executable');
  requireFile(linuxBinary, 'Linux executable');
  requireMagic(windowsExe, [0x4d, 0x5a], 'Windows executable');
  requireMagic(linuxBinary, [0x7f, 0x45, 0x4c, 0x46], 'Linux executable');

  let macAppDir = '';
  if (!skipMacos) {
    macAppDir = join(buildDir, 'macos', MAC_APP_NAME);
    const macExecutable = findMacExecutable(macAppDir);
    requireMagic(macExecutable, [0xca, 0xfe, 0xba, 0xbe], 'macOS universal executable');
  }

  chmodSync(linuxBinary, 0o755);
  const prefix = `${APP_NAME}-v${version}`;
  const windowsPackage = join(distDir, `${prefix}-Windows-x64.exe`);
  const windowsZip = join(distDir, `${prefix}-Windows-x64.zip`);
  const linuxTar = join(distDir, `${prefix}-Linux-x86_64.tar.gz`);

  copyFileSync(windowsExe, windowsPackage);
  run('zip', ['-j', '-9', windowsZip, windowsPackage], { cwd: distDir });
  run('tar', ['-C', join(buildDir, 'linux'), '-czf', linuxTar, basename(linuxBinary)]);

  const entries = [
    manifestEntry(windowsPackage, 'windows', 'x64', 'exe'),
    manifestEntry(windowsZip, 'windows', 'x64', 'zip'),
    manifestEntry(linuxTar, 'linux', 'x86_64', 'tar.gz'),
  ];

  if (!skipMacos) {
    const macZip = join(distDir, `${prefix}-macOS-Universal.zip`);
    const macTar = join(distDir, `${prefix}-macOS-Universal.tar`);
    run('zip', ['-qry', '-9', macZip, MAC_APP_NAME], { cwd: join(buildDir, 'macos') });
    run('tar', ['-C', join(buildDir, 'macos'), '-cf', macTar, MAC_APP_NAME]);
    entries.splice(2, 0, manifestEntry(macZip, 'macos', 'arm64+x86_64', 'zip'));
  }

  writeManifest(distDir, entries, version, manifestName);
}

function packageDmgOnly(appTar, distDir, version) {
  mkdirSync(distDir, { recursive: true });
  const extractionDir = mkdtempSync(join(tmpdir(), 'taros-app-'));
  try {
    extractAppTar(appTar, extractionDir);
    const appDir = join(extractionDir, MAC_APP_NAME);
    const macExecutable = findMacExecutable(appDir);
    requireMagic(macExecutable, [0xca, 0xfe, 0xba, 0xbe], 'macOS universal executable');
    const dmgPath = join(distDir, `${APP_NAME}-v${version}-macOS-Universal.dmg`);
    packageMacDmg(appDir, distDir, dmgPath);
    requireFile(dmgPath, 'macOS DMG');

    const manifestPath = join(distDir, 'release-manifest.json');
    const manifest = existsSync(manifestPath)
      ? JSON.parse(readFileSync(manifestPath, 'utf8'))
      : {
          schemaVersion: 1,
          application: APP_NAME,
          version,
          tag: `v${version}`,
          generatedAt: new Date().toISOString(),
          artifacts: [],
          linuxCompatibility: TOP_TEN_LINUX_DISTROS,
        };
    manifest.version = version;
    manifest.tag = `v${version}`;
    manifest.generatedAt = new Date().toISOString();
    manifest.artifacts = manifest.artifacts.filter((entry) => entry.file !== basename(dmgPath));
    manifest.artifacts.push(manifestEntry(dmgPath, 'macos', 'arm64+x86_64', 'dmg'));
    writeFileSync(manifestPath, `${JSON.stringify(manifest, null, 2)}\n`);
  } finally {
    rmSync(extractionDir, { recursive: true, force: true });
  }
}

const args = parseArgs(process.argv.slice(2));
const buildDir = resolve(args.buildDir);
const distDir = resolve(args.distDir);
const version = readVersion();

if (args.dmgOnly) {
  packageDmgOnly(resolve(args.appTar), distDir, version);
} else {
  packageAll(buildDir, distDir, version, {
    skipMacos: args.skipMacos,
    manifestName: args.manifestName,
  });
}

console.log(`Packaged ${APP_NAME} ${version} into ${distDir}`);
