import crypto from 'node:crypto';
import {
  buildSessionCookie,
  emailHash,
  hashPassword,
  isValidEmail,
  isValidUsername,
  normalizeEmail,
  publicUserView,
  readJsonBody,
  readPrivateJson,
  sendJson,
  signSessionToken,
  writePrivateJson,
} from '../_lib/auth.js';

export default async function handler(req, res) {
  if (req.method !== 'POST') {
    return sendJson(res, 405, { error: 'Method not allowed' });
  }
  let body;
  try {
    body = await readJsonBody(req, 16384);
  } catch (err) {
    const status = err?.message === 'PAYLOAD_TOO_LARGE' ? 413 : 400;
    return sendJson(res, status, { error: 'Invalid JSON request body.' });
  }

  const username = String(body.username || '').trim();
  const email = normalizeEmail(body.email);
  const password = String(body.password || '');

  if (!isValidUsername(username)) {
    return sendJson(res, 400, { error: 'Display name must be 3–28 characters (letters, numbers, spaces, _ or -).' });
  }
  if (!isValidEmail(email)) {
    return sendJson(res, 400, { error: 'Please enter a valid email address.' });
  }
  if (password.length < 8 || password.length > 128) {
    return sendJson(res, 400, { error: 'Password must be between 8 and 128 characters.' });
  }

  const userPath = `users/${emailHash(email)}.json`;
  try {
    const existing = await readPrivateJson(userPath);
    if (existing) {
      return sendJson(res, 409, { error: 'An account with this email already exists.' });
    }

    const user = {
      id: `taros_${crypto.randomUUID().replace(/-/g, '')}`,
      username,
      email,
      passwordHash: hashPassword(password),
      createdAt: new Date().toISOString(),
    };
    await writePrivateJson(userPath, user);

    const token = signSessionToken(user);
    return sendJson(
      res,
      201,
      { user: publicUserView(user), token },
      { 'Set-Cookie': buildSessionCookie(token) }
    );
  } catch (err) {
    console.error('[api/auth/register] failed:', err?.message || err);
    return sendJson(res, 500, { error: 'Unable to create account right now.' });
  }
}
