import 'dart:convert';
import 'dart:io';

import 'models.dart';

/// خطأ من السيرفر بنص عربي جاهز للعرض (401 كود غلط، 429 حد المعدل، 428 إقرار…).
class ApiException implements Exception {
  ApiException(this.message, [this.status = 0]);

  final String message;
  final int status;

  @override
  String toString() => message;
}

/// عميل الـ API بتاع الأداة. نفس السيرفر اللي الموقع بيستخدمه،
/// فمفيش باك إند جديد ومفيش حساب ولا تسجيل.
class Api {
  Api({String? base}) : base = base ?? 'https://shokr-scan.pages.dev';

  final String base;

  static const Duration _connect = Duration(seconds: 15);
  static const Duration _read = Duration(seconds: 45);

  Future<Map<String, dynamic>> _send(String method, String path, {Object? body}) async {
    final client = HttpClient()..connectionTimeout = _connect;
    try {
      final uri = Uri.parse('$base$path');
      final req = await client.openUrl(method, uri).timeout(_connect);
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      req.headers.set(HttpHeaders.userAgentHeader, 'ShokrScanApp/1.0');
      if (body != null) {
        final bytes = utf8.encode(jsonEncode(body));
        req.headers.contentType = ContentType('application', 'json', charset: 'utf-8');
        req.headers.contentLength = bytes.length;
        req.add(bytes);
      }
      final res = await req.close().timeout(_read);
      final text = await res.transform(utf8.decoder).join().timeout(_read);
      dynamic decoded;
      if (text.isNotEmpty) {
        try {
          decoded = jsonDecode(text);
        } catch (_) {
          decoded = null;
        }
      }
      if (res.statusCode >= 400) {
        final message = (decoded is Map && decoded['error'] is String)
            ? decoded['error'] as String
            : 'السيرفر رد بـ HTTP ${res.statusCode}.';
        throw ApiException(message, res.statusCode);
      }
      if (decoded is! Map<String, dynamic>) {
        throw ApiException('رد السيرفر مش مفهوم (HTTP ${res.statusCode}).', res.statusCode);
      }
      return decoded;
    } on SocketException {
      throw ApiException('مفيش نت، أو مش قادر أوصل للسيرفر.');
    } on HttpException {
      throw ApiException('الاتصال بالسيرفر اتقطع.');
    } finally {
      client.close(force: false);
    }
  }

  Future<ScanReport> scan(String url) async {
    final data = await _send('POST', '/api/scan', body: {'url': url});
    return ScanReport.fromJson(data);
  }

  Future<DeepConfig> deepConfig() async {
    final data = await _send('GET', '/api/deep');
    return DeepConfig.fromJson(data);
  }

  Future<DeepStart> startDeep({
    required String url,
    required String code,
    required String mode,
    List<String> sqlmapUrls = const [],
  }) async {
    final data = await _send('POST', '/api/deep', body: {
      'url': url,
      'code': code,
      'mode': mode,
      'declaration': {'accepted': true},
      'sqlmap_urls': sqlmapUrls,
    });
    return DeepStart.fromJson(data);
  }

  Future<DeepStatus> deepStatus({required String target, required int since}) async {
    final query = Uri(queryParameters: {'target': target, 'since': '$since'}).query;
    final data = await _send('GET', '/api/deep/status?$query');
    return DeepStatus.fromJson(data);
  }
}
