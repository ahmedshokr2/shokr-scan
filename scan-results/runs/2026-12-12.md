# نتيجة الفحص العميق — 2026-12-12 16:13 UTC

فحص آلي (Nuclei + Nikto + ZAP baseline) على المواقع المسجّلة في `.github/scan-targets.json`. كل الأدوات قراءة فقط: مفيش قوالب هجومية، ولا تخمين كلمات سر، ولا fuzzing، ولا استغلال ثغرة.

النتيجة دي ملاحظات أدوات مش تقرير مخترق. أي حاجة مش ظاهرة هنا مش معناها إنها آمنة، وأي أداة ماشتغلتش مكتوب جنبها إنها ماشتغلتش.

## تصريح الفحص

- الموقع: https://shokr-scan.pages.dev
- النص اللي اتقبل: declared
- وقت الإقرار: 2026-12-12T16:02:00Z
- بصمة النص (SHA-256): `manual-verification-run`

## الملخص

| الموقع | Nuclei | Nikto | ZAP |
|---|---|---|---|
| https://shokr-scan.pages.dev | معلومة 11 | 2 | ماشتغلتش |

الإجمالي: 0 خطير، 0 عالي، 0 متوسط، 0 بسيط، 13 معلومة.

## https://shokr-scan.pages.dev

> **ZAP:** ⚠️ الأداة رجعت بكود 0 ومفيش ناتج (شوف لوج الـ run).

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
  - الاختبار: `x-permitted-cross-domain-policies`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-scan.pages.dev`
  - الاختبار: `cross-origin-embedder-policy`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-scan.pages.dev`
  - الاختبار: `cross-origin-resource-policy`
- ⚪ **Detect SSL Certificate Issuer** (معلومة) — `shokr-scan.pages.dev:443`
  - اتشاف: `Let's Encrypt`
- ⚪ **SSL DNS Names** (معلومة) — `shokr-scan.pages.dev:443`
  - اتشاف: `*.shokr-scan.pages.dev`، `shokr-scan.pages.dev`
- ⚪ **Wildcard TLS Certificate** (معلومة) — `shokr-scan.pages.dev:443`
  - اتشاف: `CN: shokr-scan.pages.dev`، ` SAN: [*.shokr-scan.pages.dev shokr-scan.pages.dev]`

### Nikto (ملاحظات)

- GET /: The anti-clickjacking X-Frame-Options header is not present.
- GET /: Uncommon header 'cf-ray' found, with contents: -

---
ملفات JSON الخام لكل تشغيل موجودة في الـ artifacts بتاعة الـ workflow.
