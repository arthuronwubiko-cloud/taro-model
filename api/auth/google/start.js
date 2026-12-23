import crypto from 'node:crypto';
import { normalizeDeviceCode } from '../device/approve.js';

function signOAuthState(payload) {
  const secret = process.env.TAROS_AUTH_SECRET || process.env.BLOB_READ_WRITE_TOKEN || 'dev';
  const body = Buffer.from(JSON.stringify(payload)).toString('base64url');
  const sig = crypto.createHmac('sha256', secret).update(body).digest('base64url');
  return `${body}.${sig}`;
}

export default async function handler(req, res) {
  const url = new URL(req.url || '/api/auth/google/start', 'http://localhost');
  const deviceCode = normalizeDeviceCode(url.searchParams.get('code'));
  const clientId = String(process.env.GOOGLE_CLIENT_ID || '').trim();
  const clientSecret = String(process.env.GOOGLE_CLIENT_SECRET || '').trim();

  if (!clientId || !clientSecret) {
    const qs = deviceCode ? `?code=${encodeURIComponent(deviceCode)}&google=unconfigured` : '?google=unconfigured';
    res.statusCode = 302;
    res.setHeader('Location', `/account${qs}`);
    res.end();
    return;
  }

  const proto = String(req.headers['x-forwarded-proto'] || 'https');
  const host = String(req.headers['x-forwarded-host'] || req.headers.host || 'taro-model.vercel.app');
  const redirectUri = `${proto}://${host}/api/auth/google/callback`;

  const state = signOAuthState({
    nonce: crypto.randomBytes(8).toString('hex'),
    deviceCode,
    exp: Date.now() + 10 * 60 * 1000,
  });

  const googleAuthUrl = new URL('https://accounts.google.com/o/oauth2/v2/auth');
  googleAuthUrl.searchParams.set('client_id', clientId);
  googleAuthUrl.searchParams.set('redirect_uri', redirectUri);
  googleAuthUrl.searchParams.set('response_type', 'code');
  googleAuthUrl.searchParams.set('scope', 'openid email profile');
  googleAuthUrl.searchParams.set('prompt', 'select_account');
  googleAuthUrl.searchParams.set('state', state);

  res.statusCode = 302;
  res.setHeader('Location', googleAuthUrl.toString());
  res.end();
}
