const form = document.getElementById('scanForm');
const input = document.getElementById('urlInput');
const btn = document.getElementById('goBtn');
const msg = document.getElementById('msg');
const result = document.getElementById('result');

document.getElementById('examples').addEventListener('click', (e) => {
  const b = e.target.closest('button[data-url]');
  if (!b) return;
  input.value = b.dataset.url;
  form.requestSubmit();
});

const SEV_LABEL = { critical: 'خطير', high: 'مهم', medium: 'متوسط', low: 'بسيط' };
const SEV_CLASS = { critical: 'crit', high: 'high', medium: 'med', low: 'low' };

function esc(s) {
  return String(s == null ? '' : s).replace(/[&<>"']/g, (c) => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
}

form.addEventListener('submit', async (e) => {
  e.preventDefault();
  const url = input.value.trim();
  if (!url) return;
  result.hidden = true;
  result.innerHTML = '';
  msg.className = 'msg load';
  msg.innerHTML = '<span class="dot"></span>بفتح الموقع وبقرا الهيدرز والكوكيز… ممكن ياخد لحد 15 ثانية.';
  btn.disabled = true;
  const t0 = Date.now();
  try {
    const res = await fetch('/api/scan', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ url }),
    });
    const data = await res.json().catch(() => ({}));
    if (data.ok === false) {
      msg.className = 'msg';
      msg.style.display = 'none';
      renderUnreachable(data);
      return;
    }
    if (!res.ok || data.error) {
      msg.className = 'msg err';
      msg.textContent = data.error || 'حصلت مشكلة في الفحص. جرب تاني.';
      return;
    }
    msg.className = 'msg';
    msg.style.display = 'none';
    render(data);
  } catch (err) {
    msg.className = 'msg err';
    msg.textContent = 'مش قادر أوصل للسيرفر. اتأكد من الاتصال وجرب تاني.';
  } finally {
    btn.disabled = false;
    btn.textContent = 'افحص موقع تاني';
  }
});

function ring(score) {
  const r = 44, c = 2 * Math.PI * r;
  const color = score >= 75 ? 'var(--ok)' : score >= 50 ? 'var(--med)' : 'var(--crit)';
  const off = c * (1 - score / 100);
  return '<div class="ring"><svg width="104" height="104" viewBox="0 0 104 104">'
    + '<circle cx="52" cy="52" r="44" fill="none" stroke="#1b2842" stroke-width="9"/>'
    + '<circle cx="52" cy="52" r="44" fill="none" stroke="' + color + '" stroke-width="9" stroke-linecap="round" '
    + 'stroke-dasharray="' + c.toFixed(1) + '" stroke-dashoffset="' + off.toFixed(1) + '"/></svg>'
    + '<div class="val">' + score + '</div></div>';
}

function itemHtml(f) {
  const cls = SEV_CLASS[f.severity] || 'low';
  return '<div class="item ' + cls + '">'
    + '<div class="itemHead"><div class="itemTitle">' + esc(f.label) + '</div>'
    + '<span class="tag ' + cls + '">' + (SEV_LABEL[f.severity] || 'ملاحظة') + '</span></div>'
    + '<p class="obs"><b>اللي اتشاف</b>' + esc(f.observed) + '</p>'
    + '<p class="why"><b>ليه مهم</b>' + esc(f.why) + '</p>'
    + '<p class="fix"><b>الإصلاح</b>' + esc(f.fix) + '</p>'
    + '</div>';
}

function renderUnreachable(d) {
  const statusTag = d.status ? '<span class="tag crit">HTTP ' + d.status + '</span>' : '';
  let html = '<div class="card unreachable">'
    + '<div class="itemHead"><div class="itemTitle" style="font-size:18px">' + esc(d.title || 'مقدرتش أوصل للموقع') + '</div>' + statusTag + '</div>'
    + (d.finalUrl ? '<div class="target">' + esc(d.finalUrl) + '</div>' : '')
    + '<p class="summary">' + esc(d.detail || '') + '</p>'
    + (d.meaning ? '<p class="obs"><b>معنى الكود</b>' + esc(d.meaning) + '</p>' : '')
    + '<p class="why"><b>ليه مفيش تقرير</b>مفيش صفحة حقيقية رجعت من الموقع، فأي هيدر أو كوكي كنا هنقيسه هيبقى تخمين من صفحة خطأ. الأداة مش بتطلع نتيجة في الحالة دي.</p>'
    + '<p class="fix"><b>تعمل إيه</b>جرب تاني بعد شوية، واتأكد إن الموقع بيفتح عندك في المتصفح. لو الموقع بتاعك، المشكلة دي في السيرفر أو في شهادة الأمان — تتصلح من الاستضافة.</p>'
    + '</div>';
  result.innerHTML = html;
  result.hidden = false;
  result.scrollIntoView({ behavior: 'smooth', block: 'start' });
}

function render(d) {
  const crit = d.findings.filter((f) => f.severity === 'critical' || f.severity === 'high');
  const rest = d.findings.filter((f) => f.severity !== 'critical' && f.severity !== 'high');
  const gradeText = { A: 'أمان قوي', B: 'كويس بس فيه ثغرات', C: 'متوسط', D: 'ضعيف', F: 'خطر' }[d.grade] || '';

  let html = '<div class="card">'
    + '<div class="scoreRow">' + ring(d.score)
    + '<div class="scoreMeta"><div class="grade">التقدير <b>' + esc(d.grade) + '</b> — ' + esc(gradeText) + (d.partial ? ' <span class="tag med">تقييم جزئي</span>' : '') + '</div>'
    + '<div class="target">' + esc(d.finalUrl) + '</div></div></div>'
    + '<p class="summary">' + esc(d.summary) + '</p>'
    + '<div class="meta"><span>HTTP ' + d.status + '</span><span>' + d.findings.length + ' ملاحظة</span>'
    + '<span>الفحص خد ' + (d.tookMs / 1000).toFixed(1) + ' ثانية</span></div>';

  if (d.redirects && d.redirects.length) {
    html += '<div class="meta"><span>تحويلات: ' + d.redirects.map(esc).join(' ← ') + '</span></div>';
  }
  if (d.partialNote) html += '<p class="partial">' + esc(d.partialNote) + '</p>';
  html += '</div>';

  if (crit.length) {
    html += '<h3 class="sec">🚨 صلّح دي الأول <span class="count">(' + crit.length + ')</span></h3>';
    html += crit.map(itemHtml).join('');
  }
  if (rest.length) {
    html += '<h3 class="sec">🛠️ تحسينات مهمة <span class="count">(' + rest.length + ')</span></h3>';
    html += rest.map(itemHtml).join('');
  }
  if (!d.findings.length) {
    html += '<div class="card">مفيش أي مشكلة في الحاجات اللي الأداة تقدر تشوفها. تمام.</div>';
  }

  if (d.passed && d.passed.length) {
    html += '<details><summary>✅ الحاجات اللي طلعت سليمة (' + d.passed.length + ')</summary><ul>'
      + d.passed.map((p) => '<li><b>' + esc(p.label) + '</b> — ' + esc(p.observed) + '</li>').join('')
      + '</ul></details>';
  }

  html += '<details><summary>⚪ إيه اللي الأداة مش بتفحصه (مهم)</summary><ul>'
    + d.notChecked.map((n) => '<li>' + esc(n) + '</li>').join('')
    + '</ul><p class="footnote">' + esc(d.limits) + '</p></details>';

  result.innerHTML = html;
  result.hidden = false;
  result.scrollIntoView({ behavior: 'smooth', block: 'start' });
}

/* ---------- فحص عميق (Nuclei + Nikto + ZAP على GitHub Actions) ---------- */
const deepBtn = document.getElementById('deepBtn');
const deepCode = document.getElementById('deepCode');
const deepDeclare = document.getElementById('deepDeclare');
const deepActive = document.getElementById('deepActive');
const verifyBox = document.getElementById('verifyBox');
const verifyBtn = document.getElementById('verifyBtn');
const verifyOut = document.getElementById('verifyOut');
const deepStatus = document.getElementById('deepStatus');
let deepPoll = null;
let deepTimer = null;

const DEEP_SEV = { critical: 'crit', high: 'high', medium: 'med', low: 'low', info: 'low', informational: 'low' };
const DEEP_LABEL = { critical: 'خطير', high: 'عالي', medium: 'متوسط', low: 'بسيط', info: 'معلومة', informational: 'معلومة' };

function fmtElapsed(ms) {
  const s = Math.max(0, Math.round(ms / 1000));
  const m = Math.floor(s / 60);
  return m + ':' + String(s % 60).padStart(2, '0');
}

function stopDeep() {
  if (deepPoll) { clearInterval(deepPoll); deepPoll = null; }
  if (deepTimer) { clearInterval(deepTimer); deepTimer = null; }
  deepBtn.disabled = false;
}

function deepRunning(state, startedAt, runUrl) {
  const elapsed = Date.now() - startedAt;
  const phase = state === 'in_progress' ? 'بيشتغل على GitHub' : 'في طابور GitHub';
  deepStatus.innerHTML = '<div class="card"><div class="itemHead">'
    + '<div class="itemTitle"><span class="dot"></span>' + phase + '…</div>'
    + '<span class="tag med">' + fmtElapsed(elapsed) + '</span></div>'
    + '<p class="obs"><b>الفحص العميق بياخد من ٥ لـ ١٠ دقايق</b>لأنه بيشغّل Nuclei وNikto وZAP على الموقع. سيب الصفحة مفتوحة، والنتيجة هتظهر لوحدها هنا.</p>'
    + (runUrl ? '<p class="fix"><a href="' + esc(runUrl) + '" target="_blank" rel="noopener">متابعة التشغيل على GitHub</a></p>' : '')
    + '</div>';
}

function deepNote(text, kind) {
  deepStatus.innerHTML = '<div class="msg ' + (kind || 'err') + '" style="display:block">' + text + '</div>';
}

function renderDeep(data) {
  const r = data.result || {};
  const notes = Object.entries(r.notes || {});
  let html = '<div class="card"><div class="itemHead">'
    + '<div class="itemTitle" style="font-size:17px">نتيجة الفحص العميق</div>'
    + '<span class="tag ok">خلص</span></div>'
    + '<div class="target">' + esc(r.target || data.target || '') + '</div>'
    + '<div class="meta"><span>خد ' + fmtElapsed(data.elapsedMs || 0) + '</span>'
    + (data.runUrl ? '<span><a href="' + esc(data.runUrl) + '" target="_blank" rel="noopener">لوج التشغيل</a></span>' : '')
    + '</div>';
  if (notes.length) {
    html += notes.map(([tool, note]) => '<p class="partial">' + esc(tool) + ': ' + esc(note) + '</p>').join('');
  }
  html += '</div>';

  const groups = [
    ['Nuclei', (r.nuclei || []).map((f) => ({
      sev: f.severity, name: f.name, where: f.url,
      detail: (f.extracted && f.extracted.length)
        ? 'اتشاف: ' + f.extracted.join('، ')
        : (f.matcher ? 'الاختبار: ' + f.matcher : (f.desc || '')),
    }))],
    ['ZAP (فحص سلبي)', (r.zap || []).map((z) => ({
      sev: z.risk, name: z.name, where: (z.uris && z.uris[0]) || '', detail: z.desc || '',
    }))],
    ['Nikto', (r.nikto || []).map((line) => ({ sev: 'info', name: line, where: '', detail: '' }))],
  ];

  for (const [tool, items] of groups) {
    if (!items.length) continue;
    html += '<h3 class="sec">' + esc(tool) + ' <span class="count">(' + items.length + ')</span></h3>';
    html += items.map((i) => {
      const cls = DEEP_SEV[i.sev] || 'low';
      return '<div class="item ' + cls + '">'
        + '<div class="itemHead"><div class="itemTitle">' + esc(i.name) + '</div>'
        + '<span class="tag ' + cls + '">' + (DEEP_LABEL[i.sev] || 'معلومة') + '</span></div>'
        + (i.where ? '<div class="target">' + esc(i.where) + '</div>' : '')
        + (i.detail ? '<p class="obs">' + esc(i.detail) + '</p>' : '')
        + '</div>';
    }).join('');
  }
  const other = (r.zap_other || []);
  if (other.length) {
    html += '<details><summary>تنبيهات تانية من الفحص النشط (مش XSS/SQLi) (' + other.length + ')</summary><ul>'
      + other.map((z) => '<li><b>' + esc(z.name) + '</b> — ' + esc(z.risk || '') + (z.uris && z.uris[0] ? ' · ' + esc(z.uris[0]) : '') + '</li>').join('')
      + '</ul></details>';
  }
  if (r.mode === 'active' && !(r.zap || []).length) {
    html += '<div class="card">الفحص النشط خلص ومفيش نتايج XSS أو SQLi على الصفحات اللي اتفحصت. ده مش دليل قاطع إن الموقع سليم.</div>';
  }
  if (!groups.some((g) => g[1].length)) {
    html += '<div class="card">الأدوات التلاتة مالقيتش حاجة في التشغيل ده. ده مش دليل إن الموقع سليم.</div>';
  }
  html += '<p class="footnote">الفحص العميق قراءة فقط: مفيش قوالب هجومية ولا تخمين كلمات سر ولا fuzzing. النتيجة دي ملاحظات أدوات آلية.</p>';
  deepStatus.innerHTML = html;
  deepStatus.scrollIntoView({ behavior: 'smooth', block: 'start' });
}

async function deepPollOnce(target, since, startedAt) {
  try {
    const res = await fetch('/api/deep/status?target=' + encodeURIComponent(target) + '&since=' + since);
    const d = await res.json().catch(() => ({}));
    if (d.error) { stopDeep(); deepNote(esc(d.error)); return; }
    if (d.state === 'done') { stopDeep(); renderDeep(d); return; }
    if (d.state === 'failed' || d.state === 'error') {
      stopDeep();
      deepNote(esc(d.message || 'الفحص فشل.')
        + (d.runUrl ? '<br><a href="' + esc(d.runUrl) + '" target="_blank" rel="noopener">شوف لوج التشغيل على GitHub</a>' : ''));
      return;
    }
    if (d.state === 'missing') {
      stopDeep();
      deepNote(esc(d.message || 'خلص بس مفيش نتيجة متسجلة.')
        + (d.runUrl ? '<br><a href="' + esc(d.runUrl) + '" target="_blank" rel="noopener">شوف التشغيل</a>' : ''));
      return;
    }
    deepRunning(d.state, startedAt, d.runUrl);
  } catch (e) {
    /* transient: keep polling */
  }
}

if (deepBtn) {
  deepBtn.addEventListener('click', async () => {
    const url = input.value.trim();
    if (!url) { deepNote('اكتب لينك الموقع فوق الأول.'); return; }
    const code = deepCode.value.trim();
    if (!code) { deepNote('اكتب كود الفحص العميق.'); return; }
    if (!deepDeclare || !deepDeclare.checked) {
      deepNote('لازم تأكد الأول إنك مالك الموقع أو معاك تصريح مكتوب بفحصه.');
      return;
    }
    stopDeep();
    deepBtn.disabled = true;
    deepStatus.innerHTML = '<div class="msg load" style="display:block"><span class="dot"></span>ببعت الفحص العميق لـ GitHub…</div>';
    try {
      const res = await fetch('/api/deep', {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({
          url, code,
          mode: (deepActive && deepActive.checked) ? 'active' : 'passive',
          declaration: { accepted: true },
        }),
      });
      const d = await res.json().catch(() => ({}));
      if (!res.ok || d.error) {
        deepNote(esc(d.error || 'مش قادر أبدأ الفحص.')
          + (d.allowed ? '<br><span class="footnote">المتاح: ' + d.allowed.map(esc).join(' · ') + '</span>' : '')
          + (d.busy && d.busy.runUrl ? '<br><a href="' + esc(d.busy.runUrl) + '" target="_blank" rel="noopener">الفحص الشغال دلوقتي</a>' : ''));
        deepBtn.disabled = false;
        return;
      }
      const startedAt = Date.now();
      deepRunning('queued', startedAt, null);
      deepTimer = setInterval(() => {
        if (!deepPoll) return;
        const tag = deepStatus.querySelector('.tag.med');
        if (tag) tag.textContent = fmtElapsed(Date.now() - startedAt);
      }, 1000);
      deepPollOnce(d.target, d.since, startedAt);
      deepPoll = setInterval(() => deepPollOnce(d.target, d.since, startedAt), 15000);
    } catch (e) {
      deepNote('مش قادر أوصل للسيرفر. جرب تاني.');
      deepBtn.disabled = false;
    }
  });
}

/* ---------- مواقعك: من غير تأكيد ملكية ---------- */
let ownerTargets = [];
(async () => {
  try {
    const res = await fetch('/api/deep');
    const d = await res.json().catch(() => ({}));
    ownerTargets = d.ownerTargets || [];
    syncVerifyBox();
  } catch (e) { /* ignore */ }
})();

function currentTarget() {
  const raw = (input.value || '').trim();
  if (!raw) return '';
  try {
    const u = new URL(/^[a-z][a-z0-9+.-]*:\/\//i.test(raw) ? raw : 'https://' + raw);
    const path = u.pathname === '/' ? '' : u.pathname.replace(/\/$/, '');
    return u.protocol + '//' + u.host.toLowerCase() + path;
  } catch (e) { return ''; }
}

function syncVerifyBox() {
  if (!verifyBox) return;
  const mine = ownerTargets.includes(currentTarget());
  verifyBox.hidden = mine;
  if (mine && deepActive) deepActive.checked = true;
}

if (input) input.addEventListener('input', syncVerifyBox);

/* ---------- تأكيد ملكية الموقع (للفحص النشط) ---------- */
if (verifyBtn) {
  verifyBtn.addEventListener('click', async () => {
    const url = input.value.trim();
    const code = deepCode.value.trim();
    if (!url || !code) { verifyOut.innerHTML = '<p class="deepNote">اكتب اللينك والكود فوق الأول.</p>'; return; }
    verifyBtn.disabled = true;
    verifyOut.innerHTML = '<p class="deepNote">بجهز التوكين…</p>';
    try {
      const res = await fetch('/api/verify?url=' + encodeURIComponent(url) + '&code=' + encodeURIComponent(code));
      const d = await res.json().catch(() => ({}));
      if (!res.ok || d.error) {
        verifyOut.innerHTML = '<p class="msg err" style="display:block">' + esc(d.error || 'مش قادر.') + '</p>';
        verifyBtn.disabled = false;
        return;
      }
      verifyOut.innerHTML =
        '<div class="item low" style="margin-top:10px">'
        + '<div class="itemTitle">إثبات ملكية ' + esc(d.host) + '</div>'
        + '<p class="obs"><b>طريقة ١ — سجل DNS</b>ضيف سجل TXT اسمه <code>_shokrscan.' + esc(d.host) + '</code> وقيمته:<br><code>' + esc(d.token) + '</code></p>'
        + '<p class="obs"><b>طريقة ٢ — ملف</b>حط الملف <code>' + esc(d.methods.file.path) + '</code> في جذر الموقع، ومحتواه:<br><code>' + esc(d.token) + '</code></p>'
        + (d.verified ? '<p class="partial">الموقع متأكد ملكيته بالفعل.</p>' : '')
        + '<p class="fix"><button type="button" id="verifyCheck" class="mini">تحققت، افحص دلوقتي</button></p>'
        + '</div>';
      const btn2 = document.getElementById('verifyCheck');
      if (btn2) btn2.addEventListener('click', async () => {
        btn2.disabled = true;
        verifyOut.querySelectorAll('.deepNote').forEach((n) => n.remove());
        const r2 = await fetch('/api/verify', {
          method: 'POST', headers: { 'content-type': 'application/json' },
          body: JSON.stringify({ url, code }),
        });
        const d2 = await r2.json().catch(() => ({}));
        if (d2.verified) {
          verifyOut.innerHTML = '<p class="partial">✅ اتأكدت ملكية ' + esc(d2.host) + ' واتسجلت. دلوقتي تقدر تشغّل الفحص النشط.</p>';
          if (deepActive) deepActive.checked = true;
        } else {
          verifyOut.innerHTML = '<p class="msg err" style="display:block">لسه مالقيتش التوكين. '
            + (d2.methods ? 'DNS: ' + esc(d2.methods.txt.detail) + ' · الملف: ' + esc(d2.methods.file.detail) : '')
            + '</p>';
        }
        verifyBtn.disabled = false;
      });
    } catch (e) {
      verifyOut.innerHTML = '<p class="msg err" style="display:block">مش قادر أوصل للسيرفر.</p>';
    }
    verifyBtn.disabled = false;
  });
}
