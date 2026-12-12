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
