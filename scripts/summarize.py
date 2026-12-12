#!/usr/bin/env python3
"""Turns the raw scanner output into one Arabic summary file.

Usage: python3 scripts/summarize.py <artifacts-dir> <output-dir>

Only what the tools actually wrote is reported. A tool that produced nothing,
or was cut off by its timeout, is said to have produced nothing — never turned
into a pass.
"""
import datetime
import json
import os
import re
import sys

SEV_AR = {
    'critical': ('🔴', 'خطير'),
    'high': ('🔴', 'عالي'),
    'medium': ('🟠', 'متوسط'),
    'low': ('🟡', 'بسيط'),
    'info': ('⚪', 'معلومة'),
    'informational': ('⚪', 'معلومة'),
}
SEV_ORDER = ['critical', 'high', 'medium', 'low', 'info']
NIKTO_SKIP = (
    'Target IP', 'Target Host', 'Target Hostname', 'Target Port', 'Target Server',
    'Start Time', 'End Time', 'host(s) tested', 'No web server found',
)


def read_status(folder, name):
    path = os.path.join(folder, name + '.status')
    if not os.path.exists(path):
        return None
    text = open(path, encoding='utf-8', errors='replace').read().strip()
    m = re.search(r'(\d+)', text)
    return int(m.group(1)) if m else None


def status_note(rc, produced):
    if rc == 124:
        return '⏱️ الأداة اتقطعت لما الوقت المسموح خلص، فالنتيجة ناقصة.'
    if not produced:
        if rc is None:
            return '⚠️ الأداة ماشتغلتش في التشغيل ده (مفيش ناتج خالص).'
        return '⚠️ الأداة رجعت بكود %d ومفيش ناتج (شوف لوج الـ run).' % rc
    if rc not in (0, 1, 2, None):
        return '⚠️ الأداة رجعت بكود %d — الناتج ممكن يكون ناقص.' % rc
    return ''


def read_jsonl(path):
    items = []
    seen = set()
    if not os.path.exists(path):
        return items
    with open(path, encoding='utf-8', errors='replace') as fh:
        for line in fh:
            line = line.strip()
            if not line:
                continue
            try:
                d = json.loads(line)
            except ValueError:
                continue
            info = d.get('info') or {}
            extracted = d.get('extracted-results') or []
            if isinstance(extracted, str):
                extracted = [extracted]
            matcher = d.get('matcher-name') or ''
            key = (d.get('template-id'), d.get('matched-at'), matcher, tuple(extracted))
            if key in seen:
                continue
            seen.add(key)
            items.append({
                'name': info.get('name') or d.get('template-id') or 'بدون اسم',
                'severity': str(info.get('severity') or 'info').lower(),
                'url': d.get('matched-at') or d.get('host') or '',
                'id': d.get('template-id') or '',
                'matcher': str(matcher),
                'extracted': [str(x)[:160] for x in extracted][:6],
                'desc': re.sub(r'\s+', ' ', str(info.get('description') or ''))[:300],
            })
    return items


def read_nikto(path):
    lines = []
    if not os.path.exists(path):
        return lines
    with open(path, encoding='utf-8', errors='replace') as fh:
        for raw in fh:
            line = raw.rstrip()
            if not line.startswith('+ '):
                continue
            body = line[2:].strip()
            if any(skip in body for skip in NIKTO_SKIP):
                continue
            if body not in lines:
                lines.append(body)
    return lines


def read_zap(path):
    alerts = []
    if not os.path.exists(path):
        return alerts
    try:
        with open(path, encoding='utf-8', errors='replace') as fh:
            data = json.load(fh)
    except ValueError:
        return alerts
    for site in data.get('site', []) or []:
        for alert in site.get('alerts', []) or []:
            risk = str(alert.get('riskdesc') or alert.get('risk') or '').split(' ')[0].lower()
            uris = [i.get('uri') for i in (alert.get('instances') or []) if i.get('uri')][:3]
            alerts.append({
                'name': alert.get('alert') or 'بدون اسم',
                'risk': risk or 'info',
                'uris': uris,
                'desc': re.sub(r'<[^>]+>', '', str(alert.get('desc') or ''))[:300],
            })
    return alerts


def read_sqlmap(path):
    hits = []
    if not os.path.exists(path):
        return hits
    with open(path, encoding='utf-8', errors='replace') as fh:
        for raw in fh:
            line = raw.strip()
            if re.search(r'(is vulnerable|Parameter:|injectable|Type: (boolean|time|UNION|error))', line, re.I):
                if line not in hits:
                    hits.append(line[:200])
    return hits


def sev_key(value):
    value = (value or '').lower()
    if value in ('informational', 'info'):
        return 'info'
    return value if value in SEV_AR else 'info'


def main():
    artifacts = sys.argv[1] if len(sys.argv) > 1 else 'artifacts'
    outdir = sys.argv[2] if len(sys.argv) > 2 else 'scan-results'
    now = datetime.datetime.utcnow().strftime('%Y-%m-%d %H:%M UTC')
    day = datetime.datetime.utcnow().strftime('%Y-%m-%d')

    runs = []
    for entry in sorted(os.listdir(artifacts)) if os.path.isdir(artifacts) else []:
        folder = os.path.join(artifacts, entry)
        if not os.path.isdir(folder):
            continue
        if not any(os.scandir(folder)):
            continue
        tfile = os.path.join(folder, 'target.txt')
        target = ''
        if os.path.exists(tfile):
            target = open(tfile, encoding='utf-8', errors='replace').read().strip()
        target = target or entry
        nuclei = read_jsonl(os.path.join(folder, 'nuclei.jsonl'))
        nikto = read_nikto(os.path.join(folder, 'nikto.txt'))
        zap = read_zap(os.path.join(folder, 'zap', 'zap.json'))
        sqlmap = read_sqlmap(os.path.join(folder, 'sqlmap.txt'))
        mode = os.environ.get('SCAN_MODE', 'passive')
        zap_all = list(zap)
        zap_other = []
        if mode == 'active':
            # The active tier is about injection: XSS/SQLi alerts are the findings,
            # the rest is kept separately instead of being thrown away.
            is_injection = lambda z: re.search(r'(cross site scripting|xss|sql ?injection|sqli)', z['name'] or '', re.I)
            zap = [z for z in zap_all if is_injection(z)]
            zap_other = [z for z in zap_all if not is_injection(z)]
        runs.append({
            'target': target,
            'nuclei': nuclei,
            'nikto': nikto,
            'zap': zap,
            'zap_other': zap_other,
            'zap_total': len(zap_all),
            'sqlmap': sqlmap,
            'mode': mode,
            'notes': [
                ('Nuclei', status_note(read_status(folder, 'nuclei'), bool(nuclei))),
                ('Nikto', status_note(read_status(folder, 'nikto'), bool(nikto))),
                ('ZAP', status_note(read_status(folder, 'zap'), bool(zap_all))),
            ],
        })

    total = {k: 0 for k in SEV_ORDER}
    for run in runs:
        for f in run['nuclei']:
            total[sev_key(f['severity'])] += 1
        for z in run['zap']:
            total[sev_key(z['risk'])] += 1
        total['info'] += len(run['nikto'])

    md = []
    md.append('# نتيجة الفحص العميق — %s' % now)
    md.append('')
    md.append('فحص آلي (Nuclei + Nikto + ZAP baseline) على المواقع المسجّلة في `.github/scan-targets.json`. كل الأدوات قراءة فقط: مفيش قوالب هجومية، ولا تخمين كلمات سر، ولا fuzzing، ولا استغلال ثغرة.')
    md.append('')
    md.append('النتيجة دي ملاحظات أدوات مش تقرير مخترق. أي حاجة مش ظاهرة هنا مش معناها إنها آمنة، وأي أداة ماشتغلتش مكتوب جنبها إنها ماشتغلتش.')
    md.append('')
    if os.environ.get('DECLARED_HASH'):
        md.append('## تصريح الفحص')
        md.append('')
        md.append('- الموقع: %s' % os.environ.get('DECLARED_TARGET', ''))
        md.append('- النص اللي اتقبل: %s' % os.environ.get('DECLARED_TEXT', ''))
        md.append('- وقت الإقرار: %s' % os.environ.get('DECLARED_AT', ''))
        md.append('- بصمة النص (SHA-256): `%s`' % os.environ.get('DECLARED_HASH', ''))
        md.append('')
    md.append('## الملخص')
    md.append('')
    md.append('| الموقع | Nuclei | Nikto | ZAP |')
    md.append('|---|---|---|---|')
    for run in runs:
        sev = {}
        for f in run['nuclei']:
            sev[sev_key(f['severity'])] = sev.get(sev_key(f['severity']), 0) + 1
        nuc = '، '.join('%s %d' % (SEV_AR[k][1], v) for k, v in sev.items()) or 'مفيش'
        zap_note = dict(run['notes']).get('ZAP') or ''
        zap_cell = str(len(run['zap'])) if run['zap'] else ('ماشتغلتش' if zap_note else 'مفيش')
        md.append('| %s | %s | %d | %s |' % (run['target'], nuc, len(run['nikto']), zap_cell))
    md.append('')
    md.append('الإجمالي: %d خطير، %d عالي، %d متوسط، %d بسيط، %d معلومة.' % (
        total['critical'], total['high'], total['medium'], total['low'], total['info']))
    md.append('')

    for run in runs:
        md.append('## %s' % run['target'])
        md.append('')
        for tool, n in run['notes']:
            if n:
                md.append('> **%s:** %s' % (tool, n))
                md.append('')

        if run['nuclei']:
            md.append('### Nuclei')
            md.append('')
            for f in sorted(run['nuclei'], key=lambda x: SEV_ORDER.index(sev_key(x['severity']))):
                icon, label = SEV_AR[sev_key(f['severity'])]
                md.append('- %s **%s** (%s) — `%s`' % (icon, f['name'], label, f['url']))
                if f['extracted']:
                    md.append('  - اتشاف: %s' % '، '.join('`%s`' % e for e in f['extracted']))
                elif f['matcher']:
                    md.append('  - الاختبار: `%s`' % f['matcher'])
                elif f['desc']:
                    md.append('  - %s' % f['desc'])
            md.append('')
        if run['zap']:
            md.append('### ZAP (فحص سلبي)')
            md.append('')
            for z in sorted(run['zap'], key=lambda x: SEV_ORDER.index(sev_key(x['risk']))):
                icon, label = SEV_AR[sev_key(z['risk'])]
                where = '`%s`' % z['uris'][0] if z['uris'] else '—'
                md.append('- %s **%s** (%s) — %s' % (icon, z['name'], label, where))
                if z['desc']:
                    md.append('  - %s' % z['desc'])
            md.append('')
        if run.get('sqlmap'):
            md.append('### sqlmap (اللينكات اللي انت حددتها بس)')
            md.append('')
            for line in run['sqlmap'][:30]:
                md.append('- %s' % line)
            md.append('')
        if run['nikto']:
            md.append('### Nikto (ملاحظات)')
            md.append('')
            for line in run['nikto'][:40]:
                md.append('- %s' % line)
            if len(run['nikto']) > 40:
                md.append('- … و%d ملاحظة تانية (شوف الـ artifact)' % (len(run['nikto']) - 40))
            md.append('')
        if not (run['nuclei'] or run['nikto'] or run['zap']):
            md.append('مفيش أي ناتج من التلات أدوات في التشغيل ده. ده مش دليل إن الموقع سليم — شوف لوج الـ run.')
            md.append('')

    md.append('---')
    md.append('ملفات JSON الخام لكل تشغيل موجودة في الـ artifacts بتاعة الـ workflow.')
    text = '\n'.join(md) + '\n'

    os.makedirs(os.path.join(outdir, 'runs'), exist_ok=True)
    with open(os.path.join(outdir, 'latest.md'), 'w', encoding='utf-8') as fh:
        fh.write(text)
    with open(os.path.join(outdir, 'runs', '%s.md' % day), 'w', encoding='utf-8') as fh:
        fh.write(text)

    # Machine-readable copy for the website: it lets the site show the findings
    # of one specific run, and refuse to show an older run's results.
    run_id = os.environ.get('GITHUB_RUN_ID', '')
    declaration = None
    if os.environ.get('DECLARED_HASH'):
        declaration = {
            'target': os.environ.get('DECLARED_TARGET', ''),
            'text': os.environ.get('DECLARED_TEXT', ''),
            'at': os.environ.get('DECLARED_AT', ''),
            'hash': os.environ.get('DECLARED_HASH', ''),
        }
    payload = {
        'run_id': run_id,
        'declaration': declaration,
        'generated_at': datetime.datetime.now(datetime.timezone.utc).isoformat(),
        'totals': total,
        'targets': [
            {
                'target': run['target'],
                'run_id': run_id,
                'declaration': declaration,
                'nuclei': run['nuclei'],
                'nikto': run['nikto'],
                'zap': run['zap'],
                'zap_other': run.get('zap_other', []),
                'zap_total': run.get('zap_total', len(run['zap'])),
                'sqlmap': run.get('sqlmap', []),
                'mode': run.get('mode', 'passive'),
                'notes': {tool: note for tool, note in run['notes'] if note},
            }
            for run in runs
        ],
    }
    with open(os.path.join(outdir, 'last-run.json'), 'w', encoding='utf-8') as fh:
        json.dump(payload, fh, ensure_ascii=False, indent=1)
    print(text)


if __name__ == '__main__':
    main()
