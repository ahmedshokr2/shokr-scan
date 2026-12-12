// Public-address guard shared by the passive scan and the deep scan.
// A target is refused unless its hostname resolves to public addresses.

const V4_BLOCKS = [
  ['0.0.0.0', 8], ['10.0.0.0', 8], ['100.64.0.0', 10], ['127.0.0.0', 8],
  ['169.254.0.0', 16], ['172.16.0.0', 12], ['192.0.0.0', 24], ['192.0.2.0', 24],
  ['192.168.0.0', 16], ['198.18.0.0', 15], ['198.51.100.0', 24],
  ['203.0.113.0', 24], ['224.0.0.0', 4], ['240.0.0.0', 4],
];

export function ipv4ToInt(ip) {
  const parts = ip.split('.');
  if (parts.length !== 4) return null;
  let n = 0;
  for (const p of parts) {
    if (!/^\d{1,3}$/.test(p)) return null;
    const v = Number(p);
    if (v > 255) return null;
    n = n * 256 + v;
  }
  return n;
}

export function isPrivateV4(ip) {
  const n = ipv4ToInt(ip);
  if (n === null) return false;
  for (const [net, bits] of V4_BLOCKS) {
    const base = ipv4ToInt(net);
    const mask = bits === 0 ? 0 : (0xffffffff << (32 - bits)) >>> 0;
    if ((n & mask) === (base & mask)) return true;
  }
  return false;
}

export function isPrivateV6(raw) {
  let ip = raw.trim().toLowerCase();
  if (ip.startsWith('[') && ip.endsWith(']')) ip = ip.slice(1, -1);
  const zone = ip.indexOf('%');
  if (zone !== -1) ip = ip.slice(0, zone);
  if (ip === '::1' || ip === '::') return true;
  const mapped = ip.match(/^::ffff:(\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3})$/);
  if (mapped) return isPrivateV4(mapped[1]);
  if (/^f[cd][0-9a-f]{2}:/.test(ip)) return true;
  if (/^fe[89ab][0-9a-f]:/.test(ip)) return true;
  if (/^ff[0-9a-f]{2}:/.test(ip)) return true;
  return false;
}

function isIpLiteral(host) {
  return /^\d{1,3}(\.\d{1,3}){3}$/.test(host) || host.includes(':');
}

// Test-only escape hatch for local-test.mjs. Never set in a deployed request.
export function testMode() {
  return typeof globalThis !== 'undefined' && globalThis.__SHOKR_SCAN_TEST__ === true;
}

export async function dohQuery(name, type) {
  const url = 'https://cloudflare-dns.com/dns-query?name=' + encodeURIComponent(name) + '&type=' + type;
  try {
    const res = await fetch(url, {
      headers: { accept: 'application/dns-json' },
      signal: AbortSignal.timeout(6000),
    });
    if (!res.ok) return null;
    return await res.json();
  } catch (e) {
    return null;
  }
}

export function dnsAnswers(data, wanted) {
  if (!data || !Array.isArray(data.Answer)) return [];
  return data.Answer.filter((a) => a.type === wanted).map((a) => String(a.data));
}

// Returns { ok:true, addresses:[...] } or { ok:false, code, reason }
export async function assertPublicHost(hostname) {
  if (testMode()) return { ok: true, addresses: ['test'] };
  const host = String(hostname || '').toLowerCase().replace(/\.$/, '');
  if (!host) return { ok: false, code: 'dns', reason: 'الرابط مالوش اسم نطاق واضح.' };
  if (host === 'localhost' || host.endsWith('.localhost') || host.endsWith('.local') ||
      host.endsWith('.internal') || host.endsWith('.home.arpa') || host === 'metadata.google.internal') {
    return { ok: false, code: 'private', reason: 'العنوان ده داخلي (localhost أو شبكة محلية) ومش مسموح بفحصه.' };
  }
  if (isIpLiteral(host)) {
    if (host.includes(':') ? isPrivateV6(host) : isPrivateV4(host)) {
      return { ok: false, code: 'private', reason: 'العنوان IP داخلي أو محجوز، والأداة مش بتفحص عناوين الشبكات الداخلية.' };
    }
    return { ok: true, addresses: [host] };
  }
  const [a, aaaa] = await Promise.all([dohQuery(host, 'A'), dohQuery(host, 'AAAA')]);
  const addresses = dnsAnswers(a, 1).concat(dnsAnswers(aaaa, 28));
  if (addresses.length === 0) {
    return { ok: false, code: 'dns', reason: 'مش قادر أحل اسم النطاق ده لعنوان IP. اتأكد إن الاسم مكتوب صح وإن الموقع شغال.' };
  }
  for (const addr of addresses) {
    const bad = addr.includes(':') ? isPrivateV6(addr) : isPrivateV4(addr);
    if (bad) return { ok: false, code: 'private', reason: 'اسم النطاق ده بيشاور على عنوان داخلي أو محجوز، والفحص اتمنع.' };
  }
  return { ok: true, addresses };
}
