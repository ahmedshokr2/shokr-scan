// Shared settings for the deep-scan endpoints.
// Keep ALLOWED_TARGETS in step with .github/scan-targets.json in the repo:
// the workflow refuses anything not in that file, and this list refuses
// anything not listed here. Both must contain the same domains.
export const REPO = 'ahmedshokr2/shokr-scan';
export const WORKFLOW = 'deep-scan.yml';
export const BRANCH = 'main';
export const SUMMARY_PATH = 'scan-results/last-run.json';

// His own sites: they are listed in .github/scan-targets.json, so they skip the
// ownership check and can run the active tier directly.
export const OWNER_TARGETS = [
  'https://lecture-ai-ehf.pages.dev',
  'https://shokr-scan.pages.dev',
  'https://shokr-store.pages.dev',
  'https://shokr-tracker.vercel.app',
];

export const ALLOWED_TARGETS = OWNER_TARGETS;

export const MAX_DEEP_PER_HOUR = 3;

export function isOwnerTarget(target) {
  return OWNER_TARGETS.includes(target);
}

export function normalizeTarget(raw) {
  let value = String(raw || '').trim();
  if (!value) return null;
  if (!/^[a-z][a-z0-9+.-]*:\/\//i.test(value)) value = 'https://' + value;
  let url;
  try { url = new URL(value); } catch (e) { return null; }
  if (url.protocol !== 'http:' && url.protocol !== 'https:') return null;
  url.hash = '';
  const path = url.pathname === '/' ? '' : url.pathname.replace(/\/$/, '');
  return url.protocol + '//' + url.host.toLowerCase() + path;
}

export function json(obj, status = 200) {
  return new Response(JSON.stringify(obj), {
    status,
    headers: { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' },
  });
}

export function sameCode(a, b) {
  const x = String(a || '');
  const y = String(b || '');
  if (!x || !y || x.length !== y.length) return false;
  let out = 0;
  for (let i = 0; i < x.length; i++) out |= x.charCodeAt(i) ^ y.charCodeAt(i);
  return out === 0;
}

export async function gh(env, path, init = {}) {
  if (!env.GITHUB_TOKEN) return { ok: false, status: 0, data: null, missingToken: true };
  const res = await fetch('https://api.github.com' + path, {
    ...init,
    headers: {
      authorization: 'Bearer ' + env.GITHUB_TOKEN,
      accept: 'application/vnd.github+json',
      'x-github-api-version': '2022-11-28',
      'user-agent': 'shokr-scan',
      'content-type': 'application/json',
      ...(init.headers || {}),
    },
  });
  const text = await res.text();
  let data = null;
  try { data = text ? JSON.parse(text) : null; } catch (e) { data = null; }
  return { ok: res.ok, status: res.status, data };
}

// Best-effort per-colo counter (in-memory plus the colo cache).
const hits = new Map();
export async function bump(ip, limit, windowSec) {
  const now = Date.now();
  const windowMs = windowSec * 1000;
  const list = (hits.get(ip) || []).filter((t) => now - t < windowMs);
  if (list.length >= limit) { hits.set(ip, list); return false; }
  list.push(now);
  hits.set(ip, list);
  try {
    const cache = caches.default;
    const key = new Request('https://deep-rate.shokr-scan.internal/' + encodeURIComponent(ip));
    const prev = await cache.match(key);
    const count = prev ? Number(await prev.text()) || 0 : 0;
    if (count >= limit) return false;
    await cache.put(key, new Response(String(count + 1), { headers: { 'cache-control': 'max-age=' + windowSec } }));
  } catch (e) {
    /* cache unavailable: the in-memory limit still applies */
  }
  return true;
}
