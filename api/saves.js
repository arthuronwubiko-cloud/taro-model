import {
  extractTokenFromRequest,
  readJsonBody,
  readPrivateJson,
  sendJson,
  verifySessionToken,
  writePrivateJson,
} from './_lib/auth.js';

const MAX_SAVE_BYTES = 512 * 1024; // 512 KB per save slot

function parseSlot(raw) {
  const n = Number.parseInt(String(raw || '1'), 10);
  if (!Number.isInteger(n) || n < 1 || n > 3) return null;
  return n;
}

export default async function handler(req, res) {
  const token = extractTokenFromRequest(req);
  const claims = verifySessionToken(token);
  if (!claims) {
    return sendJson(res, 401, { error: 'Sign in required to access cloud saves.' });
  }

  if (req.method === 'GET') {
    const url = new URL(req.url || '/api/saves', 'http://localhost');
    const slot = parseSlot(url.searchParams.get('slot') || '1');
    if (!slot) {
      return sendJson(res, 400, { error: 'Save slot must be 1, 2, or 3.' });
    }
    try {
      const saveRecord = await readPrivateJson(`saves/${claims.sub}/slot_${slot}.json`);
      return sendJson(res, 200, { slot, found: Boolean(saveRecord), save: saveRecord });
    } catch (err) {
      console.error('[api/saves GET] failed:', err?.message || err);
      return sendJson(res, 500, { error: 'Unable to load cloud save.' });
    }
  }

  if (req.method === 'POST') {
    let body;
    try {
      body = await readJsonBody(req, MAX_SAVE_BYTES);
    } catch (err) {
      const status = err?.message === 'PAYLOAD_TOO_LARGE' ? 413 : 400;
      return sendJson(res, status, { error: 'Invalid or oversized cloud save payload (max 512 KB).' });
    }
    const slot = parseSlot(body.slot || 1);
    if (!slot) {
      return sendJson(res, 400, { error: 'Save slot must be 1, 2, or 3.' });
    }
    if (!body.data || typeof body.data !== 'object') {
      return sendJson(res, 400, { error: 'Missing save data object.' });
    }
    try {
      const record = {
        slot,
        ownerId: claims.sub,
        updatedAt: new Date().toISOString(),
        gameVersion: String(body.gameVersion || '1.8.1').slice(0, 32),
        summary: {
          characterName: String(body.summary?.characterName || claims.username).slice(0, 40),
          pathway: String(body.summary?.pathway || 'Unawakened Mortal').slice(0, 48),
          level: Math.max(1, Math.min(999, Number.parseInt(String(body.summary?.level || 1), 10) || 1)),
        },
        data: body.data,
      };
      await writePrivateJson(`saves/${claims.sub}/slot_${slot}.json`, record);
      return sendJson(res, 200, { ok: true, slot, updatedAt: record.updatedAt });
    } catch (err) {
      console.error('[api/saves POST] failed:', err?.message || err);
      return sendJson(res, 500, { error: 'Unable to upload cloud save.' });
    }
  }

  return sendJson(res, 405, { error: 'Method not allowed' });
}
