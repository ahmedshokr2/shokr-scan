// Domain ownership verification for active scans.
// Two ways to prove control of a host: a DNS TXT record at _shokrscan.<host>,
// or a file at https://<host>/.well-known/shokrscan.txt. The expected token is
// derived from the host and the owner code, so nothing has to be stored before
// the check. A successful verification is recorded in the repo.
import { REPO, SUMMARY_PATH, normalizeTarget, json, sameCode, gh } from '../_lib/config.js';
import { assertPublicHost } from '../_lib/netguard.js';

export const VERIFIED_PATH = 'scan-results/verified-domains.json';

async function tokenFor(host, secret) {
  const key = await crypto.subtle.importKey(
    'raw', new TextEncoder().encode('shokrscan-verify|' + secret),
    { name: 'HMAC', hash: 'SHA-256' }, false, ['sign'],
  );
  const sig = await crypto.subtle.sign('HMAC', key, new TextEncoder().encode(host));
  return [...new Uint8Array(sig)].map((b) => b.toString(16).padStart(2, '0')).join('').slice(0, 32);
}

function b64encode(text) {
  const bytes = new TextEncoder().encode(text);
  let bin = '';
  for (const b of bytes) bin += String.fromCharCode(b);
  return btoa(bin);
}

function b64decode(text) {
  const bin = atob(String(text || '').replace(/\s+/g, ''));
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  return new TextDecoder().decode(bytes);
}

export async function readVerified(env) {
  const file = await gh(env, '/repos/' + REPO + '/contents/' + VERIFIED_PATH + '?ref=main', {
    headers: { accept: 'application/vnd.github.raw' },
  });
  if (!file.ok) return { domains: {}, sha: null };
  try {
    const data = JSON.parse(typeof file.data === 'string' ? file.data : JSON.stringify(file.data));
    return { domains: data.domains || {}, sha: file.data && file.data.sha ? file.data.sha : null };
  } catch (e) {
    return { domains: {}, sha: null };
  }
}

async function recordVerified(env, host, method, hash) {
  const current = await gh(env, '/repos/' + REPO + '/contents/' + VERIFIED_PATH + '?ref=main');
  let data = { domains: {} };
  let sha = null;
  if (current.ok && current.data && current.data.content) {
    sha = current.data.sha;
    try { data = JSON.parse(b64decode(current.data.content)); } catch (e) { data = { domains: {} }; }
    if (!data.domains) data.domains = {};
  }
  data.domains[host] = { at: new Date().toISOString(), method, hash };
  const body = {
    message: 'Record verified domain: ' + host,
    content: b64encode(JSON.stringify(data, null, 1)),
    branch: 'main',
  };
  if (sha) body.sha = sha;
  const put = await gh(env, '/repos/' + REPO + '/contents/' + VERIFIED_PATH, {
    method: 'PUT',
    body: JSON.stringify(body),
  });
  return put.ok;
}

async function checkTxt(host, token) {
  try {
    const res = await fetch('https://cloudflare-dns.com/dns-query?name=' + encodeURIComponent('_shokrscan.' + host) + '&type=TXT', {
      headers: { accept: 'application/dns-json' },
      signal: AbortSignal.timeout(6000),
    });
    if (!res.ok) return { ok: false, detail: 'DNS HTTP ' + res.status };
    const data = await res.json();
    const values = (data.Answer || []).filter((a) => a.type === 16).map((a) => String(a.data).replace(/"/g, '').trim());
    if (!values.length) return { ok: false, detail: 'مفيش سجل TXT على _shokrscan.' + host };
    return { ok: values.some((v) => v === token || v.includes(token)), detail: values.join(' | ').slice(0, 200) };
  } catch (e) {
    return { ok: false, detail: 'DNS lookup failed' };
  }
}

async function checkFile(target, token) {
  try {
    const url = target.replace(/\/$/, '') + '/.well-known/shokrscan.txt';
    const res = await fetch(url, {
      headers: { 'user-agent': 'ShokrScan-Verify/1.0' },
      redirect: 'follow',
      signal: AbortSignal.timeout(10000),
    });
    if (!res.ok) return { ok: false, detail: 'HTTP ' + res.status };
    const text = (await res.text()).trim();
    return { ok: text.includes(token), detail: text.slice(0, 120) };
  } catch (e) {
    return { ok: false, detail: 'مش قادر أقرا الملف' };
  }
}

function guardCode(body, env) {
  if (!env.DEEP_SCAN_CODE) return { error: json({ error: 'الفحص العميق مش مفعّل على السيرفر.' }, 503) };
  if (!sameCode(body.code, env.DEEP_SCAN_CODE)) {
    return { error: json({ error: 'الكود غلط.' }, 401) };
  }
  return {};
}

export async function onRequestGet({ request, env }) {
  const url = new URL(request.url);
  const target = normalizeTarget(url.searchParams.get('url'));
  const code = url.searchParams.get('code');
  if (!target) return json({ error: 'لينك غير مفهوم.' }, 400);
  const bad = guardCode({ code }, env);
  if (bad.error) return bad.error;
  const host = new URL(target).hostname;
  const token = await tokenFor(host, env.DEEP_SCAN_CODE);
  const verified = (await readVerified(env)).domains || {};
  return json({
    host,
    token,
    methods: {
      txt: { record: '_shokrscan.' + host, type: 'TXT', value: token },
      file: { path: '/.well-known/shokrscan.txt', url: 'https://' + host + '/.well-known/shokrscan.txt', content: token },
    },
    verified: Boolean(verified[host]),
    record: verified[host] || null,
  });
}

export async function onRequestPost({ request, env }) {
  let body;
  try { body = await request.json(); } catch (e) { return json({ error: 'الطلب مش مفهوم.' }, 400); }
  const bad = guardCode(body, env);
  if (bad.error) return bad.error;

  const target = normalizeTarget(body.url);
  if (!target) return json({ error: 'لينك غير مفهوم.' }, 400);
  const parsed = new URL(target);
  const guard = await assertPublicHost(parsed.hostname);
  if (!guard.ok) return json({ error: guard.reason }, 400);

  const host = parsed.hostname;
  const token = await tokenFor(host, env.DEEP_SCAN_CODE);
  const [txt, file] = await Promise.all([checkTxt(host, token), checkFile(target, token)]);
  const ok = txt.ok || file.ok;
  let recorded = false;
  if (ok) recorded = await recordVerified(env, host, txt.ok ? 'txt' : 'wellknown', token);

  return json({
    host,
    verified: ok,
    recorded,
    methods: { txt, file },
    token,
    message: ok
      ? (recorded ? 'اتأكد ملكيتك للموقع واتسجلت.' : 'اتأكد ملكيتك، بس مش قادر أسجلها في الريبو دلوقتي.')
      : 'مالقيتش التوكين. حط السجل أو الملف وبعدين جرب تاني.',
  });
}
