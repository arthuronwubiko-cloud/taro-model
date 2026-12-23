import {
  extractTokenFromRequest,
  readJsonBody,
  readPrivateJson,
  sendJson,
  signSessionToken,
  verifySessionToken,
  writePrivateJson,
} from '../../_lib/auth.js';

export function normalizeDeviceCode(raw) {
  const clean = String(raw || '').trim().toUpperCase().replace(/[^A-Z0-9]/g, '');
  if (clean.length !== 8) return '';
  return `${clean.slice(0, 4)}-${clean.slice(4)}`;
}

export default async function handler(req, res) {
  if (req.method !== 'POST') {
    return sendJson(res, 405, { error: 'Method not allowed' });
  }
  const token = extractTokenFromRequest(req);
  const claims = verifySessionToken(token);
  if (!claims) {
    return sendJson(res, 401, { error: 'Please sign in first before linking the game app.' });
  }

  let body;
  try {
    body = await readJsonBody(req, 4096);
  } catch {
    return sendJson(res, 400, { error: 'Invalid JSON request body.' });
  }

  const code = normalizeDeviceCode(body.code);
  if (!code) {
    return sendJson(res, 400, { error: 'Invalid sign-in code format (expected XXXX-XXXX).' });
  }

  try {
    const record = await readPrivateJson(`devices/${code}.json`);
    if (!record) {
      return sendJson(res, 404, { error: 'Sign-in code not found or expired.' });
    }
    if (Date.now() > Number(record.expiresAt || 0)) {
      return sendJson(res, 410, { error: 'Sign-in code expired. Please request a new code in the game.' });
    }
    if (record.status === 'consumed') {
      return sendJson(res, 409, { error: 'This sign-in code was already used.' });
    }

    const user = {
      id: claims.sub,
      username: claims.username,
      email: claims.email,
    };
    const appToken = signSessionToken(user);
    record.status = 'approved';
    record.approvedAt = new Date().toISOString();
    record.token = appToken;
    record.user = user;
    await writePrivateJson(`devices/${code}.json`, record);

    return sendJson(res, 200, { ok: true, code, user });
  } catch (err) {
    console.error('[api/auth/device/approve] failed:', err?.message || err);
    return sendJson(res, 500, { error: 'Unable to approve sign-in code right now.' });
  }
}
