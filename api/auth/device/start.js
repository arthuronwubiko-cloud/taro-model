import crypto from 'node:crypto';
import { readPrivateJson, sendJson, writePrivateJson } from '../../_lib/auth.js';

const DEVICE_TTL_MS = 10 * 60 * 1000; // 10 minutes
const ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

function generateDeviceCode() {
  const bytes = crypto.randomBytes(8);
  let out = '';
  for (let i = 0; i < 8; i++) {
    if (i === 4) out += '-';
    out += ALPHABET[bytes[i] % ALPHABET.length];
  }
  return out;
}

export default async function handler(req, res) {
  if (req.method !== 'POST') {
    return sendJson(res, 405, { error: 'Method not allowed' });
  }
  const proto = String(req.headers['x-forwarded-proto'] || 'https');
  const host = String(req.headers['x-forwarded-host'] || req.headers.host || 'taro-model.vercel.app');
  const baseUrl = `${proto}://${host}`;

  try {
    let code = generateDeviceCode();
    // Ensure uniqueness
    const existing = await readPrivateJson(`devices/${code}.json`);
    if (existing) code = generateDeviceCode();

    const record = {
      code,
      status: 'pending',
      createdAt: new Date().toISOString(),
      expiresAt: Date.now() + DEVICE_TTL_MS,
      token: null,
      user: null,
    };
    await writePrivateJson(`devices/${code}.json`, record);

    return sendJson(res, 200, {
      code,
      verificationUrl: `${baseUrl}/account?code=${encodeURIComponent(code)}`,
      googleUrl: `${baseUrl}/api/auth/google/start?code=${encodeURIComponent(code)}`,
      expiresInSec: 600,
      pollIntervalSec: 3,
    });
  } catch (err) {
    console.error('[api/auth/device/start] failed:', err?.message || err);
    return sendJson(res, 500, { error: 'Unable to start device sign-in.' });
  }
}
