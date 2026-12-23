import { extractTokenFromRequest, sendJson, verifySessionToken } from '../_lib/auth.js';

export default async function handler(req, res) {
  if (req.method !== 'GET') {
    return sendJson(res, 405, { error: 'Method not allowed' });
  }
  const token = extractTokenFromRequest(req);
  const claims = verifySessionToken(token);
  if (!claims) {
    return sendJson(res, 200, { authenticated: false, user: null });
  }
  return sendJson(res, 200, {
    authenticated: true,
    user: {
      id: claims.sub,
      username: claims.username,
      email: claims.email,
    },
  });
}
