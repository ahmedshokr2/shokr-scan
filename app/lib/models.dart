// نماذج ردود الـ API. كل حاجة جاية من السيرفر بتتقرأ هنا مرة واحدة،
// والباقي من التطبيق بيشتغل على كائنات عادية.

String _str(dynamic v, [String fallback = '']) => v == null ? fallback : v.toString();

int _int(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(_str(v)) ?? fallback;
}

List<String> _strList(dynamic v) {
  if (v is List) return v.map((e) => _str(e)).where((e) => e.isNotEmpty).toList();
  return const [];
}

class Finding {
  Finding({
    required this.key,
    required this.label,
    required this.status,
    required this.severity,
    required this.observed,
    required this.why,
    required this.fix,
  });

  final String key;
  final String label;
  final String status;
  final String severity;
  final String observed;
  final String why;
  final String fix;

  factory Finding.fromJson(Map<String, dynamic> j) => Finding(
        key: _str(j['key']),
        label: _str(j['label'], 'بند'),
        status: _str(j['status'], 'fail'),
        severity: _str(j['severity'], 'low'),
        observed: _str(j['observed']),
        why: _str(j['why']),
        fix: _str(j['fix']),
      );
}

class PassedItem {
  PassedItem({required this.label, required this.observed});

  final String label;
  final String observed;

  factory PassedItem.fromJson(Map<String, dynamic> j) =>
      PassedItem(label: _str(j['label'], 'بند'), observed: _str(j['observed']));
}

/// نتيجة فحص. لو [ok] بتبقى تقرير كامل، ولو لأ بتبقى سبب الفشل بالنص العربي
/// اللي السيرفر رجّعه (عنوان + التفاصيل + معناها).
class ScanReport {
  ScanReport({
    required this.ok,
    required this.target,
    this.finalUrl,
    this.host,
    this.httpStatus,
    this.score = 0,
    this.grade,
    this.deduction = 0,
    this.partial = false,
    this.partialNote,
    this.summary,
    this.findings = const [],
    this.passed = const [],
    this.notChecked = const [],
    this.redirects = const [],
    this.tookMs = 0,
    this.scannedAt,
    this.limits,
    this.kind,
    this.title,
    this.detail,
    this.meaning,
  });

  final bool ok;
  final String target;
  final String? finalUrl;
  final String? host;
  final int? httpStatus;
  final int score;
  final String? grade;
  final int deduction;
  final bool partial;
  final String? partialNote;
  final String? summary;
  final List<Finding> findings;
  final List<PassedItem> passed;
  final List<String> notChecked;
  final List<String> redirects;
  final int tookMs;
  final DateTime? scannedAt;
  final String? limits;

  // حقول الفشل
  final String? kind;
  final String? title;
  final String? detail;
  final String? meaning;

  bool get failed => !ok;

  factory ScanReport.fromJson(Map<String, dynamic> j) {
    final ok = j['ok'] == true;
    return ScanReport(
      ok: ok,
      target: _str(j['target']),
      finalUrl: j['finalUrl'] == null ? null : _str(j['finalUrl']),
      host: j['host'] == null ? null : _str(j['host']),
      httpStatus: j['status'] == null ? null : _int(j['status']),
      score: _int(j['score']),
      grade: j['grade'] == null ? null : _str(j['grade']),
      deduction: _int(j['deduction']),
      partial: j['partial'] == true,
      partialNote: j['partialNote'] == null ? null : _str(j['partialNote']),
      summary: j['summary'] == null ? null : _str(j['summary']),
      findings: (j['findings'] is List)
          ? (j['findings'] as List)
              .whereType<Map<String, dynamic>>()
              .map(Finding.fromJson)
              .toList()
          : const [],
      passed: (j['passed'] is List)
          ? (j['passed'] as List)
              .whereType<Map<String, dynamic>>()
              .map(PassedItem.fromJson)
              .toList()
          : const [],
      notChecked: _strList(j['notChecked']),
      redirects: _strList(j['redirects']),
      tookMs: _int(j['tookMs']),
      scannedAt: DateTime.tryParse(_str(j['scannedAt'])),
      limits: j['limits'] == null ? null : _str(j['limits']),
      kind: j['kind'] == null ? null : _str(j['kind']),
      title: j['title'] == null ? null : _str(j['title']),
      detail: j['detail'] == null ? null : _str(j['detail']),
      meaning: j['meaning'] == null ? null : _str(j['meaning']),
    );
  }

  /// بنحفظ الرد زي ما هو في السجل المحلي عشان نرجّعه بالكامل بعدين.
  Map<String, dynamic> toJson() => {
        'ok': ok,
        'target': target,
        'finalUrl': finalUrl,
        'host': host,
        'status': httpStatus,
        'score': score,
        'grade': grade,
        'deduction': deduction,
        'partial': partial,
        'partialNote': partialNote,
        'summary': summary,
        'findings': findings
            .map((f) => {
                  'key': f.key,
                  'label': f.label,
                  'status': f.status,
                  'severity': f.severity,
                  'observed': f.observed,
                  'why': f.why,
                  'fix': f.fix,
                })
            .toList(),
        'passed': passed.map((p) => {'label': p.label, 'observed': p.observed}).toList(),
        'notChecked': notChecked,
        'redirects': redirects,
        'tookMs': tookMs,
        'scannedAt': scannedAt?.toIso8601String(),
        'limits': limits,
        'kind': kind,
        'title': title,
        'detail': detail,
        'meaning': meaning,
      };

  /// ملخص التقرير كنص، للحفظ أو المشاركة.
  String toMarkdown() {
    final b = StringBuffer();
    b.writeln('# Shokr Scan — $target');
    if (failed) {
      b.writeln();
      b.writeln('تعذّر إتمام الفحص: ${title ?? ''}');
      if (detail != null) b.writeln(detail);
      if (meaning != null) b.writeln(meaning);
      return b.toString();
    }
    b.writeln();
    b.writeln('- الدرجة: $score/100 ($grade)');
    if (finalUrl != null && finalUrl != target) b.writeln('- اللينك النهائي: $finalUrl');
    if (scannedAt != null) b.writeln('- الوقت: ${scannedAt!.toLocal()}');
    if (summary != null && summary!.isNotEmpty) {
      b.writeln();
      b.writeln(summary);
    }
    if (findings.isNotEmpty) {
      b.writeln();
      b.writeln('## الملاحظات');
      for (final f in findings) {
        b.writeln();
        b.writeln('### [${severityLabelAr(f.severity)}] ${f.label}');
        b.writeln('- اللي اتشاف: ${f.observed}');
        b.writeln('- ليه مهم: ${f.why}');
        b.writeln('- الإصلاح: ${f.fix}');
      }
    }
    if (passed.isNotEmpty) {
      b.writeln();
      b.writeln('## اللي عدّى');
      for (final p in passed) {
        b.writeln('- ${p.label}: ${p.observed}');
      }
    }
    if (notChecked.isNotEmpty) {
      b.writeln();
      b.writeln('## مش متفحص');
      for (final n in notChecked) {
        b.writeln('- $n');
      }
    }
    return b.toString();
  }

  static String severityLabelAr(String s) {
    switch (s) {
      case 'critical':
        return 'خطير';
      case 'high':
        return 'عالي';
      case 'medium':
        return 'متوسط';
      case 'low':
        return 'منخفض';
      default:
        return 'معلومة';
    }
  }
}

class DeepConfig {
  const DeepConfig({required this.declaration, required this.maxPerHour, required this.ownerTargets});

  final String declaration;
  final int maxPerHour;
  final List<String> ownerTargets;

  static const fallback = DeepConfig(
    declaration: 'أقر بأني مالك الموقع أو معايا تصريح مكتوب بفحصه',
    maxPerHour: 3,
    ownerTargets: [
      'https://lecture-ai-ehf.pages.dev',
      'https://shokr-scan.pages.dev',
      'https://shokr-store.pages.dev',
      'https://shokr-tracker.vercel.app',
    ],
  );

  factory DeepConfig.fromJson(Map<String, dynamic> j) => DeepConfig(
        declaration: _str(j['declaration'], fallback.declaration),
        maxPerHour: _int(j['maxPerHour'], 3),
        ownerTargets: _strList(j['ownerTargets']),
      );
}

class DeepStart {
  DeepStart({
    required this.target,
    required this.mode,
    required this.since,
    required this.message,
    this.declarationText,
    this.declarationHost,
    this.declarationAt,
    this.declarationHash,
  });

  final String target;
  final String mode;
  final int since;
  final String message;
  final String? declarationText;
  final String? declarationHost;
  final String? declarationAt;
  final String? declarationHash;

  factory DeepStart.fromJson(Map<String, dynamic> j) {
    final d = j['declaration'];
    final dm = d is Map ? d : const {};
    return DeepStart(
      target: _str(j['target']),
      mode: _str(j['mode'], 'passive'),
      since: _int(j['since']),
      message: _str(j['message'], 'الفحص اتبعت.'),
      declarationText: dm['text'] == null ? null : _str(dm['text']),
      declarationHost: dm['host'] == null ? null : _str(dm['host']),
      declarationAt: dm['at'] == null ? null : _str(dm['at']),
      declarationHash: dm['hash'] == null ? null : _str(dm['hash']),
    );
  }
}

class DeepFinding {
  DeepFinding({
    required this.name,
    required this.severity,
    this.url,
    this.id,
    this.desc,
    this.matcher,
  });

  final String name;
  final String severity;
  final String? url;
  final String? id;
  final String? desc;
  final String? matcher;

  factory DeepFinding.fromJson(Map<String, dynamic> j) => DeepFinding(
        name: _str(j['name'], 'بدون اسم'),
        severity: _str(j['severity'], 'info').toLowerCase(),
        url: j['url'] == null ? null : _str(j['url']),
        id: j['id'] == null ? null : _str(j['id']),
        desc: j['desc'] == null ? null : _str(j['desc']),
        matcher: j['matcher'] == null || _str(j['matcher']).isEmpty ? null : _str(j['matcher']),
      );
}

class ZapAlert {
  ZapAlert({required this.name, required this.risk, required this.uris, this.desc});

  final String name;
  final String risk;
  final List<String> uris;
  final String? desc;

  factory ZapAlert.fromJson(Map<String, dynamic> j) => ZapAlert(
        name: _str(j['name'], 'بدون اسم'),
        risk: _str(j['risk'], 'info').toLowerCase(),
        uris: _strList(j['uris']),
        desc: j['desc'] == null ? null : _str(j['desc']),
      );
}

/// نتيجة فحص عميق مكتمل، زي ما بتتسجل في scan-results/last-run.json.
class DeepResult {
  DeepResult({
    required this.target,
    required this.mode,
    required this.runId,
    required this.nuclei,
    required this.nikto,
    required this.zap,
    required this.zapOther,
    required this.zapTotal,
    required this.sqlmap,
    required this.notes,
  });

  final String target;
  final String mode;
  final String runId;
  final List<DeepFinding> nuclei;
  final List<String> nikto;
  final List<ZapAlert> zap;
  final List<ZapAlert> zapOther;
  final int zapTotal;
  final List<String> sqlmap;
  final Map<String, String> notes;

  bool get active => mode == 'active';

  int get total => nuclei.length + nikto.length + zap.length + zapOther.length + sqlmap.length;

  factory DeepResult.fromJson(Map<String, dynamic> j) {
    final notes = <String, String>{};
    final rawNotes = j['notes'];
    if (rawNotes is Map) {
      rawNotes.forEach((k, v) => notes[_str(k)] = _str(v));
    }
    return DeepResult(
      target: _str(j['target']),
      mode: _str(j['mode'], 'passive'),
      runId: _str(j['run_id']),
      nuclei: (j['nuclei'] is List)
          ? (j['nuclei'] as List).whereType<Map<String, dynamic>>().map(DeepFinding.fromJson).toList()
          : const [],
      nikto: _strList(j['nikto']),
      zap: (j['zap'] is List)
          ? (j['zap'] as List).whereType<Map<String, dynamic>>().map(ZapAlert.fromJson).toList()
          : const [],
      zapOther: (j['zap_other'] is List)
          ? (j['zap_other'] as List).whereType<Map<String, dynamic>>().map(ZapAlert.fromJson).toList()
          : const [],
      zapTotal: _int(j['zap_total']),
      sqlmap: _strList(j['sqlmap']),
      notes: notes,
    );
  }
}

class DeepStatus {
  DeepStatus({
    required this.state,
    this.message,
    this.runUrl,
    this.runId,
    this.elapsedMs,
    this.result,
    this.conclusion,
    this.generatedAt,
  });

  /// queued | in_progress | requested | waiting | done | failed | missing | error
  final String state;
  final String? message;
  final String? runUrl;
  final String? runId;
  final int? elapsedMs;
  final DeepResult? result;
  final String? conclusion;
  final String? generatedAt;

  bool get finished => state == 'done' || state == 'failed' || state == 'missing' || state == 'error';
  bool get running => state == 'queued' || state == 'in_progress' || state == 'requested' || state == 'waiting';

  factory DeepStatus.fromJson(Map<String, dynamic> j) => DeepStatus(
        state: _str(j['state'], 'queued'),
        message: j['message'] == null ? null : _str(j['message']),
        runUrl: j['runUrl'] == null ? null : _str(j['runUrl']),
        runId: j['runId'] == null ? null : _str(j['runId']),
        elapsedMs: j['elapsedMs'] == null ? null : _int(j['elapsedMs']),
        result: j['result'] is Map<String, dynamic> ? DeepResult.fromJson(j['result'] as Map<String, dynamic>) : null,
        conclusion: j['conclusion'] == null ? null : _str(j['conclusion']),
        generatedAt: j['generatedAt'] == null ? null : _str(j['generatedAt']),
      );
}
