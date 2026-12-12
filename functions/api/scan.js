// Shokr Scan - black-box website security checker.
// Rules: one target, one main fetch, at most 4 same-origin probe paths, no crawling,
// no port scanning, no brute force. Every finding states what was actually observed.

const UA = 'ShokrScan/1.0 (+https://shokr-scan.pages.dev)';
const MAX_HOPS = 4;
const FETCH_TIMEOUT_MS = 12000;
const BODY_CAP = 120000;
const PROBE_PATHS = [
  { path: '/.env', key: 'env', sig: /(^|\n)[A-Z][A-Z0-9_]{2,}=/ },
  { path: '/.git/config', key: 'git', sig: /\[core\]/i },
  { path: '/wrangler.toml', key: 'wrangler', sig: /(^|\n)\s*compatibility_date\s*=|(^|\n)\s*pages_build_output_dir\s*=|(^|\n)\s*name\s*=\s*"/i },
  { path: '/package.json', key: 'pkg', sig: null },
];

const V4_BLOCKS = [
  ['0.0.0.0', 8], ['10.0.0.0', 8], ['100.64.0.0', 10], ['127.0.0.0', 8],
  ['169.254.0.0', 16], ['172.16.0.0', 12], ['192.0.0.0', 24], ['192.0.2.0', 24],
  ['192.168.0.0', 16], ['198.18.0.0', 15], ['198.51.100.0', 24],
  ['203.0.113.0', 24], ['224.0.0.0', 4], ['240.0.0.0', 4],
];

// Cloudflare error pages are not origin responses: no content, nothing to measure.
const CF_ERROR_MEANINGS = {
  520: 'الرد اللي رجع من السيرفر غير معروف.',
  521: 'السيرفر رافض الاتصال.',
  522: 'انتهت مهلة الاتصال بالسيرفر.',
  523: 'السيرفر الأصلي مش متاح.',
  524: 'السيرفر أخد وقت أطول من المسموح للرد.',
  525: 'فشل تبادل SSL/TLS بين الشبكة والسيرفر الأصلي.',
  526: 'شهادة SSL بين الشبكة والسيرفر غير صالحة.',
  527: 'خطأ في اتصال الشبكة بالسيرفر.',
  530: 'خطأ في DNS أو في الاتصال بالسيرفر الأصلي.',
};

// Test-only escape hatch for local-test.mjs. Never set in a deployed request.
function testMode() {
  return typeof globalThis !== 'undefined' && globalThis.__SHOKR_SCAN_TEST__ === true;
}

// A challenge / block page served with 200 is still not the site.
function detectWall(headers, html) {
  const mitigated = String(headers['cf-mitigated'] || '').toLowerCase();
  if (mitigated === 'challenge') return 'الموقع رد بتحدي حماية (Cloudflare challenge) بدل الصفحة نفسها.';
  const title = ((html || '').match(/<title[^>]*>([^<]{0,160})<\/title>/i) || [])[1] || '';
  const t = title.trim();
  if (/^just a moment/i.test(t)) return 'الموقع رد بصفحة انتظار ("Just a moment…") بدل الصفحة نفسها.';
  if (/^attention required/i.test(t)) return 'الموقع رد بصفحة حجب من Cloudflare بدل الصفحة نفسها.';
  if (/^access denied/i.test(t) && /cloudflare/i.test(t + (headers['server'] || ''))) return 'الموقع رد بصفحة منع وصول من Cloudflare بدل الصفحة نفسها.';
  return null;
}

function classifyStatus(status) {
  if (CF_ERROR_MEANINGS[status]) return { ok: false, kind: 'origin', status, meaning: CF_ERROR_MEANINGS[status] };
  if (status >= 500) return { ok: false, kind: 'origin', status, meaning: 'السيرفر رد بخطأ داخلي، فمفيش صفحة حقيقية اتقرأت.' };
  return { ok: true };
}

function ipv4ToInt(ip) {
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

function isPrivateV4(ip) {
  const n = ipv4ToInt(ip);
  if (n === null) return false;
  for (const [net, bits] of V4_BLOCKS) {
    const base = ipv4ToInt(net);
    const mask = bits === 0 ? 0 : (0xffffffff << (32 - bits)) >>> 0;
    if ((n & mask) === (base & mask)) return true;
  }
  return false;
}

function isPrivateV6(raw) {
  let ip = raw.trim().toLowerCase();
  if (ip.startsWith('[') && ip.endsWith(']')) ip = ip.slice(1, -1);
  const zone = ip.indexOf('%');
  if (zone !== -1) ip = ip.slice(0, zone);
  if (ip === '::1' || ip === '::') return true;
  const mapped = ip.match(/^::ffff:(\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3})$/);
  if (mapped) return isPrivateV4(mapped[1]);
  if (/^f[cd][0-9a-f]{2}:/.test(ip)) return true;          // fc00::/7 unique local
  if (/^fe[89ab][0-9a-f]:/.test(ip)) return true;          // fe80::/10 link local
  if (/^ff[0-9a-f]{2}:/.test(ip)) return true;             // multicast
  return false;
}

function isIpLiteral(host) {
  return /^\d{1,3}(\.\d{1,3}){3}$/.test(host) || host.includes(':');
}

async function dohQuery(name, type) {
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

function dnsAnswers(data, wanted) {
  if (!data || !Array.isArray(data.Answer)) return [];
  return data.Answer.filter((a) => a.type === wanted).map((a) => String(a.data));
}

// Returns { ok:true, addresses:[...] } or { ok:false, reason }
async function assertPublicHost(hostname) {
  if (testMode()) return { ok: true, addresses: ['test'] };
  const host = hostname.toLowerCase().replace(/\.$/, '');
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
  const v4 = dnsAnswers(a, 1);
  const v6 = dnsAnswers(aaaa, 28);
  const addresses = v4.concat(v6);
  if (addresses.length === 0) {
    return { ok: false, code: 'dns', reason: 'مش قادر أحل اسم النطاق ده لعنوان IP. اتأكد إن الاسم مكتوب صح وإن الموقع شغال.' };
  }
  for (const addr of addresses) {
    const bad = addr.includes(':') ? isPrivateV6(addr) : isPrivateV4(addr);
    if (bad) return { ok: false, code: 'private', reason: 'اسم النطاق ده بيشاور على عنوان داخلي أو محجوز، والفحص اتمنع.' };
  }
  return { ok: true, addresses };
}

async function readCapped(res, cap) {
  if (!res.body) return '';
  const reader = res.body.getReader();
  const dec = new TextDecoder('utf-8', { fatal: false });
  let out = '';
  let total = 0;
  try {
    while (total < cap) {
      const { done, value } = await reader.read();
      if (done) break;
      total += value.byteLength;
      out += dec.decode(value, { stream: true });
    }
  } catch (e) {
    /* body cut short is fine */
  }
  try { await reader.cancel(); } catch (e) {}
  return out;
}

function headerMap(headers) {
  const map = {};
  headers.forEach((value, key) => { map[key.toLowerCase()] = value; });
  return map;
}

function getCookies(headers) {
  if (typeof headers.getSetCookie === 'function') return headers.getSetCookie();
  const raw = headers.get('set-cookie');
  if (!raw) return [];
  return raw.split(/,(?=[^;,]+=)/).map((s) => s.trim()).filter(Boolean);
}

function cookieFlags(setCookie) {
  const lower = setCookie.toLowerCase();
  return {
    secure: /;\s*secure/.test(lower) || /^secure/.test(lower),
    httpOnly: /;\s*httponly/.test(lower),
    sameSite: (lower.match(/;\s*samesite\s*=\s*([a-z]+)/) || [])[1] || null,
    name: (setCookie.split('=')[0] || '').trim(),
  };
}

function parseHsts(value) {
  if (!value) return null;
  const maxAge = value.match(/max-age\s*=\s*(\d+)/i);
  return {
    raw: value,
    maxAge: maxAge ? Number(maxAge[1]) : null,
    includeSubDomains: /includeSubDomains/i.test(value),
    preload: /preload/i.test(value),
  };
}

async function followTarget(startUrl) {
  const chain = [];
  let current = startUrl;
  let res = null;
  for (let hop = 0; hop <= MAX_HOPS; hop++) {
    const parsed = new URL(current);
    const guard = await assertPublicHost(parsed.hostname);
    if (!guard.ok) {
      return { error: guard.reason, chain };
    }
    res = await fetch(current, {
      method: 'GET',
      redirect: 'manual',
      headers: { 'user-agent': UA, accept: 'text/html,application/xhtml+xml,*/*;q=0.8' },
      signal: AbortSignal.timeout(FETCH_TIMEOUT_MS),
    });
    chain.push({ url: current, status: res.status });
    const location = res.headers.get('location');
    if (res.status >= 300 && res.status < 400 && location) {
      if (hop === MAX_HOPS) break;
      current = new URL(location, current).toString();
      continue;
    }
    break;
  }
  return { res, chain, finalUrl: current };
}

function normalizeInput(input) {
  let raw = String(input || '').trim();
  if (!raw) return { error: 'اكتب لينك الموقع الأول.' };
  if (raw.length > 500) return { error: 'اللينك طويل جدًا.' };
  if (!/^[a-z][a-z0-9+.-]*:\/\//i.test(raw)) raw = 'https://' + raw;
  let url;
  try { url = new URL(raw); } catch (e) { return { error: 'اللينك مش مفهوم. اكتبه بالشكل ده: https://example.com' }; }
  if (url.protocol !== 'http:' && url.protocol !== 'https:') {
    return { error: 'الأداة بتفحص مواقع الويب بس (http أو https).' };
  }
  if (url.username || url.password) {
    return { error: 'شيل اسم المستخدم والباسورد من اللينك قبل الفحص.' };
  }
  const port = url.port ? Number(url.port) : (url.protocol === 'https:' ? 443 : 80);
  if (!testMode() && port !== 80 && port !== 443) {
    return { error: 'الأداة مش بتفحص بورتات غير 80 و443، عشان ميبقاش فيه فحص بورتات.' };
  }
  url.hash = '';
  return { url: url.toString() };
}

function buildReport(ctx) {
  const items = [];
  const add = (o) => items.push(o);

  const { requestedUrl, finalUrl, status, headers, body, chain, probes, dns, timing } = ctx;

  // 1. HTTPS / redirect
  const startedHttp = requestedUrl.startsWith('http:');
  const finalHttps = finalUrl.startsWith('https:');
  if (finalHttps) {
    add({
      key: 'https', group: 'transport', label: 'الاتصال المشفّر (HTTPS)',
      status: 'pass', weight: 0,
      observed: startedHttp
        ? 'اللينك اللي كتبته كان http، والموقع حوّلك لـ https (' + finalUrl + ').'
        : 'الموقع بيرد على https على ' + new URL(finalUrl).hostname + '.',
      why: 'من غير تشفير، أي حد على نفس الشبكة يقدر يشوف أو يعدّل اللي بيتبعت.',
      fix: 'محتاجش حاجة هنا.',
    });
  } else {
    add({
      key: 'https', group: 'transport', label: 'الاتصال المشفّر (HTTPS)',
      status: 'fail', weight: 40,
      observed: 'الموقع بيرد على http عادي من غير تحويل لـ https، والرد النهائي كان ' + finalUrl + '.',
      why: 'الترافيك بيمشي مكشوف، وأي حد في النص يقدر يقرأه أو يعدّله.',
      fix: 'شغّل شهادة SSL (Cloudflare أو Let\u2019s Encrypt مجانًا) وحوّل كل http لـ https بـ 301.',
    });
  }

  // 2. HSTS
  const hsts = parseHsts(headers['strict-transport-security']);
  if (!finalHttps) {
    add({ key: 'hsts', group: 'transport', label: 'HSTS', status: 'na', weight: 0,
      observed: 'مش متاح يقيس HSTS لأن الموقع مش شغال على https.',
      why: 'HSTS بيجبر المتصفح يستخدم https دايمًا.', fix: 'فعّل https الأول.' });
  } else if (!hsts) {
    add({ key: 'hsts', group: 'transport', label: 'HSTS', status: 'fail', weight: 8,
      observed: 'مفيش هيدر Strict-Transport-Security في الرد.',
      why: 'من غيره أول زيارة ممكن تتعمل على http وتتسرق قبل التحويل.',
      fix: 'ضيف: Strict-Transport-Security: max-age=31536000; includeSubDomains' });
  } else if (!hsts.maxAge || hsts.maxAge < 15552000) {
    add({ key: 'hsts', group: 'transport', label: 'HSTS', status: 'warn', weight: 4,
      observed: 'HSTS موجود بس max-age = ' + (hsts.maxAge === null ? 'مش مذكور' : hsts.maxAge + ' ثانية') + '.',
      why: 'المدة القصيرة بتخلي الحماية تنتهي بسرعة.',
      fix: 'خلي max-age سنة على الأقل (31536000) وضيف includeSubDomains.' });
  } else {
    add({ key: 'hsts', group: 'transport', label: 'HSTS', status: 'pass', weight: 0,
      observed: 'HSTS شغال بمدة ' + hsts.maxAge + ' ثانية' + (hsts.includeSubDomains ? ' و includeSubDomains' : '') + '.',
      why: 'المتصفح هيفضل يستخدم https دايمًا.', fix: 'محتاجش حاجة هنا.' });
  }

  // 3. CSP
  const csp = headers['content-security-policy'];
  const cspRo = headers['content-security-policy-report-only'];
  const cspValue = csp || cspRo || '';
  const hasFrameAncestors = /frame-ancestors/i.test(cspValue);
  if (!csp && !cspRo) {
    add({ key: 'csp', group: 'headers', label: 'سياسة المحتوى (CSP)', status: 'fail', weight: 10,
      observed: 'مفيش هيدر Content-Security-Policy خالص.',
      why: 'CSP بيمنع تشغيل سكربتات غريبة، وهو أقوى حماية من هجمات XSS.',
      fix: 'ابدأ بسياسة مراقبة: Content-Security-Policy-Report-Only: default-src \'self\'; وبعدها فعّلها.' });
  } else if (!csp && cspRo) {
    add({ key: 'csp', group: 'headers', label: 'سياسة المحتوى (CSP)', status: 'warn', weight: 4,
      observed: 'فيه Content-Security-Policy-Report-Only بس، يعني بيبلّغ ومش بيمنع.',
      why: 'وضع المراقبة بس مش بيوقف أي سكربت غريب.',
      fix: 'راقب التقارير أسبوع، وبعدها انقل السياسة لهيدر Content-Security-Policy الفعلي.' });
  } else if (/unsafe-inline|unsafe-eval/i.test(csp)) {
    add({ key: 'csp', group: 'headers', label: 'سياسة المحتوى (CSP)', status: 'warn', weight: 4,
      observed: 'CSP موجود بس فيه unsafe-inline أو unsafe-eval.',
      why: 'الاستثناءات دي بتضعّف الحماية من XSS بشكل كبير.',
      fix: 'شيل unsafe-inline/unsafe-eval، واستخدم nonce أو hash للسكربتات.' });
  } else {
    add({ key: 'csp', group: 'headers', label: 'سياسة المحتوى (CSP)', status: 'pass', weight: 0,
      observed: 'CSP موجود' + (hasFrameAncestors ? ' وفيه frame-ancestors.' : ' بس من غير frame-ancestors.'),
      why: 'بيقلل خطر XSS.', fix: 'محتاجش حاجة هنا.' });
  }

  // 4/5. Framing
  const xfo = headers['x-frame-options'];
  if (hasFrameAncestors) {
    add({ key: 'frame', group: 'headers', label: 'منع التأطير (Clickjacking)', status: 'pass', weight: 0,
      observed: 'CSP فيه frame-ancestors، وده اللي بيمنع الموقع يتحط جوه iframe عند حد تاني.',
      why: 'بيمنع حد يخدع المستخدم بأزرار مخفية فوق موقعك.', fix: 'محتاجش حاجة هنا.' });
  } else if (xfo && /deny|sameorigin/i.test(xfo)) {
    add({ key: 'frame', group: 'headers', label: 'منع التأطير (Clickjacking)', status: 'pass', weight: 0,
      observed: 'هيدر X-Frame-Options = ' + xfo,
      why: 'بيمنع تأطير الموقع في مواقع تانية.', fix: 'تمام، ولو حبيت ضيف frame-ancestors في CSP كمان.' });
  } else if (xfo) {
    add({ key: 'frame', group: 'headers', label: 'منع التأطير (Clickjacking)', status: 'warn', weight: 4,
      observed: 'X-Frame-Options = ' + xfo + ' وقيمته مش DENY ولا SAMEORIGIN.',
      why: 'القيمة الغريبة دي مش بتمنع التأطير بشكل موثوق.',
      fix: 'خليها DENY أو SAMEORIGIN، وضيف frame-ancestors \'self\' في CSP.' });
  } else {
    add({ key: 'frame', group: 'headers', label: 'منع التأطير (Clickjacking)', status: 'fail', weight: 8,
      observed: 'مفيش X-Frame-Options ولا frame-ancestors في CSP.',
      why: 'أي حد يقدر يحط موقعك جوه صفحته ويخدع زوارك.',
      fix: 'ضيف X-Frame-Options: SAMEORIGIN و frame-ancestors \'self\' في CSP.' });
  }

  // 6. nosniff
  const nosniff = headers['x-content-type-options'];
  if (nosniff && /nosniff/i.test(nosniff)) {
    add({ key: 'nosniff', group: 'headers', label: 'منع تخمين نوع الملف', status: 'pass', weight: 0,
      observed: 'X-Content-Type-Options: nosniff', why: 'بيمنع المتصفح يفسّر ملف كنوع تاني.',
      fix: 'محتاجش حاجة هنا.' });
  } else {
    add({ key: 'nosniff', group: 'headers', label: 'منع تخمين نوع الملف', status: 'fail', weight: 4,
      observed: nosniff ? 'X-Content-Type-Options = ' + nosniff + ' (القيمة الصح nosniff).' : 'مفيش هيدر X-Content-Type-Options.',
      why: 'من غيره المتصفح ممكن يشغّل ملف مرفوع كأنه سكربت.',
      fix: 'ضيف: X-Content-Type-Options: nosniff' });
  }

  // 7. Referrer-Policy
  const rp = headers['referrer-policy'];
  if (!rp) {
    add({ key: 'referrer', group: 'headers', label: 'سياسة الـ Referrer', status: 'fail', weight: 3,
      observed: 'مفيش هيدر Referrer-Policy.',
      why: 'بيتسرب عنوان الصفحة الكامل للمواقع التانية اللي بتفتحها من عندك.',
      fix: 'ضيف: Referrer-Policy: strict-origin-when-cross-origin' });
  } else if (/unsafe-url|no-referrer-when-downgrade/i.test(rp)) {
    add({ key: 'referrer', group: 'headers', label: 'سياسة الـ Referrer', status: 'warn', weight: 2,
      observed: 'Referrer-Policy = ' + rp, why: 'القيمة دي بتبعت اللينك الكامل لمواقع تانية.',
      fix: 'استخدم strict-origin-when-cross-origin أو no-referrer.' });
  } else {
    add({ key: 'referrer', group: 'headers', label: 'سياسة الـ Referrer', status: 'pass', weight: 0,
      observed: 'Referrer-Policy = ' + rp, why: 'بيمنع تسريب المسارات.', fix: 'محتاجش حاجة هنا.' });
  }

  // 8. Permissions-Policy
  const pp = headers['permissions-policy'];
  if (pp) {
    add({ key: 'permissions', group: 'headers', label: 'سياسة الأذونات', status: 'pass', weight: 0,
      observed: 'Permissions-Policy = ' + pp.slice(0, 200), why: 'بتقفل الكاميرا والميكروفون والموقع على السكربتات اللي مش محتاجاها.',
      fix: 'محتاجش حاجة هنا.' });
  } else {
    add({ key: 'permissions', group: 'headers', label: 'سياسة الأذونات', status: 'warn', weight: 2,
      observed: 'مفيش هيدر Permissions-Policy.',
      why: 'أي سكربت في الصفحة يقدر يطلب كاميرا أو ميكروفون أو موقع.',
      fix: 'ضيف: Permissions-Policy: camera=(), microphone=(), geolocation=()' });
  }

  // 9. Cookies
  const cookieIssues = [];
  const cookies = ctx.setCookies || [];
  if (cookies.length === 0) {
    add({ key: 'cookies', group: 'headers', label: 'خصائص الكوكيز', status: 'na', weight: 0,
      observed: 'الموقع مبعتش أي كوكيز في أول رد على الصفحة اللي فحصتها.',
      why: 'لو الكوكيز بتتحدد بعد الدخول بس، لازم تتفحص من جوه الحساب.',
      fix: 'اتأكد إن كوكيز الجلسة فيها Secure و HttpOnly و SameSite.' });
  } else {
    for (const c of cookies.slice(0, 12)) {
      const f = cookieFlags(c);
      if (!f.secure) cookieIssues.push({ name: f.name, issue: 'Secure', weight: 6, why: 'الكوكي بيتبعت على http كمان.', fix: 'ضيف Secure للكوكي.' });
      if (!f.httpOnly) cookieIssues.push({ name: f.name, issue: 'HttpOnly', weight: 5, why: 'أي سكربت XSS يقدر يقرا الكوكي.', fix: 'ضيف HttpOnly للكوكي.' });
      if (!f.sameSite) cookieIssues.push({ name: f.name, issue: 'SameSite', weight: 3, why: 'الكوكي بيتبعت مع طلبات من مواقع تانية (CSRF).', fix: 'ضيف SameSite=Lax أو Strict.' });
    }
    if (cookieIssues.length === 0) {
      add({ key: 'cookies', group: 'headers', label: 'خصائص الكوكيز', status: 'pass', weight: 0,
        observed: cookies.length + ' كوكي في الرد، كلهم Secure و HttpOnly و SameSite.',
        why: 'الكوكيز محمية من السرقة والـ CSRF.', fix: 'محتاجش حاجة هنا.' });
    } else {
      const names = [...new Set(cookieIssues.map((i) => i.name))].slice(0, 5).join('، ');
      const flags = [...new Set(cookieIssues.map((i) => i.issue))].join('، ');
      add({ key: 'cookies', group: 'headers', label: 'خصائص الكوكيز', status: 'fail',
        weight: Math.min(14, cookieIssues.reduce((s, i) => s + i.weight, 0)),
        observed: 'الكوكيز دي ناقصة فيها: ' + names + ' (ناقص: ' + flags + ').',
        why: 'كوكي ناقص Secure أو HttpOnly سهل يتسرق أو يتقرأ.',
        fix: 'حدد الكوكيز بـ Secure; HttpOnly; SameSite=Lax (أو Strict) من السيرفر.' });
    }
  }

  // 10-13. Exposures
  const probeLabels = { env: '/.env', git: '/.git/config', wrangler: '/wrangler.toml', pkg: '/package.json' };
  const probeWeights = { env: 35, git: 30, wrangler: 15, pkg: 4 };
  const probeSeverity = { env: 'critical', git: 'critical', wrangler: 'high', pkg: 'low' };
  const probeWhy = {
    env: 'ملف .env فيه مفاتيح وكلمات سر السيرفر، ولو ظهر علنًا أي حد يقدر يدخل بالحساب ده.',
    git: 'مجلد .git بيدي كود المشروع كامل وتاريخه، ومنه تطلع أسرار قديمة.',
    wrangler: 'ملف إعداد النشر بيكشف بنية المشروع وأسماء الموارد.',
    pkg: 'package.json بيكشف مكتبات المشروع وإصداراتها، ومنها ثغرات معروفة.',
  };
  for (const p of probes) {
    const label = probeLabels[p.key];
    if (p.exposed) {
      add({ key: 'probe-' + p.key, group: 'exposure', label: 'ملف مكشوف: ' + label,
        status: 'fail', severity: probeSeverity[p.key], weight: probeWeights[p.key],
        observed: 'الملف ' + label + ' بيرد بـ HTTP ' + p.status + ' ومحتواه مطابق للملف الحقيقي.',
        why: probeWhy[p.key],
        fix: 'امنع الوصول للملف ده من السيرفر أو إعدادات الاستضافة، ولو فيه مفاتيح غيّرها فورًا.' });
    } else {
      add({ key: 'probe-' + p.key, group: 'exposure', label: 'ملف مكشوف: ' + label,
        status: 'pass', weight: 0,
        observed: p.status ? 'الطلب رجع HTTP ' + p.status + (p.note ? ' — ' + p.note : ' ومفيش محتوى الملف.') : 'الطلب فشل أو اتلغى، فمفيش دليل على كشف الملف.',
        why: 'الملفات دي لازم تكون مقفولة.', fix: 'محتاجش حاجة هنا.' });
    }
  }

  // 14. Directory listing
  if (ctx.directoryListing) {
    add({ key: 'dirlist', group: 'exposure', label: 'عرض محتويات المجلدات', status: 'fail', weight: 8,
      observed: 'الصفحة اللي ردت عليّ بتعرض قائمة ملفات (Index of /).',
      why: 'أي حد يقدر يشوف الملفات اللي في المجلد وينزّلها.',
      fix: 'اقفل Directory Listing من إعدادات السيرفر.' });
  } else {
    add({ key: 'dirlist', group: 'exposure', label: 'عرض محتويات المجلدات', status: 'pass', weight: 0,
      observed: 'الصفحة الرئيسية مش بتعرض قائمة ملفات.',
      why: 'مفيش ملفات ظاهرة بالغلط.', fix: 'محتاجش حاجة هنا.' });
  }

  // 15. Version leakage
  const server = headers['server'];
  const powered = headers['x-powered-by'];
  const leak = [];
  if (server && /\d/.test(server)) leak.push('Server: ' + server);
  if (powered) leak.push('X-Powered-By: ' + powered);
  if (headers['x-aspnet-version']) leak.push('X-AspNet-Version: ' + headers['x-aspnet-version']);
  if (leak.length) {
    add({ key: 'leak', group: 'exposure', label: 'كشف إصدارات السيرفر', status: 'warn', weight: 3,
      observed: 'الهيدرز دي بتعلن نسخة السيرفر: ' + leak.join(' / '),
      why: 'النسخة بتسهّل على المهاجم يعرف ثغرة مناسبة ليك.',
      fix: 'شيل الهيدرز دي من السيرفر (server_tokens off في nginx).' });
  } else {
    add({ key: 'leak', group: 'exposure', label: 'كشف إصدارات السيرفر', status: 'pass', weight: 0,
      observed: server ? 'Server: ' + server + ' من غير رقم إصدار.' : 'مفيش هيدرز بتعلن إصدار السيرفر.',
      why: 'مفيش معلومات بتسهّل استهدافك.', fix: 'محتاجش حاجة هنا.' });
  }

  // 16/17. SPF / DMARC
  const spf = (dns.txt || []).find((t) => /^"?v=spf1/i.test(t));
  const dmarcRaw = (dns.dmarc || []).find((t) => /v=DMARC1/i.test(t));
  const baseDomain = ctx.baseDomain;
  const PLATFORM_SUFFIXES = ['pages.dev', 'workers.dev', 'vercel.app', 'netlify.app', 'github.io', 'web.app', 'firebaseapp.com', 'onrender.com', 'herokuapp.com', 'glitch.me', 'surge.sh', 'blogspot.com', 'wordpress.com', 'repl.co'];
  const onPlatform = PLATFORM_SUFFIXES.some((s) => baseDomain === s || baseDomain.endsWith('.' + s));
  const platformNote = 'النطاق ' + baseDomain + ' تابع لمنصة استضافة مشتركة، وسجلات البريد بتتظبط من المنصة نفسها مش من صاحب الموقع.';
  if (onPlatform) {
    add({ key: 'spf', group: 'email', label: 'SPF', status: 'na', weight: 0,
      observed: platformNote,
      why: 'سجلات البريد بتتحدد على مستوى النطاق، والنطاق ده مش بتاع صاحب الموقع.',
      fix: 'محتاجش حاجة منك. لو ربطت دومين خاص بيك، ضيف عليه SPF.' });
  } else if (spf) {
    add({ key: 'spf', group: 'email', label: 'SPF', status: 'pass', weight: 0,
      observed: 'سجل TXT على ' + baseDomain + ': ' + spf.replace(/"/g, '').slice(0, 180),
      why: 'SPF بيمنع انتحال إيميلات نطاقك.', fix: 'محتاجش حاجة هنا.' });
  } else {
    add({ key: 'spf', group: 'email', label: 'SPF', status: 'fail', weight: 6,
      observed: 'مفيش سجل SPF على النطاق ' + baseDomain + '.',
      why: 'أي حد يقدر يبعت إيميلات باسم نطاقك وتوصل للسبام أو تنتحل هويتك.',
      fix: 'ضيف سجل TXT: v=spf1 include:<مزوّد بريدك> -all' });
  }
  if (onPlatform) {
    add({ key: 'dmarc', group: 'email', label: 'DMARC', status: 'na', weight: 0,
      observed: platformNote,
      why: 'DMARC بيتحط على النطاق، ومش من حقك تعدّله على نطاق منصة مشتركة.',
      fix: 'محتاجش حاجة منك. لو ربطت دومين خاص بيك، ضيف DMARC عليه.' });
  } else if (dmarcRaw) {
    const p = (dmarcRaw.match(/p\s*=\s*(none|quarantine|reject)/i) || [])[1] || 'none';
    if (p === 'none') {
      add({ key: 'dmarc', group: 'email', label: 'DMARC', status: 'warn', weight: 3,
        observed: 'DMARC موجود بس p=none: ' + dmarcRaw.replace(/"/g, '').slice(0, 180),
        why: 'p=none بيسجل بس ومش بيمنع أي إيميل منتحل.',
        fix: 'بعد ما تراجع التقارير، ارفع السياسة لـ p=quarantine وبعدها p=reject.' });
    } else {
      add({ key: 'dmarc', group: 'email', label: 'DMARC', status: 'pass', weight: 0,
        observed: 'DMARC شغال بـ p=' + p + '.', why: 'النطاق محمي من الانتحال.', fix: 'محتاجش حاجة هنا.' });
    }
  } else {
    add({ key: 'dmarc', group: 'email', label: 'DMARC', status: 'fail', weight: 8,
      observed: 'مفيش سجل TXT على _dmarc.' + baseDomain + '.',
      why: 'من غير DMARC مفيش أي حماية من انتحال اسم النطاق في الإيميل.',
      fix: 'ضيف TXT على _dmarc: v=DMARC1; p=none; rua=mailto:you@domain (وبعدها ارفع p).' });
  }

  // 18. Status / availability (context, not a security finding)
  add({ key: 'status', group: 'context', label: 'حالة الموقع', status: status >= 200 && status < 400 ? 'pass' : 'warn', weight: 0,
    observed: 'الرد النهائي HTTP ' + status + ' من ' + new URL(finalUrl).hostname + (chain.length > 1 ? ' بعد ' + (chain.length - 1) + ' تحويل.' : '.'),
    why: 'المعلومات دي بتأكد إن اللي اتفحص هو الصفحة اللي انت قصدتها.',
    fix: status >= 400 ? 'الموقع رد بخطأ، فالنتايج ممكن تكون ناقصة.' : 'محتاجش حاجة هنا.' });

  return items;
}

function scoreOf(items) {
  const deduction = items.reduce((sum, i) => sum + (i.weight || 0), 0);
  const score = Math.max(0, Math.min(100, 100 - deduction));
  let grade = 'F';
  if (score >= 90) grade = 'A';
  else if (score >= 75) grade = 'B';
  else if (score >= 60) grade = 'C';
  else if (score >= 40) grade = 'D';
  return { score, grade, deduction };
}

const NOT_CHECKED = [
  'البورتات التانية غير 80 و443 (الأداة مش بتعمل فحص بورتات).',
  'ثغرات الكود نفسه: SQL Injection، XSS، IDOR، وتجاوز الصلاحيات.',
  'المناطق اللي بعد تسجيل الدخول، لأن الفحص من برّه بس.',
  'نسخة TLS بالتفصيل (1.2 ولا 1.3) والخوارزميات، لأننا بنشوف نتيجة الاتصال مش تفاصيله.',
  'السيرفرات الفرعية (subdomains) والصفحات التانية غير الأربعة اللي اتفحصت.',
  'إن الموقع مصاب بمالوير أو موجود في قوائم الحظر.',
  'إعدادات DNS الكاملة: DKIM و DNSSEC و SPF لكل مزوّد.',
  'إعدادات السيرفر الحقيقية والقواعد المخفية ورا الـ CDN.',
];

export async function onRequestPost({ request, env }) {
  const started = Date.now();
  const ip = request.headers.get('cf-connecting-ip') || 'unknown';

  if (!(await allowRequest(ip))) {
    return json({ error: 'استنى شوية قبل ما تفحص تاني. الحد المسموح 6 فحوصات كل 10 دقايق.' }, 429);
  }

  let body;
  try { body = await request.json(); } catch (e) {
    return json({ error: 'الطلب مش مفهوم.' }, 400);
  }
  const norm = normalizeInput(body && body.url);
  if (norm.error) return json({ error: norm.error }, 400);

  const target = norm.url;
  const guard = await assertPublicHost(new URL(target).hostname);
  if (!guard.ok) {
    if (guard.code === 'dns') {
      return json({
        ok: false, kind: 'dns', target,
        title: 'مش لاقي الموقع',
        detail: guard.reason,
        meaning: 'الاسم مش بيتحول لعنوان IP، يعني إما الاسم غلط أو النطاق مش مسجّل أو DNS واقع.',
      });
    }
    return json({ error: guard.reason }, 400);
  }

  let hop;
  try {
    hop = await followTarget(target);
  } catch (e) {
    const name = String((e && e.name) || '');
    const msg = String((e && e.message) || e || '');
    const isTimeout = /timeout|abort/i.test(name + ' ' + msg);
    const isTls = /cert|ssl|tls|handshake|self.signed/i.test(msg);
    const kind = isTimeout ? 'timeout' : isTls ? 'tls' : 'network';
    return json({
      ok: false, kind, target,
      title: isTimeout ? 'الموقع مش بيرد في الوقت المسموح'
        : isTls ? 'فيه مشكلة في شهادة الأمان (SSL/TLS)'
        : 'مش قادر أوصل للموقع',
      detail: isTimeout
        ? 'استنيت ١٢ ثانية ومفيش رد. الموقع ممكن يكون واقع أو بطيء جدًا.'
        : isTls
          ? 'الاتصال المشفّر فشل قبل أي محتوى: شهادة غير صالحة أو مش مطابقة للنطاق أو مشكلة في الترتيب بين السيرفر والشبكة.'
          : 'الاتصال اتقطع قبل أي رد من السيرفر.',
      meaning: isTimeout ? 'مفيش صفحة رجعت، فمفيش حاجة تتقاس.'
        : isTls ? 'من غير اتصال مشفّر سليم مفيش محتوى، ومفيش تقرير.'
        : 'مفيش استجابة، فمفيش حاجة تتقاس.',
    });
  }
  if (hop.error) {
    return json({
      ok: false, kind: 'dns', target,
      title: 'مش لاقي الموقع',
      detail: hop.error,
      meaning: 'الاسم مش بيتحول لعنوان صالح، فمفيش محتوى يتقاس.',
    });
  }
  const res = hop.res;
  if (!res) {
    return json({ ok: false, kind: 'network', target, title: 'مفيش رد من الموقع', detail: 'الطلب خلص من غير أي استجابة.', meaning: 'مفيش محتوى، فمفيش تقرير.' });
  }

  const verdict = classifyStatus(res.status);
  if (!verdict.ok) {
    try { await res.body?.cancel(); } catch (e) {}
    const host = new URL(hop.finalUrl).hostname;
    return json({
      ok: false, kind: verdict.kind, status: res.status, target, finalUrl: hop.finalUrl,
      title: 'مقدرتش أوصل للموقع',
      detail: 'الموقع رد بـ HTTP ' + res.status + ' من ' + host + '، والكود ده معناه إن مفيش صفحة حقيقية رجعت من السيرفر.',
      meaning: verdict.meaning,
      server: res.headers.get('server') || null,
    });
  }

  const partial = res.status >= 400 && res.status < 500;
  const headers = headerMap(res.headers);
  const setCookies = getCookies(res.headers);
  let html = '';
  try { html = await readCapped(res, BODY_CAP); } catch (e) { html = ''; }

  const wall = detectWall(headers, html);
  if (wall) {
    return json({
      ok: false, kind: 'wall', status: res.status, target, finalUrl: hop.finalUrl,
      title: 'الموقع حجب الفحص',
      detail: wall,
      meaning: 'الصفحة اللي رجعت مش صفحة الموقع، فهيدرزها وكوكيزها مش بتاعة الموقع ومش بتتقاس.',
    });
  }

  const finalUrl = hop.finalUrl;
  const origin = new URL(finalUrl).origin;
  const host = new URL(finalUrl).hostname;
  const parts = host.split('.');
  const baseDomain = parts.length > 2 ? parts.slice(-2).join('.') : host;

  // Same-origin probes only, 4 paths, nothing else.
  const probes = [];
  for (const probe of PROBE_PATHS) {
    const pUrl = origin + probe.path;
    let entry = { key: probe.key, status: null, exposed: false };
    try {
      const pr = await fetch(pUrl, {
        method: 'GET', redirect: 'manual',
        headers: { 'user-agent': UA, accept: '*/*' },
        signal: AbortSignal.timeout(8000),
      });
      entry.status = pr.status;
      const ctype = (pr.headers.get('content-type') || '').toLowerCase();
      if (pr.status === 200) {
        const text = await readCapped(pr, 20000);
        const looksHtml = ctype.includes('text/html') || /^\s*<(!doctype|html)/i.test(text);
        if (looksHtml) {
          entry.exposed = false;
          entry.note = 'الموقع رد بصفحة HTML بدل الملف، فده مش كشف للملف.';
        } else if (probe.sig) {
          entry.exposed = probe.sig.test(text);
        } else {
          try { const j = JSON.parse(text); entry.exposed = !!(j && typeof j === 'object' && (j.name || j.dependencies || j.devDependencies)); } catch (e) { entry.exposed = false; }
        }
      } else {
        try { await pr.body?.cancel(); } catch (e) {}
      }
    } catch (e) {
      entry.error = String(e && e.message ? e.message : e);
    }
    probes.push(entry);
  }

  // SPF + DMARC via DNS-over-HTTPS (JSON API)
  const [txtData, dmarcData] = await Promise.all([
    dohQuery(baseDomain, 'TXT'),
    dohQuery('_dmarc.' + baseDomain, 'TXT'),
  ]);
  const dns = {
    txt: dnsAnswers(txtData, 16).map((d) => d.replace(/"/g, '')),
    dmarc: dnsAnswers(dmarcData, 16).map((d) => d.replace(/"/g, '')),
  };

  const directoryListing = /<title>\s*Index of \/|<h1>\s*Index of \//i.test(html);

  const items = buildReport({
    requestedUrl: target, finalUrl, status: res.status, headers, html,
    setCookies, chain: hop.chain, probes, dns, baseDomain, directoryListing,
  });
  const { score, grade, deduction } = scoreOf(items);

  const findings = items
    .filter((i) => i.status === 'fail' || i.status === 'warn')
    .sort((a, b) => (b.weight || 0) - (a.weight || 0))
    .map((i) => ({
      key: i.key, group: i.group, label: i.label, status: i.status,
      severity: i.severity || (i.weight >= 15 ? 'critical' : i.weight >= 8 ? 'high' : i.weight >= 4 ? 'medium' : 'low'),
      observed: i.observed, why: i.why, fix: i.fix,
    }));

  return json({
    ok: true,
    partial,
    partialNote: partial
      ? 'الموقع رد بـ HTTP ' + res.status + ' — ده رد حقيقي من السيرفر، والهيدرز والكوكيز اللي تحت اتقرأت منه فعلًا. بس الرد نفسه ممكن يكون صفحة حجب أو صفحة مش موجودة، فالنتيجة دي مش تقييم كامل للموقع.'
      : null,
    target,
    finalUrl,
    host,
    status: res.status,
    redirects: hop.chain.slice(0, -1).map((c) => c.url + ' -> ' + c.status),
    score, grade, deduction,
    findings,
    passed: items.filter((i) => i.status === 'pass').map((i) => ({ label: i.label, observed: i.observed })),
    notChecked: NOT_CHECKED,
    summary: summaryText(items, score),
    tookMs: Date.now() - started,
    scannedAt: new Date().toISOString(),
    limits: 'فحص واحد للرابط اللي كتبته: طلب واحد للصفحة (بحد أقصى 4 تحويلات) + 4 طلبات لملفات معروفة على نفس النطاق + استعلامات DNS. مفيش زحف على صفحات تانية ومفيش فحص بورتات.',
  });
}

function arPlural(n, one, two, few, many) {
  if (n === 1) return one;
  if (n === 2) return two;
  if (n >= 3 && n <= 10) return few;
  return many;
}

function summaryText(items, score) {
  const crit = items.filter((i) => i.status === 'fail' && (i.severity === 'critical' || (i.weight || 0) >= 15)).length;
  const fails = items.filter((i) => i.status === 'fail').length;
  const warns = items.filter((i) => i.status === 'warn').length;
  const failsText = fails + ' ' + arPlural(fails, 'مشكلة', 'مشكلتين', 'مشاكل', 'مشكلة');
  const warnsText = warns + ' ' + arPlural(warns, 'ملاحظة', 'ملاحظتين', 'ملاحظات', 'ملاحظة');
  if (fails === 0 && warns === 0) return 'كل الحاجات اللي الأداة تقدر تشوفها من برّه سليمة. النتيجة ' + score + ' من 100.';
  if (fails === 0) return 'مفيش مشاكل حقيقية، بس فيه ' + warnsText + ' تقدر تحسّن بيها الحماية. النتيجة ' + score + ' من 100.';
  if (crit > 0) return 'فيه ' + crit + ' مشكلة خطيرة لازم تتصلح الأول، وإجمالي ' + failsText + ' و' + warnsText + '. النتيجة ' + score + ' من 100.';
  return 'مفيش مشاكل خطيرة، بس فيه ' + failsText + ' و' + warnsText + ' تستاهل تتصلح. النتيجة ' + score + ' من 100.';
}

// Very small in-memory limiter. Best effort: it lives per worker instance only.
const hits = new Map();
const WINDOW_MS = 10 * 60 * 1000;
const MAX_PER_WINDOW = 6;

// Best effort limiter: in-memory per instance plus the colo cache, which is
// shared by the instances serving the same datacenter. Not a global counter.
async function allowRequest(ip) {
  const now = Date.now();
  const list = (hits.get(ip) || []).filter((t) => now - t < WINDOW_MS);
  if (list.length >= MAX_PER_WINDOW) { hits.set(ip, list); return false; }
  list.push(now);
  hits.set(ip, list);
  if (hits.size > 5000) {
    for (const [k, v] of hits) {
      if (!v.length || now - v[v.length - 1] > WINDOW_MS) hits.delete(k);
    }
  }
  try {
    const cache = caches.default;
    const key = new Request('https://rate-limit.shokr-scan.internal/' + encodeURIComponent(ip));
    const prev = await cache.match(key);
    const count = prev ? Number(await prev.text()) || 0 : 0;
    if (count >= MAX_PER_WINDOW) return false;
    await cache.put(key, new Response(String(count + 1), { headers: { 'cache-control': 'max-age=600' } }));
  } catch (e) {
    /* cache unavailable: in-memory limit still applies */
  }
  return true;
}

function json(obj, status = 200) {
  return new Response(JSON.stringify(obj), {
    status,
    headers: { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' },
  });
}
