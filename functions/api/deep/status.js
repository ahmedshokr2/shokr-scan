// Polls the deep scan: run state from GitHub, findings from the committed summary.
import { REPO, WORKFLOW, SUMMARY_PATH, ALLOWED_TARGETS, normalizeTarget, json, gh } from '../../_lib/config.js';

export async function onRequestGet({ request, env }) {
  const url = new URL(request.url);
  const target = normalizeTarget(url.searchParams.get('target'));
  const since = Number(url.searchParams.get('since') || 0);

  if (!target) return json({ error: 'لينك غير مفهوم.' }, 400);
  if (!ALLOWED_TARGETS.includes(target)) return json({ error: 'اللينك ده مش في قائمة الفحص العميق.' }, 403);
  if (!env.GITHUB_TOKEN) return json({ error: 'الفحص العميق مش مظبوط على السيرفر.' }, 503);

  const runs = await gh(env, '/repos/' + REPO + '/actions/workflows/' + WORKFLOW + '/runs?per_page=10&event=workflow_dispatch');
  if (!runs.ok) {
    return json({ state: 'error', message: 'مش قادر أسأل GitHub عن حالة التشغيل (HTTP ' + runs.status + ').' }, 502);
  }
  const list = runs.data.workflow_runs || [];
  const run = list.find((r) => new Date(r.created_at).getTime() >= since - 5000);
  if (!run) {
    return json({ state: 'queued', message: 'التشغيل لسه في طابور GitHub.' });
  }

  const elapsedMs = Date.now() - new Date(run.created_at).getTime();
  if (run.status === 'queued' || run.status === 'in_progress' || run.status === 'requested' || run.status === 'waiting') {
    return json({ state: run.status, elapsedMs, runUrl: run.html_url, runId: run.id });
  }
  if (run.conclusion !== 'success') {
    return json({
      state: 'failed', conclusion: run.conclusion, elapsedMs, runUrl: run.html_url, runId: run.id,
      message: run.conclusion === 'cancelled'
        ? 'التشغيل اتلغى.'
        : 'التشغيل فشل على GitHub. اللوج فيه السبب.',
    });
  }

  // Completed: read the summary the workflow committed for this exact run.
  const file = await gh(env, '/repos/' + REPO + '/contents/' + SUMMARY_PATH + '?ref=main', {
    headers: { accept: 'application/vnd.github.raw' },
  });
  if (!file.ok) {
    return json({
      state: 'missing', runUrl: run.html_url, runId: run.id,
      message: 'التشغيل خلص بس ملف النتيجة لسه مش متسجل في الريبو. جرّب تسأل تاني بعد دقيقة.',
    });
  }
  let summary = null;
  try { summary = JSON.parse(typeof file.data === 'string' ? file.data : JSON.stringify(file.data)); } catch (e) { summary = null; }
  if (!summary) {
    return json({ state: 'missing', runUrl: run.html_url, runId: run.id, message: 'ملف النتيجة مش مقروء.' });
  }
  const entry = (summary.targets || []).find((t) => t.target === target && String(t.run_id || summary.run_id) === String(run.id));
  if (!entry) {
    return json({
      state: 'missing', runUrl: run.html_url, runId: run.id,
      message: 'التشغيل خلص، بس النتيجة المتسجلة مش للتشغيل ده (ممكن تكون من تشغيل أقدم). جرّب تاني بعد دقيقة.',
    });
  }

  return json({
    state: 'done', runUrl: run.html_url, runId: run.id, target,
    elapsedMs, generatedAt: summary.generated_at || null,
    result: entry,
  });
}
