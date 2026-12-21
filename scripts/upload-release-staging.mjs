#!/usr/bin/env node
import { createReadStream, existsSync, statSync } from 'node:fs';
import http from 'node:http';
import https from 'node:https';
import { basename } from 'node:path';

const REQUIRED_ENV = ['GH_TOKEN', 'GH_REPO', 'STAGING_TAG', 'GITHUB_SHA', 'APP_VERSION', 'GITHUB_RUN_ID'];
for (const key of REQUIRED_ENV) {
  if (!process.env[key]?.trim()) {
    throw new Error(`Missing required environment variable: ${key}`);
  }
}

const files = process.argv.slice(2);
if (files.length === 0) {
  throw new Error('Usage: node scripts/upload-release-staging.mjs <file1> [file2 ...]');
}
for (const filePath of files) {
  if (!existsSync(filePath) || !statSync(filePath).isFile() || statSync(filePath).size <= 0) {
    throw new Error(`Missing or empty file for staging upload: ${filePath}`);
  }
}

const token = process.env.GH_TOKEN;
const repo = process.env.GH_REPO;
const stagingTag = process.env.STAGING_TAG;
const commitSha = process.env.GITHUB_SHA;
const appVersion = process.env.APP_VERSION;
const runId = process.env.GITHUB_RUN_ID;
const apiBase = (process.env.GH_API_URL || 'https://api.github.com').replace(/\/+$/, '');
const uploadBase = (process.env.GH_UPLOAD_URL || 'https://uploads.github.com').replace(/\/+$/, '');

function transportFor(urlObj) {
  return urlObj.protocol === 'http:' ? http : https;
}

function apiRequest(method, urlStr, bodyObj) {
  return new Promise((resolve, reject) => {
    const urlObj = new URL(urlStr);
    const payload = bodyObj === undefined ? null : Buffer.from(JSON.stringify(bodyObj));
    const headers = {
      Authorization: `Bearer ${token}`,
      Accept: 'application/vnd.github+json',
      'X-GitHub-Api-Version': '2022-11-28',
      'User-Agent': 'taro-model-ci',
    };
    if (payload) {
      headers['Content-Type'] = 'application/json';
      headers['Content-Length'] = String(payload.length);
    }
    const req = transportFor(urlObj).request(
      urlObj,
      { method, headers },
      (res) => {
        const chunks = [];
        res.on('data', (chunk) => chunks.push(chunk));
        res.on('end', () => {
          const text = Buffer.concat(chunks).toString('utf8');
          resolve({ status: res.statusCode || 0, text });
        });
      }
    );
    req.setTimeout(60 * 1000, () => {
      req.destroy(new Error(`API request timed out: ${method} ${urlStr}`));
    });
    req.on('error', reject);
    if (payload) req.write(payload);
    req.end();
  });
}

function uploadAssetStream(relId, filePath) {
  return new Promise((resolve, reject) => {
    const name = basename(filePath);
    const size = statSync(filePath).size;
    const urlObj = new URL(
      `${uploadBase}/repos/${repo}/releases/${relId}/assets?name=${encodeURIComponent(name)}`
    );
    const req = transportFor(urlObj).request(
      urlObj,
      {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${token}`,
          Accept: 'application/vnd.github+json',
          'X-GitHub-Api-Version': '2022-11-28',
          'User-Agent': 'taro-model-ci',
          'Content-Type': 'application/octet-stream',
          'Content-Length': String(size),
        },
      },
      (res) => {
        const chunks = [];
        res.on('data', (chunk) => chunks.push(chunk));
        res.on('end', () => {
          const text = Buffer.concat(chunks).toString('utf8');
          const status = res.statusCode || 0;
          if (status < 200 || status >= 300) {
            reject(new Error(`Upload failed (${status}) for ${name}: ${text.slice(0, 500)}`));
            return;
          }
          let id = '';
          try {
            const parsed = JSON.parse(text);
            id = parsed?.id ? String(parsed.id) : '';
          } catch {
            id = '';
          }
          resolve({ name, size, id });
        });
      }
    );
    const readStream = createReadStream(filePath);
    let settled = false;
    const fail = (err) => {
      if (settled) return;
      settled = true;
      readStream.destroy();
      req.destroy();
      reject(err);
    };
    req.setTimeout(15 * 60 * 1000, () => {
      fail(new Error(`Upload timed out for ${name}`));
    });
    readStream.on('error', fail);
    req.on('error', fail);
    readStream.pipe(req);
  });
}

async function getOrCreateStagingRelease() {
  let lastErr = null;
  for (let attempt = 1; attempt <= 4; attempt += 1) {
    const getRes = await apiRequest(
      'GET',
      `${apiBase}/repos/${repo}/releases/tags/${encodeURIComponent(stagingTag)}`
    );
    if (getRes.status >= 200 && getRes.status < 300) {
      const parsed = JSON.parse(getRes.text);
      if (parsed?.id) return String(parsed.id);
    } else if (getRes.status !== 404) {
      throw new Error(`Failed checking staging release (${getRes.status}): ${getRes.text.slice(0, 500)}`);
    }

    const createRes = await apiRequest('POST', `${apiBase}/repos/${repo}/releases`, {
      tag_name: stagingTag,
      target_commitish: commitSha,
      name: `CI Staging v${appVersion} ${commitSha.slice(0, 7)} (run ${runId})`,
      body: 'Temporary pre-release staging assets used by release.yml to bypass Actions artifact storage quota.',
      draft: false,
      prerelease: true,
    });
    if (createRes.status >= 200 && createRes.status < 300) {
      const created = JSON.parse(createRes.text);
      if (!created?.id) {
        throw new Error(`Created staging release missing id: ${createRes.text.slice(0, 500)}`);
      }
      return String(created.id);
    }
    if (createRes.status === 422 || createRes.status === 409) {
      lastErr = new Error(`Race creating staging release (${createRes.status}): ${createRes.text.slice(0, 500)}`);
      console.log(`Staging release ${stagingTag} creation raced (HTTP ${createRes.status}, attempt ${attempt}/4); retrying GET...`);
      await sleep(2000);
      continue;
    }
    throw new Error(`Failed creating staging release (${createRes.status}): ${createRes.text.slice(0, 500)}`);
  }
  throw lastErr || new Error(`Could not get or create staging release ${stagingTag}`);
}

async function deleteExistingAssetIfPresent(relId, name) {
  const listRes = await apiRequest('GET', `${apiBase}/repos/${repo}/releases/${relId}/assets?per_page=100`);
  if (listRes.status < 200 || listRes.status >= 300) {
    throw new Error(`Failed listing staging release assets (${listRes.status}): ${listRes.text.slice(0, 500)}`);
  }
  const assets = JSON.parse(listRes.text);
  const hit = Array.isArray(assets) ? assets.find((entry) => entry?.name === name) : null;
  if (!hit?.id) return;
  const delRes = await apiRequest('DELETE', `${apiBase}/repos/${repo}/releases/assets/${hit.id}`);
  if (delRes.status === 404) {
    return;
  }
  if (delRes.status < 200 || delRes.status >= 300) {
    throw new Error(`Failed deleting existing asset ${name} (${delRes.status}): ${delRes.text.slice(0, 500)}`);
  }
}

function sleep(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

async function uploadWithRetry(relId, filePath) {
  const name = basename(filePath);
  const size = statSync(filePath).size;
  let lastErr = null;
  for (let attempt = 1; attempt <= 3; attempt += 1) {
    try {
      await deleteExistingAssetIfPresent(relId, name);
      console.log(`Uploading ${name} (${size} bytes, attempt ${attempt}/3)...`);
      const uploaded = await uploadAssetStream(relId, filePath);
      console.log(`Uploaded ${uploaded.name} (${uploaded.size} bytes, asset id=${uploaded.id})`);
      return;
    } catch (err) {
      lastErr = err;
      console.error(`Attempt ${attempt}/3 failed for ${name}: ${err.message}`);
      if (attempt < 3) {
        await sleep(5000);
      }
    }
  }
  throw lastErr;
}

const relId = await getOrCreateStagingRelease();
console.log(`Staging release id=${relId} tag=${stagingTag}`);
for (const filePath of files) {
  await uploadWithRetry(relId, filePath);
}
