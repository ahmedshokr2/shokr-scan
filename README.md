# Shokr Scan · فحص أمان المواقع

أداة عربية مجانية: تكتب لينك أي موقع، وتطلعلك تقرير أمان بدرجة من ١٠٠ وترتيب للحاجات اللي تتصلح الأول — كلها من برّه، من غير أي محاولة دخول.

A free Arabic-first website security scanner. Paste a URL and get a 0–100 score with findings ordered by what to fix first, using only what a server can honestly see from the outside.

**Live:** https://shokr-scan.pages.dev

---

## اللي بيفحصه · What it checks

| # | Check | ملاحظة |
|---|-------|--------|
| 1 | HTTPS + تحويل من http لـ https | |
| 2 | HSTS (`max-age`, `includeSubDomains`) | |
| 3 | CSP (موجود / Report-Only / فيه `unsafe-inline`) | |
| 4 | `X-Frame-Options` و `frame-ancestors` | منع Clickjacking |
| 5 | `X-Content-Type-Options: nosniff` | |
| 6 | `Referrer-Policy` | |
| 7 | `Permissions-Policy` | |
| 8 | خصائص الكوكيز: `Secure`, `HttpOnly`, `SameSite` | لكل كوكي في الرد |
| 9 | كشف `/.env` | بمطابقة المحتوى، مش بمجرد 200 |
| 10 | كشف `/.git/config` | بمطابقة المحتوى |
| 11 | كشف `/wrangler.toml` | بمطابقة المحتوى |
| 12 | كشف `/package.json` | بمطابقة المحتوى |
| 13 | عرض محتويات المجلدات (Directory listing) | |
| 14 | تسريب إصدار السيرفر (`Server`, `X-Powered-By`, `X-AspNet-Version`) | |
| 15 | SPF (DNS over HTTPS) | |
| 16 | DMARC ومستوى السياسة (DNS over HTTPS) | |

كل نتيجة بتقول **اللي اتشاف فعلًا**، وليه مهم، وإزاي يتصلح. أي حاجة مش ممكن تتشاف من برّه بتتعرض كـ "مش متفحصة" ومش بتتحسب نجاح.

## اللي مش بيفحصه · What it deliberately does not do

- بورتات غير 80 و443 — الطلبات دي مرفوضة أصلًا، فالأداة مش ممكن تتحول لفحص بورتات.
- ثغرات الكود نفسه: SQL Injection، XSS، IDOR، تجاوز الصلاحيات.
- أي حاجة بعد تسجيل الدخول.
- نسخة TLS والخوارزميات بالتفصيل.
- السيرفرات الفرعية، أو أي صفحة غير اللينك اللي كتبته.
- المالوير وقوائم الحظر، و DNSSEC و DKIM.

## لما الموقع ميردّش · When the site cannot be reached

الأداة بتفرّق بين تلات حالات، ومش بتطلع درجة في أول اتنين:

- **مفيش محتوى خالص** (HTTP 5xx، وأخطاء Cloudflare زي 520/521/522/523/525/526/530، أو مهلة، أو فشل DNS، أو فشل شهادة SSL، أو صفحة تحدي/حجب زي "Just a moment…"): بتظهر رسالة «مقدرتش أوصل للموقع» مع الكود ومعناه بالعربي، ومفيش درجة ومفيش أي نتيجة عن الهيدرز أو الكوكيز — لأن اللي كان هيتقاس هو صفحة الخطأ نفسها.
- **رد 4xx حقيقي من الموقع** (403 من WAF، 404): الهيدرز اللي في الرد حقيقية وبتتحسب، بس التقرير بيطلع معلَّم «تقييم جزئي» مع تنبيه إن الرد ممكن يكون صفحة حجب أو صفحة مش موجودة، فمش تقييم كامل للموقع.
- **رد 200 عادي**: تقرير كامل.

فيه اختبارات انحدار لكل الحالات دي في `local-test.mjs` (`node local-test.mjs`، ٣٣ فحص).

## حدود الأمان · Safety limits

- طلب واحد للّينك اللي كتبته (بحد أقصى ٤ تحويلات، ١٢ ثانية مهلة) + ٤ طلبات لملفات معروفة على نفس النطاق. مفيش زحف ولا فحص بورتات ولا تخمين.
- بيرفض أي حاجة غير `http`/`https`، وأي بورت غير 80/443، وأي لينك فيه اسم مستخدم أو باسورد.
- بيمنع العناوين الداخلية والمحجوزة بعد حل الـ DNS: `localhost`, `10/8`, `172.16/12`, `192.168/16`, `169.254/16`, `127/8`, `100.64/10`, `::1`, `fc00::/7`, `fe80::/10`.
- محدود بـ ٦ فحوصات كل ١٠ دقايق لكل IP.

## الفحص العميق على GitHub Actions · Deep scan workflow

`.github/workflows/deep-scan.yml` بيشغّل تلات أدوات على مواقعك، كلها **قراءة فقط**:

| الأداة | بتعمل إيه | مقيّدة إزاي |
|---|---|---|
| Nuclei | قوالب كشف معروفة + قوالب الهيدرز والإعدادات الغلط | مستثنى بالقوالب: `intrusive`, `fuzz`, `fuzzing`, `bruteforce`, `dos`, `default-logins` — مفيش أي قالب هجومي |
| Nikto | ملفات وإعدادات مكشوفة | `-Tuning 23b` بس (misconfiguration + disclosure + identification)، بدون اختبارات الحقن أو الـ DoS |
| ZAP | فحص سلبي (baseline) | baseline مش active scan: بيلف على الموقع ويقرا الردود، مش بيهاجم |

**متحطش في القائمة غير مواقعك انت.** الملف `.github/scan-targets.json` هو المصدر الوحيد للأهداف، والـ workflow بيرفض أي دومين مش مكتوب فيه.

### تشغيله · How to run it

1. من الريبو: تبويب **Actions** → **Deep scan (read-only)** → **Run workflow**.
2. اختياريًا اكتب دومين واحد من القائمة في خانة `target` لو عايز تفحصه لوحده.
3. أو سيبه يشتغل لوحده كل يوم اثنين 04:17 بتوقيت القاهرة.

عايز تضيف موقع؟ عدّل `.github/scan-targets.json` واعمل commit — مفيش أي حاجة تانية.

### النتيجة · Output

- `scan-results/latest.md` — ملخص عربي بكل التشغيلات، وبيتعمل commit تلقائي بعد كل run.
- `scan-results/runs/YYYY-MM-DD.md` — نسخة محفوظة لكل يوم.
- الـ **artifacts** في صفحة الـ run فيها JSON الخام (`nuclei.jsonl`, `nikto.txt`, `zap/zap.json`).

الريبو public، فدقايق Actions مجانية. التشغيل بياخد حوالي ١٠ دقايق لأربع مواقع (كل موقع في job لوحده، وبحد أقصى ٢٥ دقيقة للـ job).

**مهم:** النتيجة دي ملاحظات أدوات آلية. مفيش فيها أي محاولة دخول أو استغلال ثغرة، وأي حاجة مش ظاهرة فيها مش معناها إن الموقع سليم — الأدوات دي مش بديل عن مراجعة كود.

## البنية · Structure

```
functions/api/scan.js   Cloudflare Pages Function — كل الفحص هنا
public/index.html       الواجهة
public/app.js           عرض النتائج
public/styles.css       التصميم (RTL، mobile-first)
public/_headers         هيدرز أمان للموقع نفسه
local-test.mjs          اختبارات انحدار + تشغيل الفحص من غير نشر (node local-test.mjs)
.github/workflows/      Deep scan على GitHub Actions (Nuclei + Nikto + ZAP baseline)
.github/scan-targets.json  قائمة المواقع اللي بتتفحص (مواقعك انت بس)
scripts/                قراءة القائمة + توليد الملخص العربي
```

## التشغيل محليًا · Run locally

```bash
npm install -g wrangler
wrangler pages dev public
# أو اختبار منطق الفحص مباشرة:
node local-test.mjs https://example.com
```

## النشر على Cloudflare Pages · Deploy

```bash
wrangler pages project create shokr-scan --production-branch main
wrangler pages deploy public --project-name shokr-scan --branch main
```

الواجهة ملفات ثابتة، والفحص كله في `functions/api/scan.js` كـ Pages Function. مفيش قاعدة بيانات ومفيش تخزين لأي نتيجة فحص.

## الترخيص · License

MIT
