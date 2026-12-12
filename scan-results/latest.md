# نتيجة الفحص العميق — 2026-12-12 15:11 UTC

فحص آلي (Nuclei + Nikto + ZAP baseline) على المواقع المسجّلة في `.github/scan-targets.json`، وكل الطلبات من برّه وبقتل للقراءة فقط: مفيش قوالب هجومية ولا تخمين كلمات سر ولا fuzzing. النتيجة دي ملاحظات أدوات مش تقرير مخترق، وأي حاجة مش ظاهرة هنا مش معناها إنها آمنة.

## الملخص

| الموقع | Nuclei | Nikto | ZAP |
|---|---|---|---|
| https://lecture-ai-ehf.pages.dev | معلومة 11 | 3 | 0 |
| https://shokr-scan.pages.dev | معلومة 10 | 3 | 0 |
| https://shokr-store.pages.dev | معلومة 12 | 3 | 0 |
| https://shokr-tracker.vercel.app | معلومة 3 | 3 | 0 |

الإجمالي: 0 خطير، 0 عالي، 0 متوسط، 0 بسيط، 48 معلومة.

## https://lecture-ai-ehf.pages.dev

### Nuclei

- ⚪ **DNS WAF Detection** (معلومة) — `lecture-ai-ehf.pages.dev`
  - A DNS WAF was detected.
- ⚪ **Wildcard DNS Configuration - Detection** (معلومة) — `3NNVnsddgXL3W0FBOfTwJiIGkLc-3NNVnsddgXL3W0FBOfTwJiIGkLc.lecture-ai-ehf.pages.dev`
  - A wildcard DNS configuration was detected. Wildcard DNS records can resolve all subdomains to the same IP address, which may indicate a catch-all configuration. 
- ⚪ **WAF Detection** (معلومة) — `https://lecture-ai-ehf.pages.dev`
  - A web application firewall was detected.
- ⚪ **TLS Version - Detect** (معلومة) — `lecture-ai-ehf.pages.dev:443`
  - TLS version detection is a security process used to determine the version of the Transport Layer Security (TLS) protocol used by a computer or server. It is important to detect the TLS version in order to ensure secure communication between two computers or servers. 
- ⚪ **TLS Version - Detect** (معلومة) — `lecture-ai-ehf.pages.dev:443`
  - TLS version detection is a security process used to determine the version of the Transport Layer Security (TLS) protocol used by a computer or server. It is important to detect the TLS version in order to ensure secure communication between two computers or servers. 
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://lecture-ai-ehf.pages.dev`
  - This template searches for missing HTTP security headers. The impact of these missing headers can vary. 
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://lecture-ai-ehf.pages.dev`
  - This template searches for missing HTTP security headers. The impact of these missing headers can vary. 
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://lecture-ai-ehf.pages.dev`
  - This template searches for missing HTTP security headers. The impact of these missing headers can vary. 
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://lecture-ai-ehf.pages.dev`
  - This template searches for missing HTTP security headers. The impact of these missing headers can vary. 
- ⚪ **Wappalyzer Technology Detection** (معلومة) — `https://lecture-ai-ehf.pages.dev`
- ⚪ **Wappalyzer Technology Detection** (معلومة) — `https://lecture-ai-ehf.pages.dev`

### Nikto (ملاحظات)

- Target Host: lecture-ai-ehf.pages.dev
- GET /: The anti-clickjacking X-Frame-Options header is not present.
- GET /: Uncommon header 'cf-ray' found, with contents: -

## https://shokr-scan.pages.dev

### Nuclei

- ⚪ **DNS WAF Detection** (معلومة) — `shokr-scan.pages.dev`
  - A DNS WAF was detected.
- ⚪ **Wildcard DNS Configuration - Detection** (معلومة) — `3NNVp06nLRGwHltEeEo1tkmMFlM-3NNVp06nLRGwHltEeEo1tkmMFlM.shokr-scan.pages.dev`
  - A wildcard DNS configuration was detected. Wildcard DNS records can resolve all subdomains to the same IP address, which may indicate a catch-all configuration. 
- ⚪ **WAF Detection** (معلومة) — `https://shokr-scan.pages.dev`
  - A web application firewall was detected.
- ⚪ **TLS Version - Detect** (معلومة) — `shokr-scan.pages.dev:443`
  - TLS version detection is a security process used to determine the version of the Transport Layer Security (TLS) protocol used by a computer or server. It is important to detect the TLS version in order to ensure secure communication between two computers or servers. 
- ⚪ **TLS Version - Detect** (معلومة) — `shokr-scan.pages.dev:443`
  - TLS version detection is a security process used to determine the version of the Transport Layer Security (TLS) protocol used by a computer or server. It is important to detect the TLS version in order to ensure secure communication between two computers or servers. 
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-scan.pages.dev`
  - This template searches for missing HTTP security headers. The impact of these missing headers can vary. 
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-scan.pages.dev`
  - This template searches for missing HTTP security headers. The impact of these missing headers can vary. 
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-scan.pages.dev`
  - This template searches for missing HTTP security headers. The impact of these missing headers can vary. 
- ⚪ **Wappalyzer Technology Detection** (معلومة) — `https://shokr-scan.pages.dev`
- ⚪ **Form Detection** (معلومة) — `https://shokr-scan.pages.dev`
  - A template to detect HTML Forms in page response. 

### Nikto (ملاحظات)

- Target Host: shokr-scan.pages.dev
- GET /: The anti-clickjacking X-Frame-Options header is not present.
- GET /: Uncommon header 'cf-ray' found, with contents: -

## https://shokr-store.pages.dev

### Nuclei

- ⚪ **Wildcard DNS Configuration - Detection** (معلومة) — `3NNVo7bMHVjBIF2V04GjSVUazY1-3NNVo7bMHVjBIF2V04GjSVUazY1.shokr-store.pages.dev`
  - A wildcard DNS configuration was detected. Wildcard DNS records can resolve all subdomains to the same IP address, which may indicate a catch-all configuration. 
- ⚪ **DNS WAF Detection** (معلومة) — `shokr-store.pages.dev`
  - A DNS WAF was detected.
- ⚪ **WAF Detection** (معلومة) — `https://shokr-store.pages.dev`
  - A web application firewall was detected.
- ⚪ **TLS Version - Detect** (معلومة) — `shokr-store.pages.dev:443`
  - TLS version detection is a security process used to determine the version of the Transport Layer Security (TLS) protocol used by a computer or server. It is important to detect the TLS version in order to ensure secure communication between two computers or servers. 
- ⚪ **TLS Version - Detect** (معلومة) — `shokr-store.pages.dev:443`
  - TLS version detection is a security process used to determine the version of the Transport Layer Security (TLS) protocol used by a computer or server. It is important to detect the TLS version in order to ensure secure communication between two computers or servers. 
- ⚪ **Wappalyzer Technology Detection** (معلومة) — `https://shokr-store.pages.dev`
- ⚪ **Wappalyzer Technology Detection** (معلومة) — `https://shokr-store.pages.dev`
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-store.pages.dev`
  - This template searches for missing HTTP security headers. The impact of these missing headers can vary. 
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-store.pages.dev`
  - This template searches for missing HTTP security headers. The impact of these missing headers can vary. 
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-store.pages.dev`
  - This template searches for missing HTTP security headers. The impact of these missing headers can vary. 
- ⚪ **HTTP Missing Security Headers** (معلومة) — `https://shokr-store.pages.dev`
  - This template searches for missing HTTP security headers. The impact of these missing headers can vary. 
- ⚪ **Missing Subresource Integrity** (معلومة) — `https://shokr-store.pages.dev/`
  - Checks if external script and stylesheet tags in the HTML response are missing the Subresource Integrity (SRI) attribute. 

### Nikto (ملاحظات)

- Target Host: shokr-store.pages.dev
- GET /: The anti-clickjacking X-Frame-Options header is not present.
- GET /: Uncommon header 'cf-ray' found, with contents: -

## https://shokr-tracker.vercel.app

### Nuclei

- ⚪ **Wildcard DNS Configuration - Detection** (معلومة) — `3NNVoo5AHRaGIKyj9uJzDlpTc06-3NNVoo5AHRaGIKyj9uJzDlpTc06.shokr-tracker.vercel.app`
  - A wildcard DNS configuration was detected. Wildcard DNS records can resolve all subdomains to the same IP address, which may indicate a catch-all configuration. 
- ⚪ **TLS Version - Detect** (معلومة) — `shokr-tracker.vercel.app:443`
  - TLS version detection is a security process used to determine the version of the Transport Layer Security (TLS) protocol used by a computer or server. It is important to detect the TLS version in order to ensure secure communication between two computers or servers. 
- ⚪ **TLS Version - Detect** (معلومة) — `shokr-tracker.vercel.app:443`
  - TLS version detection is a security process used to determine the version of the Transport Layer Security (TLS) protocol used by a computer or server. It is important to detect the TLS version in order to ensure secure communication between two computers or servers. 

### Nikto (ملاحظات)

- Target Host: shokr-tracker.vercel.app
- GET /: The anti-clickjacking X-Frame-Options header is not present.
- GET /: Uncommon header 'refresh' found, with contents: 0;url=https://shokr-tracker.vercel.app/

---
ملفات JSON الخام لكل تشغيل موجودة في الـ artifacts بتاعة الـ workflow.
