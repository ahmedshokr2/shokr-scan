#!/usr/bin/env python3
"""Turns the raw scanner output into one Arabic summary file.

Usage: python3 scripts/summarize.py <artifacts-dir> <output-dir>

Reads only what the tools actually wrote. Missing or empty output is reported as
"no output", never as a pass.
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
NIKTO_SKIP = (
    'Target IP', 'Target Hostname', 'Target Port', 'Start Time', 'End Time',
    'host(s) tested', 'No web server found', 'SSL Info', 'Platform:',
)


def read_jsonl(path):
    items = []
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
            items.append({
                'name': info.get('name') or d.get('template-id') or 'بدون اسم',
                'severity': str(info.get('severity') or 'info').lower(),
                'url': d.get('matched-at') or d.get('host') or '',
                'id': d.get('template-id') or '',
                'desc': re.sub(r'\s+', ' ', str(info.get('description') or ''))[:400],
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
                'desc': re.sub(r'<[^>]+>', '', str(alert.get('desc') or ''))[:400],
            })
    return alerts


def sev_key(value):
    value = (value or '').lower()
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
        target = ''
        tfile = os.path.join(folder, 'target.txt')
        if os.path.exists(tfile):
            target = open(tfile, encoding='utf-8', errors='replace').read().strip()
        target = target or entry
        runs.append({
            'target': target,
            'nuclei': read_jsonl(os.path.join(folder, 'nuclei.jsonl')),
            'nikto': read_nikto(os.path.join(folder, 'nikto.txt')),
            'zap': read_zap(os.path.join(folder, 'zap', 'zap.json')),
        })

    total = {'critical': 0, 'high': 0, 'medium': 0, 'low': 0, 'info': 0}
    for run in runs:
        for f in run['nuclei']:
            total[sev_key(f['severity'])] += 1
        for z in run['zap']:
            total[sev_key(z['risk'])] += 1
        total['info'] += len(run['nikto'])

    md = []
    md.append('# نتيجة الفحص العميق — %s' % now)
    md.append('')
    md.append('فحص آلي (Nuclei + Nikto + ZAP baseline) على المواقع المسجّلة في `.github/scan-targets.json`، وكل الطلبات من برّه وبقتل للقراءة فقط: مفيش قوالب هجومية ولا تخمين كلمات سر ولا fuzzing. النتيجة دي ملاحظات أدوات مش تقرير مخترق، وأي حاجة مش ظاهرة هنا مش معناها إنها آمنة.')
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
        md.append('| %s | %s | %d | %d |' % (run['target'], nuc, len(run['nikto']), len(run['zap'])))
    md.append('')
    md.append('الإجمالي: %d خطير، %d عالي، %d متوسط، %d بسيط، %d معلومة.' % (
        total['critical'], total['high'], total['medium'], total['low'], total['info']))
    md.append('')

    for run in runs:
        md.append('## %s' % run['target'])
        md.append('')
        if not (run['nuclei'] or run['nikto'] or run['zap']):
            md.append('مفيش أي ناتج من الأدوات التلاتة في التشغيل ده (ممكن يكون الموقع حجب الفحص أو الأدوات مالقيتش حاجة). ده مش دليل إن الموقع سليم.')
            md.append('')
            continue

        if run['nuclei']:
            md.append('### Nuclei')
            md.append('')
            for f in sorted(run['nuclei'], key=lambda x: list(SEV_AR).index(sev_key(x['severity']))):
                icon, label = SEV_AR[sev_key(f['severity'])]
                md.append('- %s **%s** (%s) — `%s`' % (icon, f['name'], label, f['url']))
                if f['desc']:
                    md.append('  - %s' % f['desc'])
            md.append('')
        if run['zap']:
            md.append('### ZAP (فحص سلبي)')
            md.append('')
            for z in sorted(run['zap'], key=lambda x: list(SEV_AR).index(sev_key(x['risk']))):
                icon, label = SEV_AR[sev_key(z['risk'])]
                where = '`%s`' % z['uris'][0] if z['uris'] else '—'
                md.append('- %s **%s** (%s) — %s' % (icon, z['name'], label, where))
                if z['desc']:
                    md.append('  - %s' % z['desc'][:300])
            md.append('')
        if run['nikto']:
            md.append('### Nikto (ملاحظات)')
            md.append('')
            for line in run['nikto'][:60]:
                md.append('- %s' % line)
            if len(run['nikto']) > 60:
                md.append('- … و%d ملاحظة تانية (شوف الـ artifact)' % (len(run['nikto']) - 60))
            md.append('')

    md.append('---')
    md.append('ملفات JSON الخام لكل تشغيل موجودة في الـ artifacts بتاعة الـ workflow.')
    text = '\n'.join(md) + '\n'

    os.makedirs(os.path.join(outdir, 'runs'), exist_ok=True)
    with open(os.path.join(outdir, 'latest.md'), 'w', encoding='utf-8') as fh:
        fh.write(text)
    with open(os.path.join(outdir, 'runs', '%s.md' % day), 'w', encoding='utf-8') as fh:
        fh.write(text)
    print(text)


if __name__ == '__main__':
    main()
