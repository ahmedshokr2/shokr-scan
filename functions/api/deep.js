// Starts a deep scan: dispatches the GitHub Actions workflow for one allowed target.
import { REPO, WORKFLOW, ALLOWED_TARGETS, MAX_DEEP_PER_HOUR, normalizeTarget, json, sameCode, gh, bump } from '../_lib/config.js';

export async function onRequestGet() {
  return json({ targets: ALLOWED_TARGETS, maxPerHour: MAX_DEEP_PER_HOUR });
}

export async function onRequestPost({ request, env }) {
  const ip = request.headers.get('cf-connecting-ip') || 'unknown';
  let body;
  try { body = await request.json(); } catch (e) { return json({ error: 'الطلب مش مفهوم.' }, 400); }

  if (!env.DEEP_SCAN_CODE) {
    return json({ error: 'الفحص العميق مش مفعّل على السيرفر.' }, 503);
  }
  if (!sameCode(body.code, env.DEEP_SCAN_CODE)) {
    return json({ error: 'الكود غلط. الفحص العميق بكود خاص بصاحب الموقع.' }, 401);
  }
  if (!env.GITHUB_TOKEN) {
    return json({ error: 'الفحص العميق مش مظبوط: توكن GitHub مش موجود على السيرفر.' }, 503);
  }

  const target = normalizeTarget(body.url);
  if (!target) return json({ error: 'اللينك مش مفهوم. اكتبه بالشكل ده: https://example.com' }, 400);
  if (!ALLOWED_TARGETS.includes(target)) {
    return json({
      error: 'الفحص العميق مسموح بس للمواقع المسجّلة في .github/scan-targets.json.',
      allowed: ALLOWED_TARGETS,
    }, 403);
  }

  if (!(await bump(ip, MAX_DEEP_PER_HOUR, 3600))) {
    return json({ error: 'وصلت للحد الأقصى: ' + MAX_DEEP_PER_HOUR + ' فحوصات عميقة في الساعة.' }, 429);
  }

  // One deep scan at a time, checked against GitHub itself so a stuck run cannot
  // leave a lock behind.
  const active = await gh(env, '/repos/' + REPO + '/actions/workflows/' + WORKFLOW + '/runs?per_page=5');
  if (active.ok) {
    const busy = (active.data.workflow_runs || []).find((r) => r.status === 'in_progress' || r.status === 'queued');
    if (busy) {
      return json({
        error: 'في فحص عميق شغال دلوقتي. استنى يخلص وبعدين ابدأ واحد تاني.',
        busy: { runUrl: busy.html_url, status: busy.status, createdAt: busy.created_at },
      }, 409);
    }
  }

  const since = Date.now();
  const dispatch = await gh(env, '/repos/' + REPO + '/actions/workflows/' + WORKFLOW + '/dispatches', {
    method: 'POST',
    body: JSON.stringify({ ref: 'main', inputs: { target } }),
  });
  if (dispatch.status !== 204) {
    return json({
      error: 'مش قادر أبدأ الفحص على GitHub (HTTP ' + dispatch.status + ').',
      detail: (dispatch.data && dispatch.data.message) || '',
    }, 502);
  }

  return json({ ok: true, target, since, message: 'الفحص العميق اتبعت لـ GitHub.' });
}
