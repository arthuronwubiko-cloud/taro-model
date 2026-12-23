import crypto from 'node:crypto';
import {
  buildSessionCookie,
  emailHash,
  normalizeEmail,
  publicUserView,
  readPrivateJson,
  signSessionToken,
  writePrivateJson,
} from '../../_lib/auth.js';

function verifyOAuthState(stateStr) {
  const parts = String(stateStr || '').split('.');
  if (parts.length !== 2) return null;
  const [body, sig] = parts;
  const secret = process.env.TAROS_AUTH_SECRET || process.env.BLOB_READ_WRITE_TOKEN || 'dev';
  const expected = crypto.createHmac('sha256', secret).update(body).digest('base64url');
  const a = Buffer.from(sig);
  const b = Buffer.from(expected);
  if (a.length !== b.length || !crypto.timingSafeEqual(a, b)) return null;
  try {
    const parsed = JSON.parse(Buffer.from(body, 'base64url').toString('utf8'));
    if (!parsed || Date.now() > Number(parsed.exp || 0)) return null;
    return parsed;
  } catch {
    return null;
  }
}

export default async function handler(req, res) {
  const url = new URL(req.url || '/api/auth/google/callback', 'http://localhost');
  const authCode = url.searchParams.get('code');
  const stateParam = url.searchParams.get('state');
  const errParam = url.searchParams.get('error');

  if (errParam || !authCode || !stateParam) {
    res.statusCode = 302;
    res.setHeader('Location', '/account?google_error=cancelled');
    res.end();
    return;
  }

  const state = verifyOAuthState(stateParam);
  if (!state) {
    res.statusCode = 302;
    res.setHeader('Location', '/account?google_error=invalid_state');
    res.end();
    return;
  }

  const clientId = String(process.env.GOOGLE_CLIENT_ID || '').trim();
  const clientSecret = String(process.env.GOOGLE_CLIENT_SECRET || '').trim();
  const proto = String(req.headers['x-forwarded-proto'] || 'https');
  const host = String(req.headers['x-forwarded-host'] || req.headers.host || 'taro-model.vercel.app');
  const redirectUri = `${proto}://${host}/api/auth/google/callback`;

  try {
    const tokenResp = await fetch('https://oauth2.googleapis.com/token', {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({
        code: authCode,
        client_id: clientId,
        client_secret: clientSecret,
        redirect_uri: redirectUri,
        grant_type: 'authorization_code',
      }),
    });
    const tokenJson = await tokenResp.json();
    if (!tokenResp.ok || !tokenJson.access_token) {
      throw new Error('Google token exchange failed');
    }

    const userResp = await fetch('https://openidconnect.googleapis.com/v1/userinfo', {
      headers: { Authorization: `Bearer ${tokenJson.access_token}` },
    });
    const profile = await userResp.json();
    const email = normalizeEmail(profile.email);
    if (!userResp.ok || !email) {
      throw new Error('Google profile lookup failed');
    }

    const userPath = `users/${emailHash(email)}.json`;
    let user = await readPrivateJson(userPath);
    const displayName = String(profile.name || email.split('@')[0]).trim().slice(0, 28) || 'Adventurer';
    if (!user) {
      user = {
        id: `taros_${crypto.randomUUID().replace(/-/g, '')}`,
        username: displayName,
        email,
        provider: 'google',
        googleSub: String(profile.sub || ''),
        avatarUrl: String(profile.picture || ''),
        createdAt: new Date().toISOString(),
      };
    } else {
      user.provider = 'google';
      user.googleSub = String(profile.sub || user.googleSub || '');
      if (profile.picture) user.avatarUrl = String(profile.picture);
    }
    await writePrivateJson(userPath, user);

    const sessionToken = signSessionToken(user);
    let redirectTarget = '/account?connected=google';

    // If initiated from the downloaded desktop/VR game, approve its device code immediately!
    if (state.deviceCode) {
      const devPath = `devices/${state.deviceCode}.json`;
      const devRec = await readPrivateJson(devPath);
      if (devRec && Date.now() <= Number(devRec.expiresAt || 0) && devRec.status === 'pending') {
        devRec.status = 'approved';
        devRec.approvedAt = new Date().toISOString();
        devRec.token = signSessionToken(user);
        devRec.user = publicUserView(user);
        await writePrivateJson(devPath, devRec);
        redirectTarget = `/account?device_approved=1&code=${encodeURIComponent(state.deviceCode)}`;
      }
    }

    res.statusCode = 302;
    res.setHeader('Set-Cookie', buildSessionCookie(sessionToken));
    res.setHeader('Location', redirectTarget);
    res.end();
  } catch (err) {
    console.error('[api/auth/google/callback] failed:', err?.message || err);
    res.statusCode = 302;
    res.setHeader('Location', '/account?google_error=exchange_failed');
    res.end();
  }
}
