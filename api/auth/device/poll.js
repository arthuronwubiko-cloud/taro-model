import { readPrivateJson, sendJson, writePrivateJson } from '../../_lib/auth.js';
import { normalizeDeviceCode } from './approve.js';

export default async function handler(req, res) {
  if (req.method !== 'GET') {
    return sendJson(res, 405, { error: 'Method not allowed' });
  }
  const url = new URL(req.url || '/api/auth/device/poll', 'http://localhost');
  const code = normalizeDeviceCode(url.searchParams.get('code'));
  if (!code) {
    return sendJson(res, 400, { error: 'Missing or invalid device code.' });
  }

  try {
    const record = await readPrivateJson(`devices/${code}.json`);
    if (!record) {
      return sendJson(res, 404, { status: 'not_found' });
    }
    if (Date.now() > Number(record.expiresAt || 0)) {
      return sendJson(res, 200, { status: 'expired' });
    }
    if (record.status === 'approved' && record.token && record.user) {
      const result = { status: 'approved', token: record.token, user: record.user };
      record.status = 'consumed';
      record.token = null;
      await writePrivateJson(`devices/${code}.json`, record);
      return sendJson(res, 200, result);
    }
    return sendJson(res, 200, { status: record.status || 'pending' });
  } catch (err) {
    console.error('[api/auth/device/poll] failed:', err?.message || err);
    return sendJson(res, 500, { error: 'Unable to poll sign-in status.' });
  }
}
