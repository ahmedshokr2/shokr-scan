# نتيجة الفحص العميق — 2026-12-12 16:23 UTC

فحص آلي (Nuclei + Nikto + ZAP baseline) على المواقع المسجّلة في `.github/scan-targets.json`. كل الأدوات قراءة فقط: مفيش قوالب هجومية، ولا تخمين كلمات سر، ولا fuzzing، ولا استغلال ثغرة.

النتيجة دي ملاحظات أدوات مش تقرير مخترق. أي حاجة مش ظاهرة هنا مش معناها إنها آمنة، وأي أداة ماشتغلتش مكتوب جنبها إنها ماشتغلتش.

## تصريح الفحص

- الموقع: https://shokr-scan.pages.dev
- النص اللي اتقبل: أقر بأني مالك الموقع أو معايا تصريح مكتوب بفحصه
- وقت الإقرار: 2026-12-12T16:16:03.027Z
- بصمة النص (SHA-256): `07fa7ef6da7d52addb49c224dbde07d2b23bae49cb269cb1bfedccbb177c821b`

## الملخص

| الموقع | Nuclei | Nikto | ZAP |
|---|---|---|---|
| https://shokr-scan.pages.dev | معلومة 11 | 2 | 5 |

الإجمالي: 0 خطير، 0 عالي، 1 متوسط، 1 بسيط، 16 معلومة.

## https://shokr-scan.pages.dev

### Nuclei

- ⚪ **DNS WAF Detection** (معلومة) — `shokr-scan.pages.dev`
  - الاختبار: `cloudflare`
- ⚪ **WAF Detection** (معلومة) — `https://shokr-scan.pages.dev`
  - الاختبار: `cloudflare`
- ⚪ **TLS Version - Detect** (معلومة) — `shokr-scan.pages.dev:443`
  - اتشاف: `tls12`
- ⚪ **TLS Version - Detect** (معلومة) — `shokr-scan.pages.dev:443`
  - اتشاف: `tls13`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-scan.pages.dev`
  - الاختبار: `x-permitted-cross-domain-policies`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-scan.pages.dev`
  - الاختبار: `cross-origin-embedder-policy`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-scan.pages.dev`
  - الاختبار: `cross-origin-resource-policy`
- ⚪ **Wappalyzer Technology Detection** (معلومة) — `https://shokr-scan.pages.dev`
  - الاختبار: `cloudflare`
- ⚪ **Detect SSL Certificate Issuer** (معلومة) — `shokr-scan.pages.dev:443`
  - اتشاف: `Let's Encrypt`
- ⚪ **SSL DNS Names** (معلومة) — `shokr-scan.pages.dev:443`
  - اتشاف: `shokr-scan.pages.dev`، `*.shokr-scan.pages.dev`
- ⚪ **Wildcard TLS Certificate** (معلومة) — `shokr-scan.pages.dev:443`
  - اتشاف: ` SAN: [*.shokr-scan.pages.dev shokr-scan.pages.dev]`، `CN: shokr-scan.pages.dev`

### ZAP (فحص سلبي)

- 🟠 **Cross-Domain Misconfiguration** (متوسط) — `https://shokr-scan.pages.dev`
  - Web browser data loading may be possible, due to a Cross Origin Resource Sharing (CORS) misconfiguration on the web server.
- 🟡 **Cross-Origin-Embedder-Policy Header Missing or Invalid** (بسيط) — `https://shokr-scan.pages.dev`
  - Cross-Origin-Embedder-Policy header is a response header that prevents a document from loading any cross-origin resources that don't explicitly grant the document permission (using CORP or CORS).
- ⚪ **Modern Web Application** (معلومة) — `https://shokr-scan.pages.dev`
  - The application appears to be a modern web application. If you need to explore it automatically then the Client Spider may well be more effective than the standard one.
- ⚪ **Re-examine Cache-control Directives** (معلومة) — `https://shokr-scan.pages.dev`
  - The cache-control header has not been set properly or is missing, allowing the browser and proxies to cache content. For static assets like css, js, or image files this might be intended, however, the resources should be reviewed to ensure that no sensitive content will be cached.
- ⚪ **Storable but Non-Cacheable Content** (معلومة) — `https://shokr-scan.pages.dev`
  - The response contents are storable by caching components such as proxy servers, but will not be retrieved directly from the cache, without validating the request upstream, in response to similar requests from other users.

### Nikto (ملاحظات)

- GET /: The anti-clickjacking X-Frame-Options header is not present.
- GET /: Uncommon header 'cf-ray' found, with contents: -

---
ملفات JSON الخام لكل تشغيل موجودة في الـ artifacts بتاعة الـ workflow.
