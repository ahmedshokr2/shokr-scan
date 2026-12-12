import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shokr_scan/models.dart';

Map<String, dynamic> _fixture(String name) =>
    jsonDecode(File('test/fixtures/$name').readAsStringSync()) as Map<String, dynamic>;

void main() {
  test('تقرير سليم من رد حقيقي للسيرفر', () {
    final report = ScanReport.fromJson(_fixture('scan-clean.json'));
    expect(report.ok, isTrue);
    expect(report.score, 96);
    expect(report.grade, 'A');
    expect(report.host, 'lecture-ai-ehf.pages.dev');
    expect(report.findings.length, 1);
    expect(report.notChecked.length, greaterThan(4));
    expect(report.passed, isNotEmpty);
    expect(report.summary, isNotNull);
    expect(report.toJson()['score'], 96);
  });

  test('تقرير فيه ملاحظات: البنود والمجموعات', () {
    final report = ScanReport.fromJson(_fixture('scan-findings.json'));
    expect(report.ok, isTrue);
    expect(report.score, 89);
    expect(report.findings.length, 3);
    for (final f in report.findings) {
      expect(f.label, isNotEmpty);
      expect(f.observed, isNotEmpty);
      expect(f.fix, isNotEmpty);
      expect(['critical', 'high', 'medium', 'low'], contains(f.severity));
    }
  });

  test('رد فشل: مفيش درجة ولا ملاحظات', () {
    final report = ScanReport.fromJson({
      'ok': false,
      'kind': 'origin',
      'status': 525,
      'target': 'https://httpstat.us/525',
      'title': 'مقدرتش أوصل للموقع',
      'detail': 'الموقع رد بـ HTTP 525',
      'meaning': 'فشل تبادل SSL/TLS',
    });
    expect(report.failed, isTrue);
    expect(report.score, 0);
    expect(report.findings, isEmpty);
    expect(report.grade, isNull);
    expect(report.title, 'مقدرتش أوصل للموقع');
    expect(report.toMarkdown(), contains('تعذّر إتمام الفحص'));
  });

  test('نتيجة فحص عميق مكتملة من رد حقيقي', () {
    final status = DeepStatus.fromJson(_fixture('deep-status-done.json'));
    expect(status.state, 'done');
    expect(status.finished, isTrue);
    expect(status.runUrl, contains('actions/runs/'));
    final result = status.result!;
    expect(result.target, 'https://shokr-scan.pages.dev');
    expect(result.mode, 'passive');
    expect(result.nuclei, isNotEmpty);
    expect(result.nikto, isNotEmpty);
    expect(result.zap, isNotEmpty);
    expect(result.total, greaterThan(0));
  });

  test('حالات الفحص العميق غير المكتملة', () {
    final queued = DeepStatus.fromJson({'state': 'queued', 'message': 'في الطابور'});
    expect(queued.running, isTrue);
    expect(queued.result, isNull);

    final failed = DeepStatus.fromJson({
      'state': 'failed',
      'conclusion': 'failure',
      'runUrl': 'https://github.com/x/y/actions/runs/1',
      'message': 'التشغيل فشل على GitHub',
    });
    expect(failed.finished, isTrue);
    expect(failed.result, isNull);
  });

  test('الإقرار وأهداف صاحب الأداة من السيرفر', () {
    final config = DeepConfig.fromJson(_fixture('deep-config.json'));
    expect(config.declaration, contains('أقر'));
    expect(config.maxPerHour, 3);
    expect(config.ownerTargets, contains('https://shokr-scan.pages.dev'));
  });

  test('مشاركة التقرير كنص فيه الأقسام الثلاثة', () {
    final report = ScanReport.fromJson(_fixture('scan-findings.json'));
    final md = report.toMarkdown();
    expect(md, contains('# Shokr Scan'));
    expect(md, contains('اللي اتشاف'));
    expect(md, contains('ليه مهم'));
    expect(md, contains('الإصلاح'));
    expect(md, contains('مش متفحص'));
  });
}
