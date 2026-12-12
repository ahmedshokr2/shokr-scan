// Starts a deep scan: dispatches the GitHub Actions workflow for one target.
// Any public site can be deep-scanned, but only with the owner's code and an
// explicit authorization declaration, which is recorded with the run.
import { REPO, WORKFLOW, MAX_DEEP_PER_HOUR, OWNER_TARGETS, isOwnerTarget, normalizeTarget, json, sameCode, gh, bump } from '../_lib/config.js';
import { assertPublicHost } from '../_lib/netguard.js';
import { readVerified } from './verify.js';

export const DECLARATION_TEXT = 'أقر بأني مالك الموقع أو معايا تصريح مكتوب بفحصه';

async function sha256(text) {
  const buf = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(text));
  return [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, '0')).join('');
}

export async function onRequestGet() {
  return json({ declaration: DECLARATION_TEXT, maxPerHour: MAX_DEEP_PER_HOUR, ownerTargets: OWNER_TARGETS });
}

export async function onRequestPost({ request, env }) {
  const ip = request.headers.get('cf-connecting-ip') || 'unknown';
  let body;
  try { body = await request.json(); } catch (e) { return json({ error: 'الطلب مش مفهوم.' }, 400); }

  if (!env.DEEP_SCAN_CODE) return json({ error: 'الفحص العميق مش مفعّل على السيرفر.' }, 503);
  if (!sameCode(body.code, env.DEEP_SCAN_CODE)) {
    return json({ error: 'الكود غلط. الفحص العميق بكود خاص بصاحب الأداة.' }, 401);
  }
  if (!env.GITHUB_TOKEN) {
    return json({ error: 'الفحص العميق مش مظبوط: توكن GitHub مش موجود على السيرفر.' }, 503);
  }

  // No declaration, no scan.
  const declared = body.declaration && body.declaration.accepted === true;
  if (!declared) {
    return json({ error: 'لازم تأكد الأول إنك مالك الموقع أو معاك تصريح مكتوب بفحصه.', declaration: DECLARATION_TEXT }, 428);
  }

  const target = normalizeTarget(body.url);
  if (!target) return json({ error: 'اللينك مش مفهوم. اكتبه بالشكل ده: https://example.com' }, 400);

  const parsed = new URL(target);
  const mode = body.mode === 'active' ? 'active' : 'passive';

  // Active testing needs proof of ownership, except on his own listed sites.
  if (mode === 'active' && !isOwnerTarget(target)) {
    const verified = (await readVerified(env)).domains || {};
    if (!verified[parsed.hostname]) {
      return json({
        error: 'الفحص النشط للمواقع اللي اتأكدت ملكيتها بس. أكّد ملكية ' + parsed.hostname + ' الأول.',
        verify: { host: parsed.hostname },
      }, 403);
    }
  }

  const sqlmapUrls = String(body.sqlmapUrls || '')
    .split(/[\n,]+/).map((x) => x.trim()).filter(Boolean);
  for (const u of sqlmapUrls) {
    try {
      const parsedUrl = new URL(u);
      if (parsedUrl.hostname !== parsed.hostname) {
        return json({ error: 'لينكات sqlmap لازم تكون على نفس الموقع: ' + parsed.hostname }, 400);
      }
    } catch (e) {
      return json({ error: 'لينك sqlmap مش مفهوم: ' + u }, 400);
    }
  }
  const port = parsed.port ? Number(parsed.port) : (parsed.protocol === 'https:' ? 443 : 80);
  if (port !== 80 && port !== 443) {
    return json({ error: 'الفحص العميق على البورتات 80 و443 بس.' }, 400);
  }

  const guard = await assertPublicHost(parsed.hostname);
  if (!guard.ok) {
    return json({
      error: guard.code === 'dns'
        ? 'مش قادر أحل اسم النطاق ده لعنوان IP. اتأكد إن الاسم صح وإن الموقع شغال.'
        : guard.reason,
    }, 400);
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

  // The record: what was declared, for which host, when, and a hash of the text.
  const declaredAt = new Date().toISOString();
  const declaredHash = await sha256(DECLARATION_TEXT + '|' + parsed.hostname + '|' + declaredAt);
  const since = Date.now();

  const dispatch = await gh(env, '/repos/' + REPO + '/actions/workflows/' + WORKFLOW + '/dispatches', {
    method: 'POST',
    body: JSON.stringify({
      ref: 'main',
      inputs: {
        target,
        mode,
        sqlmap_urls: sqlmapUrls.join(','),
        declared_at: declaredAt,
        declared_hash: declaredHash,
        declared_text: DECLARATION_TEXT,
      },
    }),
  });
  if (dispatch.status !== 204) {
    return json({
      error: 'مش قادر أبدأ الفحص على GitHub (HTTP ' + dispatch.status + ').',
      detail: (dispatch.data && dispatch.data.message) || '',
    }, 502);
  }

  return json({
    ok: true,
    target,
    mode,
    since,
    declaration: { text: DECLARATION_TEXT, host: parsed.hostname, at: declaredAt, hash: declaredHash },
    message: 'الفحص العميق اتبعت لـ GitHub.',
  });
}
