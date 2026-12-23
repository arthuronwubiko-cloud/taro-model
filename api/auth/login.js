import {
  buildSessionCookie,
  emailHash,
  isValidEmail,
  normalizeEmail,
  publicUserView,
  readJsonBody,
  readPrivateJson,
  sendJson,
  signSessionToken,
  verifyPassword,
} from '../_lib/auth.js';

export default async function handler(req, res) {
  if (req.method !== 'POST') {
    return sendJson(res, 405, { error: 'Method not allowed' });
  }
  let body;
  try {
    body = await readJsonBody(req, 16384);
  } catch {
    return sendJson(res, 400, { error: 'Invalid JSON request body.' });
  }

  const email = normalizeEmail(body.email);
  const password = String(body.password || '');
  if (!isValidEmail(email) || password.length < 1) {
    return sendJson(res, 400, { error: 'Email and password are required.' });
  }

  try {
    const user = await readPrivateJson(`users/${emailHash(email)}.json`);
    if (!user || !verifyPassword(password, user.passwordHash)) {
      return sendJson(res, 401, { error: 'Invalid email or password.' });
    }
    const token = signSessionToken(user);
    return sendJson(
      res,
      200,
      { user: publicUserView(user), token },
      { 'Set-Cookie': buildSessionCookie(token) }
    );
  } catch (err) {
    console.error('[api/auth/login] failed:', err?.message || err);
    return sendJson(res, 500, { error: 'Unable to sign in right now.' });
  }
}
