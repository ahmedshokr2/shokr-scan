# نتيجة الفحص العميق — 2026-12-21 09:09 UTC

فحص آلي (Nuclei + Nikto + ZAP baseline) على المواقع المسجّلة في `.github/scan-targets.json`. كل الأدوات قراءة فقط: مفيش قوالب هجومية، ولا تخمين كلمات سر، ولا fuzzing، ولا استغلال ثغرة.

النتيجة دي ملاحظات أدوات مش تقرير مخترق. أي حاجة مش ظاهرة هنا مش معناها إنها آمنة، وأي أداة ماشتغلتش مكتوب جنبها إنها ماشتغلتش.

## الملخص

| الموقع | Nuclei | Nikto | ZAP |
|---|---|---|---|
| https://lecture-ai-ehf.pages.dev | معلومة 15 | 2 | 10 |
| https://shokr-scan.pages.dev | معلومة 11 | 2 | 5 |
| https://shokr-store.pages.dev | معلومة 14 | 2 | 8 |
| https://shokr-tracker.vercel.app | معلومة 16 | 2 | 6 |

الإجمالي: 0 خطير، 0 عالي، 9 متوسط، 8 بسيط، 76 معلومة.

## https://lecture-ai-ehf.pages.dev

### Nuclei

- ⚪ **DNS WAF Detection** (معلومة) — `lecture-ai-ehf.pages.dev`
  - الاختبار: `cloudflare`
- ⚪ **WAF Detection** (معلومة) — `https://lecture-ai-ehf.pages.dev`
  - الاختبار: `cloudflare`
- ⚪ **TLS Version - Detect** (معلومة) — `lecture-ai-ehf.pages.dev:443`
  - اتشاف: `tls12`
- ⚪ **TLS Version - Detect** (معلومة) — `lecture-ai-ehf.pages.dev:443`
  - اتشاف: `tls13`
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
- ⚪ **Exposed File Upload Form** (معلومة) — `https://lecture-ai-ehf.pages.dev`
- ⚪ **Weak Content Security Policy - Detect** (معلومة) — `https://lecture-ai-ehf.pages.dev`
  - اتشاف: `default-src 'self'; script-src 'self' 'unsafe-inline' https://cdn.jsdelivr.net https://unpkg.com https://accounts.google.com; style-src 'self' 'unsafe-inline' h`
- ⚪ **Detect SSL Certificate Issuer** (معلومة) — `lecture-ai-ehf.pages.dev:443`
  - اتشاف: `Let's Encrypt`
- ⚪ **SSL DNS Names** (معلومة) — `lecture-ai-ehf.pages.dev:443`
  - اتشاف: `*.lecture-ai-ehf.pages.dev`، `lecture-ai-ehf.pages.dev`
- ⚪ **Wildcard TLS Certificate** (معلومة) — `lecture-ai-ehf.pages.dev:443`
  - اتشاف: `CN: lecture-ai-ehf.pages.dev`، ` SAN: [*.lecture-ai-ehf.pages.dev lecture-ai-ehf.pages.dev]`

### ZAP (فحص سلبي)

- 🟠 **CSP: script-src unsafe-inline** (متوسط) — `https://lecture-ai-ehf.pages.dev`
  - Content Security Policy (CSP) is an added layer of security that helps to detect and mitigate certain types of attacks. Including (but not limited to) Cross Site Scripting (XSS), and data injection attacks. These attacks are used for everything from data theft to site defacement or distribution of m
- 🟠 **CSP: style-src unsafe-inline** (متوسط) — `https://lecture-ai-ehf.pages.dev`
  - Content Security Policy (CSP) is an added layer of security that helps to detect and mitigate certain types of attacks. Including (but not limited to) Cross Site Scripting (XSS), and data injection attacks. These attacks are used for everything from data theft to site defacement or distribution of m
- 🟠 **Cross-Domain Misconfiguration** (متوسط) — `https://lecture-ai-ehf.pages.dev`
  - Web browser data loading may be possible, due to a Cross Origin Resource Sharing (CORS) misconfiguration on the web server.
- 🟠 **Sub Resource Integrity Attribute Missing** (متوسط) — `https://lecture-ai-ehf.pages.dev`
  - The integrity attribute is missing on a script or link tag served by an external server. The integrity tag prevents an attacker who have gained access to this server from injecting a malicious content.
- 🟡 **Cross-Origin-Embedder-Policy Header Missing or Invalid** (بسيط) — `https://lecture-ai-ehf.pages.dev`
  - Cross-Origin-Embedder-Policy header is a response header that prevents a document from loading any cross-origin resources that don't explicitly grant the document permission (using CORP or CORS).
- 🟡 **Cross-Origin-Opener-Policy Header Missing or Invalid** (بسيط) — `https://lecture-ai-ehf.pages.dev`
  - Cross-Origin-Opener-Policy header is a response header that allows a site to control if others included documents share the same browsing context. Sharing the same browsing context with untrusted documents might lead to data leak.
- ⚪ **Modern Web Application** (معلومة) — `https://lecture-ai-ehf.pages.dev`
  - The application appears to be a modern web application. If you need to explore it automatically then the Client Spider may well be more effective than the standard one.
- ⚪ **Non-Storable Content** (معلومة) — `https://lecture-ai-ehf.pages.dev/privacy.html`
  - The response contents are not storable by caching components such as proxy servers. If the response does not contain sensitive, personal or user-specific information, it may benefit from being stored and cached, to improve performance.
- ⚪ **Re-examine Cache-control Directives** (معلومة) — `https://lecture-ai-ehf.pages.dev`
  - The cache-control header has not been set properly or is missing, allowing the browser and proxies to cache content. For static assets like css, js, or image files this might be intended, however, the resources should be reviewed to ensure that no sensitive content will be cached.
- ⚪ **Storable but Non-Cacheable Content** (معلومة) — `https://lecture-ai-ehf.pages.dev`
  - The response contents are storable by caching components such as proxy servers, but will not be retrieved directly from the cache, without validating the request upstream, in response to similar requests from other users.

### Nikto (ملاحظات)

- GET /: The anti-clickjacking X-Frame-Options header is not present.
- GET /: Uncommon header 'cf-ray' found, with contents: -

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
  - اتشاف: `*.shokr-scan.pages.dev`، `shokr-scan.pages.dev`
- ⚪ **Wildcard TLS Certificate** (معلومة) — `shokr-scan.pages.dev:443`
  - اتشاف: `CN: shokr-scan.pages.dev`، ` SAN: [*.shokr-scan.pages.dev shokr-scan.pages.dev]`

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

## https://shokr-store.pages.dev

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
  - الاختبار: `cross-origin-embedder-policy`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-store.pages.dev`
  - الاختبار: `cross-origin-opener-policy`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-store.pages.dev`
  - الاختبار: `cross-origin-resource-policy`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-store.pages.dev`
  - الاختبار: `x-permitted-cross-domain-policies`
- ⚪ **Detect SSL Certificate Issuer** (معلومة) — `shokr-store.pages.dev:443`
  - اتشاف: `Let's Encrypt`
- ⚪ **SSL DNS Names** (معلومة) — `shokr-store.pages.dev:443`
  - اتشاف: `*.shokr-store.pages.dev`، `shokr-store.pages.dev`
- ⚪ **Wildcard TLS Certificate** (معلومة) — `shokr-store.pages.dev:443`
  - اتشاف: ` SAN: [*.shokr-store.pages.dev shokr-store.pages.dev]`، `CN: shokr-store.pages.dev`

### ZAP (فحص سلبي)

- 🟠 **CSP: style-src unsafe-inline** (متوسط) — `https://shokr-store.pages.dev`
  - Content Security Policy (CSP) is an added layer of security that helps to detect and mitigate certain types of attacks. Including (but not limited to) Cross Site Scripting (XSS), and data injection attacks. These attacks are used for everything from data theft to site defacement or distribution of m
- 🟠 **Cross-Domain Misconfiguration** (متوسط) — `https://shokr-store.pages.dev`
  - Web browser data loading may be possible, due to a Cross Origin Resource Sharing (CORS) misconfiguration on the web server.
- 🟠 **Sub Resource Integrity Attribute Missing** (متوسط) — `https://shokr-store.pages.dev`
  - The integrity attribute is missing on a script or link tag served by an external server. The integrity tag prevents an attacker who have gained access to this server from injecting a malicious content.
- 🟡 **Cross-Origin-Embedder-Policy Header Missing or Invalid** (بسيط) — `https://shokr-store.pages.dev`
  - Cross-Origin-Embedder-Policy header is a response header that prevents a document from loading any cross-origin resources that don't explicitly grant the document permission (using CORP or CORS).
- 🟡 **Cross-Origin-Opener-Policy Header Missing or Invalid** (بسيط) — `https://shokr-store.pages.dev`
  - Cross-Origin-Opener-Policy header is a response header that allows a site to control if others included documents share the same browsing context. Sharing the same browsing context with untrusted documents might lead to data leak.
- ⚪ **Modern Web Application** (معلومة) — `https://shokr-store.pages.dev`
  - The application appears to be a modern web application. If you need to explore it automatically then the Client Spider may well be more effective than the standard one.
- ⚪ **Re-examine Cache-control Directives** (معلومة) — `https://shokr-store.pages.dev`
  - The cache-control header has not been set properly or is missing, allowing the browser and proxies to cache content. For static assets like css, js, or image files this might be intended, however, the resources should be reviewed to ensure that no sensitive content will be cached.
- ⚪ **Storable but Non-Cacheable Content** (معلومة) — `https://shokr-store.pages.dev`
  - The response contents are storable by caching components such as proxy servers, but will not be retrieved directly from the cache, without validating the request upstream, in response to similar requests from other users.

### Nikto (ملاحظات)

- GET /: The anti-clickjacking X-Frame-Options header is not present.
- GET /: Uncommon header 'cf-ray' found, with contents: -

## https://shokr-tracker.vercel.app

### Nuclei

- ⚪ **TLS Version - Detect** (معلومة) — `shokr-tracker.vercel.app:443`
  - اتشاف: `tls12`
- ⚪ **TLS Version - Detect** (معلومة) — `shokr-tracker.vercel.app:443`
  - اتشاف: `tls13`
- ⚪ **Wappalyzer Technology Detection** (معلومة) — `https://shokr-tracker.vercel.app`
  - الاختبار: `astro`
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
  - الاختبار: `strict-transport-security`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-tracker.vercel.app`
  - الاختبار: `cross-origin-embedder-policy`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-tracker.vercel.app`
  - الاختبار: `cross-origin-opener-policy`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-tracker.vercel.app`
  - الاختبار: `cross-origin-resource-policy`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-tracker.vercel.app`
  - الاختبار: `content-security-policy`
- ⚪ **Detect SSL Certificate Issuer** (معلومة) — `shokr-tracker.vercel.app:443`
  - اتشاف: `Google Trust Services`
- ⚪ **SSL DNS Names** (معلومة) — `shokr-tracker.vercel.app:443`
  - اتشاف: `*.vercel.app`
- ⚪ **Wildcard TLS Certificate** (معلومة) — `shokr-tracker.vercel.app:443`
  - اتشاف: `CN: *.vercel.app`، ` SAN: [*.vercel.app]`

### ZAP (فحص سلبي)

- 🟠 **Content Security Policy (CSP) Header Not Set** (متوسط) — `https://shokr-tracker.vercel.app`
  - Content Security Policy (CSP) is an added layer of security that helps to detect and mitigate certain types of attacks, including Cross Site Scripting (XSS) and data injection attacks. These attacks are used for everything from data theft to site defacement or distribution of malware. CSP provides a
- 🟡 **Permissions Policy Header Not Set** (بسيط) — `https://shokr-tracker.vercel.app`
  - Permissions Policy Header is an added layer of security that helps to restrict from unauthorized access or usage of browser/client features by web resources. This policy ensures the user privacy by limiting or specifying the features of the browsers can be used by the web resources. Permissions Poli
- 🟡 **Strict-Transport-Security Header Not Set** (بسيط) — `https://shokr-tracker.vercel.app`
  - HTTP Strict Transport Security (HSTS) is a web security policy mechanism whereby a web server declares that complying user agents (such as a web browser) are to interact with it using only secure HTTPS connections (i.e. HTTP layered over TLS/SSL). HSTS is an IETF standards track protocol and is spec
- 🟡 **Timestamp Disclosure - Unix** (بسيط) — `https://shokr-tracker.vercel.app`
  - A timestamp was disclosed by the application/web server. - Unix
- ⚪ **Modern Web Application** (معلومة) — `https://shokr-tracker.vercel.app`
  - The application appears to be a modern web application. If you need to explore it automatically then the Client Spider may well be more effective than the standard one.
- ⚪ **Non-Storable Content** (معلومة) — `https://shokr-tracker.vercel.app`
  - The response contents are not storable by caching components such as proxy servers. If the response does not contain sensitive, personal or user-specific information, it may benefit from being stored and cached, to improve performance.

### Nikto (ملاحظات)

- GET /: The anti-clickjacking X-Frame-Options header is not present.
- GET /: Uncommon header 'refresh' found, with contents: 0;url=https://shokr-tracker.vercel.app/

---
ملفات JSON الخام لكل تشغيل موجودة في الـ artifacts بتاعة الـ workflow.
