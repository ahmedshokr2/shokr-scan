import { onRequestPost } from './functions/api/scan.js';

async function run(url) {
  const req = new Request('https://shokr-scan.pages.dev/api/scan', {
    method: 'POST',
    headers: { 'content-type': 'application/json', 'cf-connecting-ip': '203.0.113.' + Math.floor(Math.random() * 200) },
    body: JSON.stringify({ url }),
  });
  const t0 = Date.now();
  const res = await onRequestPost({ request: req, env: {} });
  const data = await res.json();
  console.log('\n===== ' + url + ' -> ' + res.status + ' in ' + (Date.now() - t0) + 'ms');
  if (data.error) { console.log('ERROR:', data.error); return; }
  console.log('score', data.score, data.grade, '| final', data.finalUrl, '| status', data.status, '| findings', data.findings.length);
  for (const f of data.findings) console.log(' -', f.severity, '|', f.label, '|', f.observed.slice(0, 120));
  console.log(' passed:', data.passed.map(p => p.label).join(', '));
}

await run(process.argv[2] || 'https://example.com');
