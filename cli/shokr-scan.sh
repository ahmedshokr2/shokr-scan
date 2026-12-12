#!/usr/bin/env bash
# Shokr Scan CLI — فحص أمان موقع من التيرمنال.
# للاستخدام على المواقع اللي بتملكها أو معاك تصريح بفحصها.
set -uo pipefail

VERSION="1.0"
UA="ShokrScan-CLI/${VERSION}"
TIMEOUT=12
DEEP=0
OUTDIR="."
TARGET=""

usage() {
  cat <<'USAGE'
الاستخدام:
  ./shokr-scan.sh <url> [خيارات]

الخيارات:
  --deep            يشغّل Nuclei وNikto كمان (لو متسطبين)
  --out DIR         مكان ملفات النتيجة (الافتراضي: المجلد الحالي)
  --timeout SEC     مهلة كل طلب (الافتراضي: 12)
  -h, --help        المساعدة

أمثلة:
  ./shokr-scan.sh https://example.com
  ./shokr-scan.sh example.com --deep
USAGE
}

while [ $# -gt 0 ]; do
  case "$1" in
    --deep) DEEP=1; shift ;;
    --out) OUTDIR="${2:-.}"; shift 2 ;;
    --timeout) TIMEOUT="${2:-12}"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    -*) echo "خيار غير معروف: $1" >&2; usage; exit 2 ;;
    *) TARGET="$1"; shift ;;
  esac
done

if [ -z "$TARGET" ]; then usage; exit 2; fi

command -v curl >/dev/null 2>&1 || { echo "محتاج curl. في Termux: pkg install curl"; exit 1; }

case "$TARGET" in
  http://*|https://*) URL="$TARGET" ;;
  *) URL="https://$TARGET" ;;
esac

WORKDIR=$(mktemp -d)
trap 'rm -rf "$WORKDIR"' EXIT

HOST=$(printf '%s' "$URL" | sed -E 's#^[a-z]+://##; s#/.*$##; s#:.*$##')
[ -n "$HOST" ] || { echo "اللينك مش مفهوم: $TARGET"; exit 2; }

# الدومين الأساسي (آخر جزءين) لسجلات البريد
BASE_DOMAIN=$(printf '%s' "$HOST" | awk -F. '{ if (NF>=2) print $(NF-1)"."$NF; else print $0 }')

c_reset=$'\033[0m'; c_red=$'\033[31m'; c_grn=$'\033[32m'; c_yel=$'\033[33m'; c_dim=$'\033[2m'; c_bold=$'\033[1m'
if [ ! -t 1 ]; then c_reset=""; c_red=""; c_grn=""; c_yel=""; c_dim=""; c_bold=""; fi

SCORE=100
FINDINGS_JSON=""
MD_FINDINGS=""

add_finding() { # key label severity weight observed why fix
  local label="$1" sev="$2" weight="$3" observed="$4" why="$5" fix="$6"
  SCORE=$((SCORE - weight))
  [ "$SCORE" -lt 0 ] && SCORE=0
  FINDINGS_JSON="${FINDINGS_JSON}${FINDINGS_JSON:+,}{\"label\":$(json_str "$label"),\"severity\":\"$sev\",\"observed\":$(json_str "$observed"),\"why\":$(json_str "$why"),\"fix\":$(json_str "$fix")}"
  local icon="⚪"
  case "$sev" in critical|high) icon="🔴" ;; medium) icon="🟠" ;; low) icon="🟡" ;; esac
  MD_FINDINGS="${MD_FINDINGS}- ${icon} **${label}** — ${observed}"$'\n'
  local color="$c_yel"
  case "$sev" in critical|high) color="$c_red" ;; medium) color="$c_yel" ;; low) color="$c_dim" ;; esac
  printf '%s%s%s\n' "$color" "$icon $label" "$c_reset"
  printf '   %sاللي اتشاف:%s %s\n' "$c_dim" "$c_reset" "$observed"
  printf '   %sليه مهم:%s %s\n' "$c_dim" "$c_reset" "$why"
  printf '   %sالإصلاح:%s %s\n\n' "$c_dim" "$c_reset" "$fix"
}

pass_note() {
  MD_PASSED="${MD_PASSED}- ✅ $1 — $2"$'\n'
  printf '%s✅ %s%s\n' "$c_grn" "$1" "$c_reset"
}

json_str() { printf '%s' "$1" | python3 -c 'import json,sys; print(json.dumps(sys.stdin.read(), ensure_ascii=False))' 2>/dev/null || printf '"%s"' "$(printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g')"; }

MD_PASSED=""
printf '%s\n' "${c_bold}Shokr Scan CLI ${VERSION}${c_reset}"
printf 'الهدف: %s\n' "$URL"
printf 'الوقت: %s\n\n' "$(date -u '+%Y-%m-%d %H:%M UTC')"

# ---------- الطلب الأساسي ----------
HEADERS="$WORKDIR/headers.txt"
BODY="$WORKDIR/body.html"
FINAL_URL=$(curl -sS -L --max-redirs 4 --max-time "$TIMEOUT" -A "$UA" \
  -D "$HEADERS" -o "$BODY" -w '%{url_effective}|%{http_code}' "$URL" 2>"$WORKDIR/curl.err")
CURL_RC=$?
if [ "$CURL_RC" -ne 0 ]; then
  printf '%sمقدرتش أوصل للموقع.%s\n' "$c_red" "$c_reset"
  sed -n '1,3p' "$WORKDIR/curl.err"
  printf '\nمفيش تقرير: مفيش صفحة حقيقية رجعت، فأي هيدر كان هيتقاس هيبقى تخمين.\n'
  exit 3
fi

STATUS="${FINAL_URL##*|}"
FINAL="${FINAL_URL%|*}"
SCHEME=$(printf '%s' "$FINAL" | sed -E 's#^([a-z]+)://.*#\1#')

if [ "$STATUS" -ge 500 ] 2>/dev/null; then
  printf '%sمقدرتش أوصل للموقع: HTTP %s%s\n' "$c_red" "$STATUS" "$c_reset"
  case "$STATUS" in
    525|526) printf 'الكود ده معناه مشكلة في شهادة SSL بين الشبكة والسيرفر الأصلي.\n' ;;
    522|524) printf 'الكود ده معناه إن السيرفر مش بيرد في الوقت المسموح.\n' ;;
    520|521|523) printf 'الكود ده معناه إن السيرفر الأصلي مش متاح.\n' ;;
    *) printf 'السيرفر رد بخطأ داخلي، فمفيش صفحة حقيقية اتقرأت.\n' ;;
  esac
  printf '\nمفيش تقرير ولا درجة: أي هيدر أو كوكي من الصفحة دي مش بتاع الموقع.\n'
  exit 4
fi

hdr() { tr -d '\r' < "$HEADERS" | awk -v name="$1" 'BEGIN{IGNORECASE=1} index(tolower($0), tolower(name)":")==1 { sub(/^[^:]*:[ ]*/,""); v=$0 } END{ if (v!="") print v }'; }
hdr_all() { tr -d '\r' < "$HEADERS" | awk -v name="$1" 'BEGIN{IGNORECASE=1} index(tolower($0), tolower(name)":")==1 { sub(/^[^:]*:[ ]*/,""); print }'; }

printf 'الرد: HTTP %s من %s\n\n' "$STATUS" "$FINAL"

# ---------- HTTPS ----------
if [ "$SCHEME" = "https" ]; then
  pass_note "الاتصال المشفّر (HTTPS)" "الرد النهائي على https"
else
  add_finding "الاتصال المشفّر (HTTPS)" critical 40 "الموقع بيرد على http من غير تحويل لـ https" \
    "الترافيك بيمشي مكشوف على الشبكة." "شغّل شهادة SSL وحوّل كل http لـ https بـ 301."
fi

# ---------- HSTS ----------
HSTS=$(hdr "strict-transport-security")
if [ "$SCHEME" != "https" ]; then
  printf '%s⚪ HSTS: مش متاح قياسه (الموقع مش على https).%s\n' "$c_dim" "$c_reset"
elif [ -z "$HSTS" ]; then
  add_finding "HSTS" medium 8 "مفيش هيدر Strict-Transport-Security" \
    "أول زيارة ممكن تتعمل على http وتتسرق قبل التحويل." "ضيف: Strict-Transport-Security: max-age=31536000; includeSubDomains"
else
  pass_note "HSTS" "$HSTS"
fi

# ---------- CSP ----------
CSP=$(hdr "content-security-policy")
CSP_RO=$(hdr "content-security-policy-report-only")
if [ -z "$CSP" ] && [ -z "$CSP_RO" ]; then
  add_finding "سياسة المحتوى (CSP)" medium 10 "مفيش Content-Security-Policy خالص" \
    "CSP أقوى حماية من XSS." "ابدأ بـ Content-Security-Policy-Report-Only وبعدها فعّلها."
elif [ -z "$CSP" ]; then
  add_finding "سياسة المحتوى (CSP)" low 4 "فيه Report-Only بس (بيبلّغ ومش بيمنع)" \
    "وضع المراقبة مش بيوقف أي سكربت غريب." "انقل السياسة لهيدر Content-Security-Policy الفعلي."
elif printf '%s' "$CSP" | grep -qi 'unsafe-inline\|unsafe-eval'; then
  add_finding "سياسة المحتوى (CSP)" medium 4 "CSP موجود بس فيه unsafe-inline أو unsafe-eval" \
    "الاستثناءات دي بتضعّف الحماية من XSS." "شيل unsafe-inline/unsafe-eval واستخدم nonce أو hash."
else
  pass_note "سياسة المحتوى (CSP)" "موجودة"
fi

# ---------- التأطير ----------
XFO=$(hdr "x-frame-options")
if printf '%s' "$CSP" | grep -qi 'frame-ancestors'; then
  pass_note "منع التأطير" "frame-ancestors موجود في CSP"
elif printf '%s' "$XFO" | grep -qiE 'deny|sameorigin'; then
  pass_note "منع التأطير" "X-Frame-Options: $XFO"
else
  add_finding "منع التأطير (Clickjacking)" medium 8 "مفيش X-Frame-Options ولا frame-ancestors" \
    "أي حد يقدر يحط موقعك جوه صفحته ويخدع زوارك." "ضيف X-Frame-Options: SAMEORIGIN و frame-ancestors 'self'."
fi

# ---------- nosniff ----------
NOSNIFF=$(hdr "x-content-type-options")
if printf '%s' "$NOSNIFF" | grep -qi nosniff; then
  pass_note "منع تخمين نوع الملف" "nosniff"
else
  add_finding "منع تخمين نوع الملف" low 4 "مفيش X-Content-Type-Options: nosniff" \
    "المتصفح ممكن يشغّل ملف مرفوع كأنه سكربت." "ضيف: X-Content-Type-Options: nosniff"
fi

# ---------- Referrer / Permissions ----------
RP=$(hdr "referrer-policy")
if [ -z "$RP" ]; then
  add_finding "سياسة الـ Referrer" low 3 "مفيش Referrer-Policy" \
    "بيتسرب عنوان الصفحة الكامل للمواقع التانية." "ضيف: Referrer-Policy: strict-origin-when-cross-origin"
else
  pass_note "سياسة الـ Referrer" "$RP"
fi
PP=$(hdr "permissions-policy")
if [ -z "$PP" ]; then
  add_finding "سياسة الأذونات" low 2 "مفيش Permissions-Policy" \
    "أي سكربت يقدر يطلب كاميرا أو ميكروفون." "ضيف: Permissions-Policy: camera=(), microphone=(), geolocation=()"
else
  pass_note "سياسة الأذونات" "موجودة"
fi

# ---------- الكوكيز ----------
COOKIES=$(hdr_all "set-cookie")
if [ -z "$COOKIES" ]; then
  printf '%s⚪ الكوكيز: مفيش كوكيز في أول رد.%s\n' "$c_dim" "$c_reset"
else
  bad=0
  while IFS= read -r c; do
    [ -z "$c" ] && continue
    name=$(printf '%s' "$c" | cut -d= -f1 | tr -d ' ')
    missing=""
    printf '%s' "$c" | grep -qi '; *secure' || missing="$missing Secure"
    printf '%s' "$c" | grep -qi '; *httponly' || missing="$missing HttpOnly"
    printf '%s' "$c" | grep -qi '; *samesite' || missing="$missing SameSite"
    if [ -n "$missing" ]; then
      bad=1
      add_finding "الكوكي $name" medium 6 "ناقص:$missing" \
        "كوكي ناقص Secure أو HttpOnly سهل يتسرق أو يتقرأ." "حدده بـ Secure; HttpOnly; SameSite=Lax."
    fi
  done <<< "$COOKIES"
  [ "$bad" -eq 0 ] && pass_note "خصائص الكوكيز" "كل الكوكيز فيها Secure و HttpOnly و SameSite"
fi

# ---------- الملفات المكشوفة ----------
ORIGIN=$(printf '%s' "$FINAL" | sed -E 's#^([a-z]+://[^/]+).*#\1#')
check_exposure() { # path label weight regex
  local path="$1" label="$2" weight="$3" sig="$4"
  local code body
  body=$(curl -sS -L --max-time "$TIMEOUT" -A "$UA" -w '\n%{http_code}' "$ORIGIN$path" 2>/dev/null)
  code=$(printf '%s' "$body" | tail -1)
  if [ "$code" = "200" ] && printf '%s' "$body" | grep -qiE "$sig"; then
    add_finding "ملف مكشوف: $label" critical "$weight" "$label بيرد بـ 200 ومحتواه مطابق للملف الحقيقي" \
      "الملف ده بيكشف أسرار المشروع." "امنع الوصول للملف من السيرفر، ولو فيه مفاتيح غيّرها فورًا."
  else
    pass_note "ملف مقفول: $label" "HTTP $code"
  fi
}
check_exposure "/.env" "/.env" 35 '^[A-Z][A-Z0-9_]{2,}='
check_exposure "/.git/config" "/.git/config" 30 '\[core\]'
check_exposure "/wrangler.toml" "/wrangler.toml" 15 'compatibility_date|pages_build_output_dir'
check_exposure "/package.json" "/package.json" 4 '"name"[[:space:]]*:'

# ---------- عرض المجلدات ----------
if grep -qiE '<title>[[:space:]]*Index of /' "$BODY"; then
  add_finding "عرض محتويات المجلدات" medium 8 "الصفحة بتعرض قائمة ملفات" \
    "أي حد يقدر يشوف الملفات وينزّلها." "اقفل Directory Listing من السيرفر."
else
  pass_note "عرض محتويات المجلدات" "مفيش قائمة ملفات"
fi

# ---------- تسريب الإصدار ----------
SERVER=$(hdr "server")
POWERED=$(hdr "x-powered-by")
if { [ -n "$SERVER" ] && printf '%s' "$SERVER" | grep -q '[0-9]'; } || [ -n "$POWERED" ]; then
  add_finding "كشف إصدارات السيرفر" low 3 "Server: ${SERVER:-—} / X-Powered-By: ${POWERED:-—}" \
    "النسخة بتسهّل على المهاجم يعرف ثغرة مناسبة." "شيل الهيدرز دي من السيرفر."
else
  pass_note "كشف إصدارات السيرفر" "${SERVER:-مفيش هيدرز بتعلن نسخة}"
fi

# ---------- SPF / DMARC ----------
dns_txt() { # name
  if command -v dig >/dev/null 2>&1; then
    dig +short TXT "$1" 2>/dev/null | tr -d '"'
  else
    curl -sS --max-time 8 -H 'accept: application/dns-json' "https://cloudflare-dns.com/dns-query?name=$1&type=TXT" 2>/dev/null \
      | tr ',' '\n' | grep -o '"data":"[^"]*"' | sed 's/"data":"//; s/"$//; s/\\"/"/g'
  fi
}
PLATFORM=0
for suffix in pages.dev workers.dev vercel.app netlify.app github.io web.app firebaseapp.com onrender.com herokuapp.com; do
  case "$BASE_DOMAIN" in "$suffix"|*."$suffix") PLATFORM=1 ;; esac
done
TXT=$(dns_txt "$BASE_DOMAIN")
DMARC=$(dns_txt "_dmarc.$BASE_DOMAIN")
if [ "$PLATFORM" -eq 1 ]; then
  printf '%s⚪ SPF و DMARC: النطاق %s تابع لمنصة استضافة مشتركة، والسجلات بتتظبط من المنصة مش منك (مش متحسبة).%s\n' "$c_dim" "$BASE_DOMAIN" "$c_reset"
elif printf '%s' "$TXT" | grep -qi 'v=spf1'; then
  pass_note "SPF" "موجود على $BASE_DOMAIN"
else
  add_finding "SPF" medium 6 "مفيش سجل SPF على $BASE_DOMAIN" \
    "أي حد يقدر يبعت إيميلات باسم نطاقك." "ضيف TXT: v=spf1 include:<مزوّد بريدك> -all"
fi
if [ "$PLATFORM" -eq 1 ]; then
  :
elif printf '%s' "$DMARC" | grep -qi 'v=DMARC1'; then
  if printf '%s' "$DMARC" | grep -qi 'p=none'; then
    add_finding "DMARC" low 3 "DMARC موجود بس p=none (مراقبة بس)" \
      "p=none بيسجل ومش بيمنع الانتحال." "ارفع السياسة لـ p=quarantine وبعدها p=reject."
  else
    pass_note "DMARC" "السياسة مفعّلة"
  fi
else
  add_finding "DMARC" medium 8 "مفيش DMARC على _dmarc.$BASE_DOMAIN" \
    "من غير DMARC مفيش حماية من انتحال النطاق في الإيميل." "ضيف TXT على _dmarc: v=DMARC1; p=none; rua=mailto:you@domain"
fi

# ---------- deep ----------
DEEP_JSON="[]"
DEEP_MD=""
if [ "$DEEP" -eq 1 ]; then
  printf '\n%sالفحص العميق%s\n' "$c_bold" "$c_reset"
  MISSING=""
  command -v nuclei >/dev/null 2>&1 || MISSING="$MISSING nuclei"
  command -v nikto >/dev/null 2>&1 || MISSING="$MISSING nikto"
  if [ -n "$MISSING" ]; then
    printf '%sمش متسطب:%s%s\n' "$c_yel" "$c_reset" "$MISSING"
    printf 'في Termux:\n  pkg install golang nikto\n  go install github.com/projectdiscovery/nuclei/v3/cmd/nuclei@latest\n  nuclei -update-templates\n'
    printf 'على Linux (Debian/Ubuntu):\n  sudo apt install nikto\n  go install github.com/projectdiscovery/nuclei/v3/cmd/nuclei@latest\n'
    DEEP_MD="مفيش أدوات عميقة متسطبة، فالفحص العميق ماتشغلش."$'\n'
  else
    NUC="$WORKDIR/nuclei.jsonl"
    timeout 600 nuclei -u "$URL" -jsonl -o "$NUC" \
      -tags cve,exposure,misconfig,headers,ssl,tls,tech,detect,panel,config \
      -etags intrusive,fuzz,fuzzing,bruteforce,brute-force,dos,default-logins,files \
      -rl 25 -c 15 -timeout 10 -retries 1 -ni -duc -silent >/dev/null 2>&1 || true
    if [ -s "$NUC" ]; then
      COUNT=$(grep -c . "$NUC")
      printf 'Nuclei: %s نتيجة\n' "$COUNT"
      DEEP_JSON=$(python3 - "$NUC" <<'PY'
import json,sys
items=[]
for line in open(sys.argv[1], encoding='utf-8', errors='replace'):
    line=line.strip()
    if not line: continue
    try: d=json.loads(line)
    except Exception: continue
    info=d.get('info') or {}
    items.append({'name': info.get('name') or d.get('template-id'), 'severity': info.get('severity') or 'info',
                  'url': d.get('matched-at') or '', 'detail': (d.get('extracted-results') or [d.get('matcher-name') or ''])[0]})
print(json.dumps(items, ensure_ascii=False))
PY
)
      DEEP_MD=$(printf '%s' "$DEEP_JSON" | python3 -c 'import json,sys; [print("- %s (%s) — %s" % (i["name"], i["severity"], i["url"])) for i in json.load(sys.stdin)]')
    else
      printf 'Nuclei: مفيش ناتج\n'
      DEEP_MD="Nuclei مالقاش حاجة."$'\n'
    fi
    NIK="$WORKDIR/nikto.txt"
    timeout 600 nikto -h "$URL" -Tuning 23b -nointeractive -ask no -Pause 0.3 -Format txt -output "$NIK" >/dev/null 2>&1 || true
    if [ -s "$NIK" ]; then
      NIKCOUNT=$(grep -c '^+ ' "$NIK" || true)
      printf 'Nikto: %s ملاحظة\n' "$NIKCOUNT"
      DEEP_MD="${DEEP_MD}"$(grep '^+ ' "$NIK" | grep -viE 'Target IP|Target Host|Target Port|Start Time|End Time|host\(s\) tested' | sed 's/^+ /- /')$'\n'
    fi
  fi
fi

# ---------- الدرجة ----------
GRADE="F"
if [ "$SCORE" -ge 90 ]; then GRADE="A"; elif [ "$SCORE" -ge 75 ]; then GRADE="B"; elif [ "$SCORE" -ge 60 ]; then GRADE="C"; elif [ "$SCORE" -ge 40 ]; then GRADE="D"; fi

printf '\n%sالنتيجة: %s/100 (تقدير %s)%s\n' "$c_bold" "$SCORE" "$GRADE" "$c_reset"

# ---------- الملفات ----------
mkdir -p "$OUTDIR" 2>/dev/null || true
STAMP=$(date -u '+%Y%m%d-%H%M%S')
BASE="$OUTDIR/$(printf '%s' "$HOST" | tr '.' '-')-$STAMP"
JSON_OUT="$BASE.json"
MD_OUT="$BASE.md"

printf '{"tool":"shokr-scan-cli","version":"%s","target":"%s","final_url":"%s","status":%s,"score":%s,"grade":"%s","findings":[%s],"deep":%s,"checked_at":"%s"}\n' \
  "$VERSION" "$URL" "$FINAL" "$STATUS" "$SCORE" "$GRADE" "$FINDINGS_JSON" "$DEEP_JSON" "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" > "$JSON_OUT"

{
  printf '# Shokr Scan — %s\n\n' "$HOST"
  printf -- '- الهدف: %s\n- الرد: HTTP %s\n- الدرجة: %s/100 (%s)\n- الوقت: %s\n\n' "$URL" "$STATUS" "$SCORE" "$GRADE" "$(date -u '+%Y-%m-%d %H:%M UTC')"
  printf '## الملاحظات\n\n%s\n' "${MD_FINDINGS:-مفيش ملاحظات.}"
  printf '## اللي طلع سليم\n\n%s\n' "${MD_PASSED:-—}"
  [ -n "$DEEP_MD" ] && printf '## الفحص العميق\n\n%s\n' "$DEEP_MD"
  printf '> الفحص ده للمواقع اللي بتملكها أو معاك تصريح بفحصها. النتيجة ملاحظات آلية مش تقرير اختراق.\n'
} > "$MD_OUT"

printf '\nالملفات:\n  %s\n  %s\n' "$JSON_OUT" "$MD_OUT"
