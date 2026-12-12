import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../storage.dart';
import '../theme.dart';
import '../widgets.dart';
import 'deep.dart';
import 'result.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.api, required this.store});

  final Api api;
  final Store store;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _url = TextEditingController();
  List<ScanReport> _history = const [];
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await widget.store.history();
    final settings = await widget.store.settings();
    if (!mounted) return;
    setState(() {
      _history = items;
      final last = settings['lastUrl'];
      if (_url.text.isEmpty && last is String && last.isNotEmpty) {
        _url.text = last;
      }
    });
  }

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final input = _url.text.trim();
    if (input.isEmpty) {
      setState(() => _error = 'اكتب لينك الموقع الأول.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final report = await widget.api.scan(input);
      await widget.store.addScan(report);
      await widget.store.saveSettings({'lastUrl': input});
      if (!mounted) return;
      setState(() {
        _busy = false;
        _history = [report, ..._history.where((r) => r.target != report.target)];
      });
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => ResultScreen(report: report)),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'حصل خطأ غير متوقع: $e';
      });
    }
  }

  Future<void> _openDeep() async {
    final input = _url.text.trim();
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => DeepScreen(api: widget.api, store: widget.store, initialUrl: input)),
    );
    _load();
  }

  Future<void> _clearHistory() async {
    await widget.store.clearHistory();
    if (!mounted) return;
    setState(() => _history = const []);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 36),
          children: [
            _header(),
            const SizedBox(height: 18),
            _scanCard(),
            if (_error != null) ...[
              const SizedBox(height: 12),
              _errorCard(_error!),
            ],
            const SizedBox(height: 14),
            GhostButton(
              label: 'فحص عميق · Nuclei · Nikto · ZAP',
              icon: Icons.travel_explore_rounded,
              onPressed: _busy ? null : _openDeep,
            ),
            const SizedBox(height: 22),
            if (_history.isNotEmpty) ...[
              Row(
                children: [
                  Expanded(child: SectionTitle(text: 'آخر الفحوصات')),
                  TextButton(
                    onPressed: _clearHistory,
                    child: Text('مسح', style: cairo(size: 12, color: ScanColors.muted)),
                  ),
                ],
              ),
              ..._history.map((r) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _historyTile(r),
                  )),
            ] else
              _emptyHistory(),
            const SizedBox(height: 18),
            Text(
              'الفحص بيتم من برّه الموقع: طلب واحد للصفحة، ٤ ملفات معروفة على نفس النطاق، واستعلامات DNS. '
              'مفيش زحف على صفحات تانية ومفيش فحص بورتات. والفحص العميق بكودك انت.',
              style: cairo(size: 11.5, color: ScanColors.muted, height: 1.85),
            ),
            const SizedBox(height: 10),
            Text('Shokr Scan · أحمد شوكر',
                style: cairo(
                    size: 11.5,
                    color: ScanColors.muted.withValues(alpha: 0.55),
                    weight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: ScanColors.line),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF1B2B46), Color(0xFF0E1727)],
            ),
          ),
          child: const Icon(Icons.shield_rounded, color: ScanColors.accent, size: 23),
        ),
        const SizedBox(width: 11),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Shokr Scan',
                style: cairo(size: 19, weight: FontWeight.w800, height: 1.35),
                textDirection: TextDirection.ltr),
            Text('فحص أمان المواقع من برّه', style: cairo(size: 12, color: ScanColors.muted, height: 1.4)),
          ],
        ),
      ],
    );
  }

  Widget _scanCard() {
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('لينك الموقع', style: cairo(size: 12.5, color: ScanColors.muted, height: 1.4)),
          const SizedBox(height: 8),
          TextField(
            controller: _url,
            enabled: !_busy,
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.left,
            keyboardType: TextInputType.url,
            textInputAction: TextInputAction.go,
            autocorrect: false,
            enableSuggestions: false,
            style: cairo(size: 15, height: 1.3),
            onSubmitted: (_) => _busy ? null : _scan(),
            decoration: InputDecoration(
              hintText: 'https://example.com',
              prefixIcon: const Icon(Icons.lock_outline_rounded, size: 18, color: ScanColors.muted),
            ),
          ),
          const SizedBox(height: 12),
          PrimaryButton(
            label: 'افحص الموقع',
            icon: Icons.search_rounded,
            loading: _busy,
            onPressed: _busy ? null : _scan,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: DeepConfig.fallback.ownerTargets
                .map((t) => PillButton(
                      label: Uri.parse(t).host,
                      onTap: _busy
                          ? () {}
                          : () {
                              setState(() {
                                _url.text = t;
                                _error = null;
                              });
                            },
                    ))
                .toList(),
          ),
        ],
      ),
    );
  }

  Widget _errorCard(String message) {
    return Panel(
      color: ScanColors.crit.withValues(alpha: 0.10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline_rounded, color: ScanColors.crit, size: 19),
          const SizedBox(width: 8),
          Expanded(child: Text(message, style: cairo(size: 13, color: ScanColors.text))),
        ],
      ),
    );
  }

  Widget _emptyHistory() {
    return Panel(
      color: ScanColors.card2,
      child: Row(
        children: [
          const Icon(Icons.history_rounded, size: 18, color: ScanColors.muted),
          const SizedBox(width: 8),
          Expanded(
            child: Text('سجل الفحوصات فاضي. أول فحص بتعمله هيتحفظ هنا على الجهاز بس.',
                style: cairo(size: 12.5, color: ScanColors.muted)),
          ),
        ],
      ),
    );
  }

  Widget _historyTile(ScanReport r) {
    final host = r.host ?? Uri.tryParse(r.target)?.host ?? r.target;
    final color = r.failed ? ScanColors.crit : gradeColor(r.grade);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => ResultScreen(report: r)),
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: ScanColors.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: ScanColors.line),
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: color.withValues(alpha: 0.55), width: 2),
                  color: color.withValues(alpha: 0.08),
                ),
                child: r.failed
                    ? Icon(Icons.block_rounded, size: 18, color: color)
                    : Text('${r.score}',
                        style: cairo(size: 14, weight: FontWeight.w800, color: color, height: 1.1)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(host,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textDirection: TextDirection.ltr,
                        style: cairo(size: 13.5, weight: FontWeight.w700, height: 1.5)),
                    const SizedBox(height: 2),
                    Text(
                      r.failed ? (r.title ?? 'مقدرتش أفحصه') : '${r.grade ?? ''} · ${timeAgo(r.scannedAt)}',
                      style: cairo(size: 11.5, color: ScanColors.muted, height: 1.4),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_left_rounded, color: ScanColors.muted, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
