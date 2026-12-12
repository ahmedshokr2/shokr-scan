# نتيجة الفحص العميق — 2026-12-12 15:20 UTC

فحص آلي (Nuclei + Nikto + ZAP baseline) على المواقع المسجّلة في `.github/scan-targets.json`. كل الأدوات قراءة فقط: مفيش قوالب هجومية، ولا تخمين كلمات سر، ولا fuzzing، ولا استغلال ثغرة.

النتيجة دي ملاحظات أدوات مش تقرير مخترق. أي حاجة مش ظاهرة هنا مش معناها إنها آمنة، وأي أداة ماشتغلتش مكتوب جنبها إنها ماشتغلتش.

## الملخص

| الموقع | Nuclei | Nikto | ZAP |
|---|---|---|---|
| https://lecture-ai-ehf.pages.dev | معلومة 15 | 2 | ماشتغلتش |
| https://shokr-scan.pages.dev | معلومة 11 | 2 | ماشتغلتش |
| https://shokr-store.pages.dev | معلومة 14 | 2 | ماشتغلتش |
| https://shokr-tracker.vercel.app | معلومة 16 | 2 | ماشتغلتش |

الإجمالي: 0 خطير، 0 عالي، 0 متوسط، 0 بسيط، 64 معلومة.

## https://lecture-ai-ehf.pages.dev

> **ZAP:** ⚠️ الأداة رجعت بكود 127 ومفيش ناتج (شوف لوج الـ run).

### Nuclei

- ⚪ **DNS WAF Detection** (معلومة) — `lecture-ai-ehf.pages.dev`
  - الاختبار: `cloudflare`
- ⚪ **WAF Detection** (معلومة) — `https://lecture-ai-ehf.pages.dev`
  - الاختبار: `cloudflare`
- ⚪ **TLS Version - Detect** (معلومة) — `lecture-ai-ehf.pages.dev:443`
  - اتشاف: `tls12`
- ⚪ **TLS Version - Detect** (معلومة) — `lecture-ai-ehf.pages.dev:443`
  - اتشاف: `tls13`
- ⚪ **Exposed File Upload Form** (معلومة) — `https://lecture-ai-ehf.pages.dev`
- ⚪ **Weak Content Security Policy - Detect** (معلومة) — `https://lecture-ai-ehf.pages.dev`
  - اتشاف: `default-src 'self'; script-src 'self' 'unsafe-inline' https://cdn.jsdelivr.net https://unpkg.com; style-src 'self' 'unsafe-inline' https://fonts.googleapis.com;`
- ⚪ **Wappalyzer Technology Detection** (معلومة) — `https://lecture-ai-ehf.pages.dev`
  - الاختبار: `google-font-api`
- ⚪ **Wappalyzer Technology Detection** (معلومة) — `https://lecture-ai-ehf.pages.dev`
  - الاختبار: `cloudflare`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://lecture-ai-ehf.pages.dev`
  - الاختبار: `x-permitted-cross-domain-policies`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://lecture-ai-ehf.pages.dev`
  - الاختبار: `cross-origin-embedder-policy`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://lecture-ai-ehf.pages.dev`
  - الاختبار: `cross-origin-opener-policy`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://lecture-ai-ehf.pages.dev`
  - الاختبار: `cross-origin-resource-policy`
- ⚪ **Detect SSL Certificate Issuer** (معلومة) — `lecture-ai-ehf.pages.dev:443`
  - اتشاف: `Let's Encrypt`
- ⚪ **SSL DNS Names** (معلومة) — `lecture-ai-ehf.pages.dev:443`
  - اتشاف: `*.lecture-ai-ehf.pages.dev`، `lecture-ai-ehf.pages.dev`
- ⚪ **Wildcard TLS Certificate** (معلومة) — `lecture-ai-ehf.pages.dev:443`
  - اتشاف: `CN: lecture-ai-ehf.pages.dev`، ` SAN: [*.lecture-ai-ehf.pages.dev lecture-ai-ehf.pages.dev]`

### Nikto (ملاحظات)

- GET /: The anti-clickjacking X-Frame-Options header is not present.
- GET /: Uncommon header 'cf-ray' found, with contents: -

## https://shokr-scan.pages.dev

> **ZAP:** ⚠️ الأداة رجعت بكود 127 ومفيش ناتج (شوف لوج الـ run).

### Nuclei

- ⚪ **DNS WAF Detection** (معلومة) — `shokr-scan.pages.dev`
  - الاختبار: `cloudflare`
- ⚪ **WAF Detection** (معلومة) — `https://shokr-scan.pages.dev`
  - الاختبار: `cloudflare`
- ⚪ **TLS Version - Detect** (معلومة) — `shokr-scan.pages.dev:443`
  - اتشاف: `tls12`
- ⚪ **TLS Version - Detect** (معلومة) — `shokr-scan.pages.dev:443`
  - اتشاف: `tls13`
- ⚪ **Wappalyzer Technology Detection** (معلومة) — `https://shokr-scan.pages.dev`
  - الاختبار: `cloudflare`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-scan.pages.dev`
  - الاختبار: `cross-origin-resource-policy`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-scan.pages.dev`
  - الاختبار: `x-permitted-cross-domain-policies`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-scan.pages.dev`
  - الاختبار: `cross-origin-embedder-policy`
- ⚪ **Detect SSL Certificate Issuer** (معلومة) — `shokr-scan.pages.dev:443`
  - اتشاف: `Let's Encrypt`
- ⚪ **SSL DNS Names** (معلومة) — `shokr-scan.pages.dev:443`
  - اتشاف: `*.shokr-scan.pages.dev`، `shokr-scan.pages.dev`
- ⚪ **Wildcard TLS Certificate** (معلومة) — `shokr-scan.pages.dev:443`
  - اتشاف: `CN: shokr-scan.pages.dev`، ` SAN: [*.shokr-scan.pages.dev shokr-scan.pages.dev]`

### Nikto (ملاحظات)

- GET /: The anti-clickjacking X-Frame-Options header is not present.
- GET /: Uncommon header 'cf-ray' found, with contents: -

## https://shokr-store.pages.dev

> **ZAP:** ⚠️ الأداة رجعت بكود 127 ومفيش ناتج (شوف لوج الـ run).

### Nuclei

- ⚪ **DNS WAF Detection** (معلومة) — `shokr-store.pages.dev`
  - الاختبار: `cloudflare`
- ⚪ **WAF Detection** (معلومة) — `https://shokr-store.pages.dev`
  - الاختبار: `cloudflare`
- ⚪ **TLS Version - Detect** (معلومة) — `shokr-store.pages.dev:443`
  - اتشاف: `tls12`
- ⚪ **TLS Version - Detect** (معلومة) — `shokr-store.pages.dev:443`
  - اتشاف: `tls13`
- ⚪ **Wappalyzer Technology Detection** (معلومة) — `https://shokr-store.pages.dev`
  - الاختبار: `google-font-api`
- ⚪ **Wappalyzer Technology Detection** (معلومة) — `https://shokr-store.pages.dev`
  - الاختبار: `cloudflare`
- ⚪ **Missing Subresource Integrity** (معلومة) — `https://shokr-store.pages.dev/`
  - اتشاف: `https://fonts.googleapis.com/css2?family=Cairo:wght@300;400;600;700;800;900&family=Anton&display=swap`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-store.pages.dev`
  - الاختبار: `x-permitted-cross-domain-policies`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-store.pages.dev`
  - الاختبار: `cross-origin-embedder-policy`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-store.pages.dev`
  - الاختبار: `cross-origin-opener-policy`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-store.pages.dev`
  - الاختبار: `cross-origin-resource-policy`
- ⚪ **Detect SSL Certificate Issuer** (معلومة) — `shokr-store.pages.dev:443`
  - اتشاف: `Let's Encrypt`
- ⚪ **SSL DNS Names** (معلومة) — `shokr-store.pages.dev:443`
  - اتشاف: `*.shokr-store.pages.dev`، `shokr-store.pages.dev`
- ⚪ **Wildcard TLS Certificate** (معلومة) — `shokr-store.pages.dev:443`
  - اتشاف: `CN: shokr-store.pages.dev`، ` SAN: [*.shokr-store.pages.dev shokr-store.pages.dev]`

### Nikto (ملاحظات)

- GET /: The anti-clickjacking X-Frame-Options header is not present.
- GET /: Uncommon header 'cf-ray' found, with contents: -

## https://shokr-tracker.vercel.app

> **ZAP:** ⚠️ الأداة رجعت بكود 127 ومفيش ناتج (شوف لوج الـ run).

### Nuclei

- ⚪ **TLS Version - Detect** (معلومة) — `shokr-tracker.vercel.app:443`
  - اتشاف: `tls12`
- ⚪ **TLS Version - Detect** (معلومة) — `shokr-tracker.vercel.app:443`
  - اتشاف: `tls13`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-tracker.vercel.app`
  - الاختبار: `strict-transport-security`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-tracker.vercel.app`
  - الاختبار: `permissions-policy`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-tracker.vercel.app`
  - الاختبار: `x-frame-options`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-tracker.vercel.app`
  - الاختبار: `x-content-type-options`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-tracker.vercel.app`
  - الاختبار: `x-permitted-cross-domain-policies`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-tracker.vercel.app`
  - الاختبار: `referrer-policy`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-tracker.vercel.app`
  - الاختبار: `cross-origin-resource-policy`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-tracker.vercel.app`
  - الاختبار: `content-security-policy`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-tracker.vercel.app`
  - الاختبار: `cross-origin-embedder-policy`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-tracker.vercel.app`
  - الاختبار: `cross-origin-opener-policy`
- ⚪ **Wappalyzer Technology Detection** (معلومة) — `https://shokr-tracker.vercel.app`
  - الاختبار: `astro`
- ⚪ **Detect SSL Certificate Issuer** (معلومة) — `shokr-tracker.vercel.app:443`
  - اتشاف: `Google Trust Services`
- ⚪ **SSL DNS Names** (معلومة) — `shokr-tracker.vercel.app:443`
  - اتشاف: `*.vercel.app`
- ⚪ **Wildcard TLS Certificate** (معلومة) — `shokr-tracker.vercel.app:443`
  - اتشاف: `CN: *.vercel.app`، ` SAN: [*.vercel.app]`

### Nikto (ملاحظات)

- GET /: The anti-clickjacking X-Frame-Options header is not present.
- GET /: Uncommon header 'refresh' found, with contents: 0;url=https://shokr-tracker.vercel.app/

---
ملفات JSON الخام لكل تشغيل موجودة في الـ artifacts بتاعة الـ workflow.
