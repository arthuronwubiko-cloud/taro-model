#!/usr/bin/env node
import assert from 'node:assert/strict';
import { setTestMemoryStore } from '../api/_lib/auth.js';
import registerHandler from '../api/auth/register.js';
import loginHandler from '../api/auth/login.js';
import meHandler from '../api/auth/me.js';
import logoutHandler from '../api/auth/logout.js';
import savesHandler from '../api/saves.js';
import deviceStartHandler from '../api/auth/device/start.js';
import deviceApproveHandler from '../api/auth/device/approve.js';
import devicePollHandler from '../api/auth/device/poll.js';

process.env.TAROS_AUTH_SECRET = 'test_secret_0123456789abcdef0123456789abcdef';

function mockReq({ method = 'GET', url = '/', headers = {}, body = undefined } = {}) {
  return { method, url, headers, body };
}

function mockRes() {
  const headers = {};
  let rawBody = '';
  return {
    statusCode: 200,
    setHeader(k, v) {
      headers[k.toLowerCase()] = v;
    },
    end(str = '') {
      rawBody = String(str);
    },
    getHeaders() {
      return headers;
    },
    json() {
      return JSON.parse(rawBody || '{}');
    },
  };
}

async function run() {
  const store = new Map();
  setTestMemoryStore(store);

  // 1. Register new player
  const r1 = mockRes();
  await registerHandler(
    mockReq({
      method: 'POST',
      body: { username: 'DawnSeeker', email: 'seeker@taros.gg', password: 'Password123!' },
    }),
    r1
  );
  assert.equal(r1.statusCode, 201, 'register returns 201');
  const regData = r1.json();
  assert.equal(regData.user.username, 'DawnSeeker');
  assert.ok(regData.token, 'register issues Bearer token');
  const setCookie = r1.getHeaders()['set-cookie'];
  assert.ok(setCookie && setCookie.includes('taros_session='), 'register sets HttpOnly session cookie');

  // 2. Reject duplicate registration
  const rDup = mockRes();
  await registerHandler(
    mockReq({
      method: 'POST',
      body: { username: 'OtherName', email: 'SEEKER@taros.gg', password: 'Password123!' },
    }),
    rDup
  );
  assert.equal(rDup.statusCode, 409, 'duplicate email returns 409');

  // 3. Reject wrong password
  const rBad = mockRes();
  await loginHandler(
    mockReq({
      method: 'POST',
      body: { email: 'seeker@taros.gg', password: 'WrongPassword!' },
    }),
    rBad
  );
  assert.equal(rBad.statusCode, 401, 'wrong password returns 401');

  // 4. Login with valid credentials
  const rLogin = mockRes();
  await loginHandler(
    mockReq({
      method: 'POST',
      body: { email: 'seeker@taros.gg', password: 'Password123!' },
    }),
    rLogin
  );
  assert.equal(rLogin.statusCode, 200, 'login returns 200');
  const loginToken = rLogin.json().token;
  assert.ok(loginToken);

  // 5. Session check via cookie & Bearer token
  const rMeCookie = mockRes();
  await meHandler(mockReq({ method: 'GET', headers: { cookie: setCookie.split(';')[0] } }), rMeCookie);
  assert.equal(rMeCookie.json().authenticated, true, 'cookie authenticates /api/auth/me');

  const rMeBearer = mockRes();
  await meHandler(mockReq({ method: 'GET', headers: { authorization: `Bearer ${loginToken}` } }), rMeBearer);
  assert.equal(rMeBearer.json().user.username, 'DawnSeeker', 'Bearer token authenticates /api/auth/me');

  // 6. Cloud save upload & download (authenticated) + unauthenticated rejection
  const rUnauth = mockRes();
  await savesHandler(mockReq({ method: 'GET', url: '/api/saves?slot=1' }), rUnauth);
  assert.equal(rUnauth.statusCode, 401, 'unauthenticated save access returns 401');

  const rSavePost = mockRes();
  await savesHandler(
    mockReq({
      method: 'POST',
      headers: { authorization: `Bearer ${loginToken}` },
      body: {
        slot: 1,
        gameVersion: '1.8.1',
        summary: { characterName: 'DawnSeeker', pathway: 'Seer', level: 12 },
        data: { hp: 160, gold: 450 },
      },
    }),
    rSavePost
  );
  assert.equal(rSavePost.statusCode, 200, 'authenticated save upload returns 200');

  const rSaveGet = mockRes();
  await savesHandler(
    mockReq({
      method: 'GET',
      url: '/api/saves?slot=1',
      headers: { authorization: `Bearer ${loginToken}` },
    }),
    rSaveGet
  );
  assert.equal(rSaveGet.statusCode, 200);
  assert.equal(rSaveGet.json().found, true);
  assert.equal(rSaveGet.json().save.data.gold, 450);

  // 7. Minecraft-style Device Sign-In flow (start -> pending -> approve -> approved -> consumed)
  const rDevStart = mockRes();
  await deviceStartHandler(mockReq({ method: 'POST', headers: { host: 'taro-model.vercel.app' } }), rDevStart);
  assert.equal(rDevStart.statusCode, 200);
  const devCode = rDevStart.json().code;
  assert.match(devCode, /^[A-Z0-9]{4}-[A-Z0-9]{4}$/, 'device code has XXXX-XXXX format');

  const rPoll1 = mockRes();
  await devicePollHandler(mockReq({ method: 'GET', url: `/api/auth/device/poll?code=${devCode}` }), rPoll1);
  assert.equal(rPoll1.json().status, 'pending', 'unapproved code polls as pending');

  const rApprove = mockRes();
  await deviceApproveHandler(
    mockReq({
      method: 'POST',
      headers: { authorization: `Bearer ${loginToken}` },
      body: { code: devCode },
    }),
    rApprove
  );
  assert.equal(rApprove.statusCode, 200, 'authenticated user approves device code');

  const rPoll2 = mockRes();
  await devicePollHandler(mockReq({ method: 'GET', url: `/api/auth/device/poll?code=${devCode}` }), rPoll2);
  assert.equal(rPoll2.json().status, 'approved', 'desktop app receives approved status');
  assert.ok(rPoll2.json().token, 'desktop app receives Bearer token');
  assert.equal(rPoll2.json().user.username, 'DawnSeeker', 'desktop app receives user profile');

  const rPoll3 = mockRes();
  await devicePollHandler(mockReq({ method: 'GET', url: `/api/auth/device/poll?code=${devCode}` }), rPoll3);
  assert.equal(rPoll3.json().status, 'consumed', 'code cannot be replayed after consumption');

  // 8. Logout clears cookie
  const rOut = mockRes();
  await logoutHandler(mockReq({ method: 'POST' }), rOut);
  assert.equal(rOut.statusCode, 200);
  assert.ok(rOut.getHeaders()['set-cookie'].includes('Max-Age=0'));

  setTestMemoryStore(null);
  console.log('AUTH, DEVICE SIGN-IN & CLOUD SAVES API TESTS PASSED (8/8 scenarios).');
}

run().catch((err) => {
  console.error('AUTH API TEST FAILED:', err);
  process.exit(1);
});
