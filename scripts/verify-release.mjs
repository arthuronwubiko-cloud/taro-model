import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';

const root = resolve(process.cwd());
const project = readFileSync(resolve(root, 'lotm_vertical_slice/project.godot'), 'utf8');
const presets = readFileSync(resolve(root, 'lotm_vertical_slice/export_presets.cfg'), 'utf8');

function requireMatch(pattern, label) {
  if (!pattern.test(project) && !pattern.test(presets)) {
    throw new Error(`Missing release requirement: ${label}`);
  }
}

requireMatch(/config\/version="[^"]+"/, 'application version');
requireMatch(/name="Windows Desktop"/, 'Windows export preset');
requireMatch(/name="macOS"/, 'macOS export preset');
requireMatch(/name="Linux"/, 'Linux export preset');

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

console.log('Release readiness verification passed.');
