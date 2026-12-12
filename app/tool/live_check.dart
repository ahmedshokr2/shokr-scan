// فحص حقيقي على الـ API المباشر: بيتأكد إن التطبيق بيفهم الردود اللي بترجع فعلًا.
// التشغيل: dart run tool/live_check.dart [url]
import 'dart:io';

import 'package:shokr_scan/api.dart';

Future<void> main(List<String> args) async {
  final url = args.isNotEmpty ? args.first : 'https://lecture-ai-ehf.pages.dev';
  final api = Api();
  var failures = 0;

  void check(String label, bool ok, [String detail = '']) {
    stdout.writeln('${ok ? 'OK  ' : 'FAIL'}  $label${detail.isEmpty ? '' : '  —  $detail'}');
    if (!ok) failures++;
  }

  try {
    final config = await api.deepConfig();
    check('GET /api/deep', config.ownerTargets.isNotEmpty,
        'declaration="${config.declaration}" maxPerHour=${config.maxPerHour}');
  } on ApiException catch (e) {
    check('GET /api/deep', false, e.message);
  }

  try {
    final report = await api.scan(url);
    if (report.failed) {
      check('POST /api/scan', false, 'فشل: ${report.title} — ${report.detail}');
    } else {
      check(
          'POST /api/scan',
          report.score > 0,
          'score=${report.score} grade=${report.grade} findings=${report.findings.length} '
              'passed=${report.passed.length} notChecked=${report.notChecked.length}');
      final first = report.findings.isNotEmpty ? report.findings.first : null;
      if (first != null) {
        check('تفاصيل أول ملاحظة', first.observed.isNotEmpty && first.fix.isNotEmpty,
            '${first.label} [${first.severity}]');
      }
      check('مشاركة التقرير', report.toMarkdown().contains('## الملاحظات'),
          '${report.toMarkdown().length} حرف');
    }
  } on ApiException catch (e) {
    check('POST /api/scan', false, '${e.status}: ${e.message}');
  }

  final since = int.tryParse(Platform.environment['DEEP_SINCE'] ?? '') ?? 0;
  if (since > 0) {
    try {
      final status = await api.deepStatus(target: 'https://shokr-scan.pages.dev', since: since);
      check('GET /api/deep/status', status.state.isNotEmpty, 'state=${status.state} run=${status.runUrl ?? '-'}');
    } on ApiException catch (e) {
      check('GET /api/deep/status', false, '${e.status}: ${e.message}');
    }
  }

  stdout.writeln(failures == 0 ? '\nكل النداءات الحقيقية شغالة.' : '\n$failures نداء/نداءات فشلت.');
  exit(failures == 0 ? 0 : 1);
}
