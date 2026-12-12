// Regression checks for the scanner, run with: node local-test.mjs
// Spins up local origins so error responses can be exercised end to end.
import http from 'node:http';
import { onRequestPost } from './functions/api/scan.js';

// Local origins listen on high ports and 127.0.0.1; the scanner only allows that in test mode.
globalThis.__SHOKR_SCAN_TEST__ = true;

let pass = 0, fail = 0;
function check(name, cond, extra) {
  if (cond) { pass++; console.log('  ok   ' + name); }
  else { fail++; console.log('  FAIL ' + name + (extra ? '  -> ' + JSON.stringify(extra).slice(0, 300) : '')); }
}

function serve(status, headers, body) {
  return new Promise((resolve) => {
    const srv = http.createServer((req, res) => {
      res.writeHead(status, headers);
      res.end(body || '');
    });
    srv.listen(0, '127.0.0.1', () => {
      const port = srv.address().port;
      resolve({ url: 'http://127.0.0.1:' + port, close: () => new Promise((r) => srv.close(r)) });
    });
  });
}

async function scan(url) {
  const req = new Request('https://shokr-scan.pages.dev/api/scan', {
    method: 'POST',
    headers: { 'content-type': 'application/json', 'cf-connecting-ip': '198.51.100.' + (1 + Math.floor(Math.random() * 250)) },
    body: JSON.stringify({ url }),
  });
  const res = await onRequestPost({ request: req, env: {} });
  return { httpStatus: res.status, data: await res.json() };
}

const GOOD_HEADERS = {
  'content-type': 'text/html; charset=utf-8',
  'strict-transport-security': 'max-age=31536000; includeSubDomains',
  'content-security-policy': "default-src 'self'; frame-ancestors 'self'",
  'x-frame-options': 'SAMEORIGIN',
  'x-content-type-options': 'nosniff',
  'referrer-policy': 'strict-origin-when-cross-origin',
  'permissions-policy': 'camera=(), microphone=()',
  'set-cookie': 'sid=abc; Secure; HttpOnly; SameSite=Lax',
};

console.log('\n1) Cloudflare 525 (SSL handshake failed) must not produce a report');
{
  const srv = await serve(525, { 'content-type': 'text/html', server: 'cloudflare' },
    '<html><head><title>example.com | 525: SSL handshake failed</title></head><body><h1>SSL handshake failed</h1></body></html>');
  const r = await scan(srv.url);
  await srv.close();
  check('ok is false', r.data.ok === false, r.data);
  check('kind is origin', r.data.kind === 'origin', r.data);
  check('status is 525', r.data.status === 525, r.data);
  check('no score at all', r.data.score === undefined, r.data);
  check('no findings at all', r.data.findings === undefined, r.data);
  check('no passed list', r.data.passed === undefined, r.data);
  check('meaning names SSL', /SSL/.test(r.data.meaning || ''), r.data.meaning);
}

console.log('\n2) Other 5xx are treated the same way');
for (const code of [500, 502, 522, 530]) {
  const srv = await serve(code, { 'content-type': 'text/html' }, '<html>error</html>');
  const r = await scan(srv.url);
  await srv.close();
  check(code + ' -> ok:false, no score', r.data.ok === false && r.data.score === undefined, r.data);
}

console.log('\n2b) A 200 challenge page is not the site either');
{
  const srv = await serve(200, { 'content-type': 'text/html', server: 'cloudflare' },
    '<html><head><title>Just a moment...</title></head><body>Checking your browser</body></html>');
  const r = await scan(srv.url);
  await srv.close();
  check('ok is false', r.data.ok === false, r.data);
  check('kind is wall', r.data.kind === 'wall', r.data);
  check('no score', r.data.score === undefined, r.data);
  check('no findings', r.data.findings === undefined, r.data);
}
{
  const srv = await serve(200, { 'content-type': 'text/html', 'cf-mitigated': 'challenge' }, '<html><title>site</title></html>');
  const r = await scan(srv.url);
  await srv.close();
  check('cf-mitigated challenge -> wall', r.data.ok === false && r.data.kind === 'wall', r.data);
}

console.log('\n3) 4xx is a real response: findings allowed, but flagged as partial');
{
  const srv = await serve(403, GOOD_HEADERS, '<html><title>Access denied</title></html>');
  const r = await scan(srv.url);
  await srv.close();
  check('ok is true', r.data.ok === true, r.data);
  check('partial is true', r.data.partial === true, r.data);
  check('has a partial note', typeof r.data.partialNote === 'string' && r.data.partialNote.length > 20, r.data);
  check('findings exist', Array.isArray(r.data.findings), r.data);
  check('status reported as 403', r.data.status === 403, r.data);
}

console.log('\n4) A normal 200 still scores');
{
  const srv = await serve(200, GOOD_HEADERS, '<html><title>fine</title></html>');
  const r = await scan(srv.url);
  await srv.close();
  check('ok is true', r.data.ok === true, r.data);
  check('partial is false', r.data.partial === false, r.data);
  check('score is a number', typeof r.data.score === 'number', r.data);
  check('no partial note', !r.data.partialNote, r.data.partialNote);
}

console.log('\n5) Private and internal targets are still refused');
globalThis.__SHOKR_SCAN_TEST__ = false;
for (const bad of ['http://127.0.0.1', 'http://10.0.0.5', 'http://169.254.169.254', 'http://[::1]', 'file:///etc/passwd']) {
  const r = await scan(bad);
  check('refused: ' + bad, r.httpStatus === 400 && !!r.data.error, { status: r.httpStatus, data: r.data });
}

console.log('\n6) DNS failure is an honest "cannot reach", not a report');
{
  const r = await scan('https://this-domain-does-not-exist-2f7c1.invalid');
  check('ok is false', r.data.ok === false, r.data);
  check('kind is dns', r.data.kind === 'dns', r.data);
  check('no score', r.data.score === undefined, r.data);
}

console.log('\n' + (fail === 0 ? 'ALL PASS' : 'FAILURES: ' + fail) + ' (' + pass + ' checks passed)');
process.exit(fail === 0 ? 0 : 1);
