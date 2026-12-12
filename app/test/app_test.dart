import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shokr_scan/api.dart';
import 'package:shokr_scan/models.dart';
import 'package:shokr_scan/screens/deep.dart';
import 'package:shokr_scan/screens/home.dart';
import 'package:shokr_scan/screens/result.dart';
import 'package:shokr_scan/storage.dart';
import 'package:shokr_scan/theme.dart';

Map<String, dynamic> _fixture(String name) =>
    jsonDecode(File('test/fixtures/$name').readAsStringSync()) as Map<String, dynamic>;

class FakeApi extends Api {
  FakeApi({required this.report, required this.status}) : super(base: 'https://test.invalid');

  final ScanReport report;
  final DeepStatus status;

  @override
  Future<ScanReport> scan(String url) async => report;

  @override
  Future<DeepConfig> deepConfig() async => DeepConfig.fromJson(_fixture('deep-config.json'));

  @override
  Future<DeepStart> startDeep({
    required String url,
    required String code,
    required String mode,
    List<String> sqlmapUrls = const [],
  }) async =>
      DeepStart(
        target: 'https://shokr-scan.pages.dev',
        mode: mode,
        since: DateTime.now().millisecondsSinceEpoch,
        message: 'الفحص اتبعت لـ GitHub.',
      );

  @override
  Future<DeepStatus> deepStatus({required String target, required int since}) async => status;
}

class ThrottledApi extends Api {
  ThrottledApi() : super(base: 'https://test.invalid');

  @override
  Future<ScanReport> scan(String url) async =>
      throw ApiException('استنى شوية قبل ما تفحص تاني. الحد المسموح 6 فحوصات كل 10 دقايق.', 429);
}

Future<void> _loadFonts() async {
  final cairo = FontLoader('Cairo')..addFont(rootBundle.load('assets/fonts/Cairo.ttf'));
  await cairo.load();

  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null) {
    final icons = File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (icons.existsSync()) {
      final bytes = icons.readAsBytesSync();
      final loader = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
      await loader.load();
    }
  }
}

Widget _wrap(Widget child) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    locale: const Locale('ar'),
    builder: (context, inner) => Directionality(
      textDirection: TextDirection.rtl,
      child: inner ?? const SizedBox.shrink(),
    ),
    home: child,
  );
}

/// اللقطات بتتقارن بس لما GOLDENS=1، عشان فروق الرسم بين الأجهزة
/// (نقطة هنا ونقطة هناك في تنعيم الخط) متوقفش البناء. اللقطات نفسها
/// بتتولّد وتتراجع بالعين: GOLDENS=1 flutter test --update-goldens
bool get _goldens => Platform.environment['GOLDENS'] == '1';

Future<void> _golden(WidgetTester tester, Finder finder, String name) async {
  if (!_goldens) return;
  await expectLater(finder, matchesGoldenFile(name));
}

Future<void> _phone(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

void main() {
  setUpAll(() async {
    await _loadFonts();
  });

  testWidgets('الشاشة الرئيسية: لينك وزر فحص ومواقعه الأربعة', (tester) async {
    await _phone(tester);
    final clean = _withScannedAt(ScanReport.fromJson(_fixture('scan-clean.json')), 25);
    final findings = _withScannedAt(ScanReport.fromJson(_fixture('scan-findings.json')), 180);
    final store = MemoryStore([findings, clean]);

    await tester.pumpWidget(_wrap(HomeScreen(api: FakeApi(report: clean, status: _done()), store: store)));
    await tester.pumpAndSettle();

    expect(find.text('افحص الموقع'), findsOneWidget);
    expect(find.text('lecture-ai-ehf.pages.dev'), findsWidgets);
    expect(find.text('shokr-tracker.vercel.app'), findsOneWidget);
    expect(find.text('آخر الفحوصات'), findsOneWidget);
    expect(find.text('96'), findsOneWidget);

    await _golden(tester, find.byType(HomeScreen), 'goldens/home.png');
  });

  testWidgets('الفحص من الشاشة الرئيسية بيوصل لتقرير كامل', (tester) async {
    await _phone(tester);
    final findings = ScanReport.fromJson(_fixture('scan-findings.json'));
    final store = MemoryStore();

    await tester.pumpWidget(_wrap(HomeScreen(api: FakeApi(report: findings, status: _done()), store: store)));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'https://github.com');
    await tester.tap(find.text('افحص الموقع'));
    await tester.pumpAndSettle();

    expect(find.byType(ResultScreen), findsOneWidget);
    expect(find.text('89'), findsOneWidget);
    expect(find.text('B'), findsOneWidget);
    expect(await store.history(), hasLength(1));
  });

  testWidgets('تقرير فيه ملاحظات: الدرجة والبنود والأقسام', (tester) async {
    await _phone(tester);
    final report = ScanReport.fromJson(_fixture('scan-findings.json'));

    await tester.pumpWidget(_wrap(ResultScreen(report: report)));
    await tester.pumpAndSettle();

    expect(find.text('89'), findsOneWidget);
    expect(find.textContaining('تقييم'), findsNothing);
    expect(find.byType(ExpansionTile), findsWidgets);

    await _golden(tester, find.byType(ResultScreen), 'goldens/result.png');
  });

  testWidgets('تقرير فشل: مفيش درجة ولا ملاحظات', (tester) async {
    await _phone(tester);
    final report = ScanReport.fromJson({
      'ok': false,
      'kind': 'origin',
      'status': 525,
      'target': 'https://httpstat.us/525',
      'title': 'مقدرتش أوصل للموقع',
      'detail': 'الموقع رد بـ HTTP 525 من httpstat.us',
      'meaning': 'فشل تبادل SSL/TLS بين الشبكة والسيرفر الأصلي.',
    });

    await tester.pumpWidget(_wrap(ResultScreen(report: report)));
    await tester.pumpAndSettle();

    expect(find.text('مقدرتش أوصل للموقع'), findsOneWidget);
    expect(find.textContaining('من 100'), findsNothing);
    await _golden(tester, find.byType(ResultScreen), 'goldens/result-failure.png');
  });

  testWidgets('429 بيظهر بالنص من غير ما التطبيق ينهار', (tester) async {
    await _phone(tester);
    await tester.pumpWidget(_wrap(HomeScreen(api: ThrottledApi(), store: MemoryStore())));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'https://example.com');
    await tester.tap(find.text('افحص الموقع'));
    await tester.pumpAndSettle();

    expect(find.textContaining('استنى شوية'), findsOneWidget);
    expect(find.byType(ResultScreen), findsNothing);
  });

  testWidgets('الفحص العميق: إقرار وكود ونتيجة أدوات حقيقية', (tester) async {
    await _phone(tester);
    final status = DeepStatus.fromJson(_fixture('deep-status-done.json'));
    final api = FakeApi(report: ScanReport.fromJson(_fixture('scan-clean.json')), status: status);
    final store = MemoryStore();

    await tester.pumpWidget(_wrap(DeepScreen(
      api: api,
      store: store,
      initialUrl: 'https://shokr-scan.pages.dev',
    )));
    await tester.pumpAndSettle();

    expect(find.text('ابدأ الفحص العميق'), findsOneWidget);
    expect(find.text('موقعك'), findsOneWidget, reason: 'موقع من قائمة صاحب الأداة');

    await tester.enterText(find.byType(TextField).at(1), 'shokr-test-code');
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();

    await _golden(tester, find.byType(DeepScreen), 'goldens/deep-form.png');

    await tester.tap(find.text('ابدأ الفحص العميق'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();

    expect(find.text('خلص الفحص'), findsOneWidget);
    expect(find.textContaining('actions/runs/'), findsOneWidget);

    // النتيجة تحت الشاشة، فبننزل لها زي المستخدم.
    await _golden(tester, find.byType(DeepScreen), 'goldens/deep-done.png');

    final result = status.result!;
    expect(result.nuclei, isNotEmpty);
    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await tester.pumpAndSettle();
    expect(find.text('Nuclei · ${result.nuclei.length}'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.text('ZAP · ${result.zap.length + result.zapOther.length}'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}

DeepStatus _done() => DeepStatus.fromJson(_fixture('deep-status-done.json'));

/// نفس التقرير بس بوقت نسبي، عشان «من كام دقيقة» تفضل ثابتة في اللقطة.
ScanReport _withScannedAt(ScanReport report, int minutesAgo) {
  final json = report.toJson()
    ..['scannedAt'] = DateTime.now().subtract(Duration(minutes: minutesAgo)).toIso8601String();
  return ScanReport.fromJson(json);
}
