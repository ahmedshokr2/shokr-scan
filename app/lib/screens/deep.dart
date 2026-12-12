import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../models.dart';
import '../storage.dart';
import '../theme.dart';
import '../widgets.dart';

enum _Phase { idle, starting, running, done, failed }

class DeepScreen extends StatefulWidget {
  const DeepScreen({super.key, required this.api, required this.store, this.initialUrl = ''});

  final Api api;
  final Store store;
  final String initialUrl;

  @override
  State<DeepScreen> createState() => _DeepScreenState();
}

class _DeepScreenState extends State<DeepScreen> {
  final _url = TextEditingController();
  final _code = TextEditingController();
  final _sqlmap = TextEditingController();

  DeepConfig _config = DeepConfig.fallback;
  bool _declared = false;
  bool _active = false;
  bool _showCode = false;
  bool _busy = false;
  String? _error;
  _Phase _phase = _Phase.idle;
  DeepStart? _start;
  DeepStatus? _status;
  Timer? _poll;
  Timer? _tick;
  DateTime? _beganAt;
  int _seconds = 0;

  @override
  void initState() {
    super.initState();
    _url.text = widget.initialUrl;
    _boot();
  }

  Future<void> _boot() async {
    final settings = await widget.store.settings();
    if (!mounted) return;
    setState(() {
      final code = settings['deepCode'];
      if (code is String) _code.text = code;
    });
    try {
      final config = await widget.api.deepConfig();
      if (!mounted) return;
      setState(() {
        _config = config;
        if (_isOwner(_url.text)) _active = true;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    }
  }

  bool _isOwner(String url) {
    final value = url.trim().replaceAll(RegExp(r'/+$'), '');
    if (value.isEmpty) return false;
    final normalized = value.startsWith('http') ? value : 'https://$value';
    return _config.ownerTargets.any((t) => t.replaceAll(RegExp(r'/+$'), '') == normalized);
  }

  @override
  void dispose() {
    _poll?.cancel();
    _tick?.cancel();
    _url.dispose();
    _code.dispose();
    _sqlmap.dispose();
    super.dispose();
  }

  void _startTicking() {
    _beganAt = DateTime.now();
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _seconds = DateTime.now().difference(_beganAt!).inSeconds);
    });
  }

  void _stopTimers() {
    _poll?.cancel();
    _tick?.cancel();
  }

  Future<void> _begin() async {
    final url = _url.text.trim();
    if (url.isEmpty) {
      setState(() => _error = 'اكتب لينك الموقع.');
      return;
    }
    if (_code.text.trim().isEmpty) {
      setState(() => _error = 'اكتب كود الفحص العميق.');
      return;
    }
    if (!_declared) {
      setState(() => _error = 'لازم تأكد الإقرار الأول.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
      _phase = _Phase.starting;
      _status = null;
    });
    try {
      final urls = _active
          ? _sqlmap.text
              .split(RegExp(r'[\n,]+'))
              .map((s) => s.trim())
              .where((s) => s.isNotEmpty)
              .toList()
          : <String>[];
      final started = await widget.api.startDeep(
        url: url,
        code: _code.text.trim(),
        mode: _active ? 'active' : 'passive',
        sqlmapUrls: urls,
      );
      await widget.store.saveSettings({'deepCode': _code.text.trim()});
      if (!mounted) return;
      setState(() {
        _busy = false;
        _start = started;
        _phase = _Phase.running;
        _seconds = 0;
      });
      _startTicking();
      _pollStatus();
      _poll = Timer.periodic(const Duration(seconds: 6), (_) => _pollStatus());
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _phase = _Phase.idle;
        _error = e.status == 429 ? '${e.message}\nجرّب تاني بعد شوية.' : e.message;
      });
    }
  }

  Future<void> _pollStatus() async {
    final started = _start;
    if (started == null) return;
    try {
      final status = await widget.api.deepStatus(target: started.target, since: started.since);
      if (!mounted) return;
      setState(() {
        _status = status;
        if (status.state == 'done') {
          _phase = _Phase.done;
        } else if (status.state == 'failed' || status.state == 'missing' || status.state == 'error') {
          _phase = _Phase.failed;
        } else {
          _phase = _Phase.running;
        }
      });
      if (status.finished) _stopTimers();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    }
  }

  Future<void> _openRun() async {
    final url = _status?.runUrl;
    if (url == null) return;
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      await Clipboard.setData(ClipboardData(text: url));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اللينك اتنسخ.')));
    }
  }

  void _reset() {
    _stopTimers();
    setState(() {
      _phase = _Phase.idle;
      _status = null;
      _start = null;
      _error = null;
      _seconds = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('فحص عميق', style: cairo(size: 17, weight: FontWeight.w700)),
        actions: [
          if (_phase != _Phase.idle && _phase != _Phase.starting)
            TextButton(
              onPressed: _reset,
              child: Text('فحص جديد', style: cairo(size: 12.5, color: ScanColors.muted)),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 36),
        children: [
          Text(
            'فحص أعمق من الفحص السريع: Nuclei بقوالبه الآمنة، Nikto، وZAP. '
            'الفحص النشط (XSS وSQLi) بيشتغل على مواقعك اللي في القائمة أو بعد تأكيد ملكية الموقع.',
            style: cairo(size: 12.5, color: ScanColors.muted, height: 1.85),
          ),
          const SizedBox(height: 14),
          if (_phase == _Phase.idle || _phase == _Phase.starting) _form() else _progress(),
        ],
      ),
    );
  }

  Widget _form() {
    final owner = _isOwner(_url.text);
    return Column(
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('لينك الموقع', style: cairo(size: 12.5, color: ScanColors.muted, height: 1.4)),
              const SizedBox(height: 8),
              TextField(
                controller: _url,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.left,
                keyboardType: TextInputType.url,
                autocorrect: false,
                enableSuggestions: false,
                onChanged: (_) => setState(() => _active = _isOwner(_url.text)),
                style: cairo(size: 15, height: 1.3),
                decoration: const InputDecoration(hintText: 'https://example.com'),
              ),
              const SizedBox(height: 14),
              Text('كود الفحص العميق', style: cairo(size: 12.5, color: ScanColors.muted, height: 1.4)),
              const SizedBox(height: 8),
              TextField(
                controller: _code,
                obscureText: !_showCode,
                textDirection: TextDirection.ltr,
                style: cairo(size: 15, height: 1.3),
                decoration: InputDecoration(
                  hintText: 'الكود الخاص بيك',
                  suffixIcon: IconButton(
                    icon: Icon(_showCode ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                        size: 19, color: ScanColors.muted),
                    onPressed: () => setState(() => _showCode = !_showCode),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text('الكود بيتحفظ على جهازك بس، ومش بيتبعت لأي حد.',
                  style: cairo(size: 11, color: ScanColors.muted)),
              const SizedBox(height: 14),
              Row(
                children: [
                  Text('نوع الفحص', style: cairo(size: 12.5, color: ScanColors.muted, height: 1.4)),
                  if (owner) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                      decoration: BoxDecoration(
                        color: ScanColors.accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text('موقعك',
                          style: cairo(
                              size: 10.5,
                              color: ScanColors.accent,
                              weight: FontWeight.w700,
                              height: 1.5)),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _modeTile(
                      title: 'عادي',
                      subtitle: 'غير هجومي',
                      selected: !_active,
                      onTap: () => setState(() => _active = false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _modeTile(
                      title: 'نشط',
                      subtitle: 'XSS · SQLi',
                      selected: _active,
                      onTap: () => setState(() => _active = true),
                    ),
                  ),
                ],
              ),
              if (_active && !owner) ...[
                const SizedBox(height: 8),
                Text(
                  'الفحص النشط على موقع مش في قائمتك محتاج تأكيد ملكية (DNS TXT أو /.well-known/shokrscan.txt) من الموقع نفسه. '
                  'مواقعك الأربعة مش محتاجة أي خطوة.',
                  style: cairo(size: 11, color: ScanColors.med, height: 1.8),
                ),
              ],
              if (_active) ...[
                const SizedBox(height: 12),
                Text('لينكات فيها باراميترز للـ sqlmap (اختياري)',
                    style: cairo(size: 12.5, color: ScanColors.muted, height: 1.4)),
                const SizedBox(height: 8),
                TextField(
                  controller: _sqlmap,
                  maxLines: 3,
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.left,
                  style: cairo(size: 13, height: 1.5),
                  decoration: const InputDecoration(
                    hintText: 'https://example.com/item?id=1',
                    hintStyle: TextStyle(fontSize: 12),
                  ),
                ),
                const SizedBox(height: 6),
                Text('سطر لكل لينك، وكلهم لازم يكونوا على نفس الموقع. من غيرهم الـ sqlmap بيتخطى.',
                    style: cairo(size: 11, color: ScanColors.muted)),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Panel(
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 26,
                    height: 26,
                    child: Checkbox(
                      value: _declared,
                      onChanged: (v) => setState(() => _declared = v ?? false),
                      activeColor: ScanColors.accent,
                      checkColor: const Color(0xFF04231B),
                      side: const BorderSide(color: ScanColors.line),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(_config.declaration,
                        style: cairo(size: 12.8, color: ScanColors.text, height: 1.8)),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(Icons.speed_rounded, size: 14, color: ScanColors.muted),
                  const SizedBox(width: 5),
                  Text('الحد ${_config.maxPerHour} فحوصات في الساعة، وواحد في نفس الوقت.',
                      style: cairo(size: 11, color: ScanColors.muted)),
                ],
              ),
            ],
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Panel(
            color: ScanColors.crit.withValues(alpha: 0.10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.error_outline_rounded, color: ScanColors.crit, size: 19),
                const SizedBox(width: 8),
                Expanded(child: Text(_error!, style: cairo(size: 13))),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        PrimaryButton(
          label: _phase == _Phase.starting ? 'بيبدأ…' : 'ابدأ الفحص العميق',
          icon: Icons.play_arrow_rounded,
          loading: _busy,
          onPressed: (_declared && !_busy) ? _begin : null,
        ),
      ],
    );
  }

  Widget _modeTile({
    required String title,
    required String subtitle,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? ScanColors.accent.withValues(alpha: 0.12) : ScanColors.card2,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: selected ? ScanColors.accent.withValues(alpha: 0.55) : ScanColors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: cairo(
                    size: 13.5,
                    weight: FontWeight.w700,
                    color: selected ? ScanColors.accent : ScanColors.text,
                    height: 1.4)),
            Text(subtitle,
                textDirection: TextDirection.ltr,
                style: cairo(size: 11, color: ScanColors.muted, height: 1.4)),
          ],
        ),
      ),
    );
  }

  Widget _progress() {
    final status = _status;
    final state = status?.state ?? 'queued';
    final runUrl = status?.runUrl;
    final active = (_start?.mode ?? 'passive') == 'active';

    final (label, color) = switch (state) {
      'done' => ('خلص الفحص', ScanColors.ok),
      'failed' => ('التشغيل فشل', ScanColors.crit),
      'missing' => ('النتيجة لسه مش متسجلة', ScanColors.med),
      'error' => ('مشكلة في السؤال', ScanColors.crit),
      'in_progress' => ('بيشتغل دلوقتي', ScanColors.accent2),
      _ => ('في طابور GitHub', ScanColors.accent2),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (_phase == _Phase.running)
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2.2, color: color),
                    )
                  else
                    Icon(
                        _phase == _Phase.done
                            ? Icons.check_circle_rounded
                            : Icons.error_rounded,
                        size: 19,
                        color: color),
                  const SizedBox(width: 9),
                  Text(label, style: cairo(size: 14.5, weight: FontWeight.w700, color: color)),
                  const Spacer(),
                  if (_phase == _Phase.running)
                    Text(_clock(_seconds), style: cairo(size: 12.5, color: ScanColors.muted)),
                ],
              ),
              const SizedBox(height: 10),
              Text(_start?.target ?? '',
                  textDirection: TextDirection.ltr,
                  style: cairo(size: 12.5, color: ScanColors.text)),
              const SizedBox(height: 4),
              Text(active ? 'فحص نشط · مصرّح به' : 'فحص عادي · غير هجومي',
                  style: cairo(size: 11.5, color: ScanColors.muted)),
              if (status?.message != null && status!.message!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(status.message!, style: cairo(size: 12.5, color: ScanColors.text)),
              ],
              if (runUrl != null) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(runUrl,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textDirection: TextDirection.ltr,
                          style: cairo(size: 11, color: ScanColors.accent2)),
                    ),
                    TextButton.icon(
                      onPressed: _openRun,
                      icon: const Icon(Icons.open_in_new_rounded, size: 15, color: ScanColors.accent2),
                      label: Text('التشغيل على GitHub',
                          style: cairo(size: 11.5, color: ScanColors.accent2)),
                    ),
                  ],
                ),
              ],
              if (_phase == _Phase.running) ...[
                const SizedBox(height: 4),
                Text('الفحص بياخد من ٥ لـ ١٢ دقيقة عادةً. سيب الشاشة مفتوحة، والنتيجة هتظهر لوحدها.',
                    style: cairo(size: 11, color: ScanColors.muted, height: 1.7)),
              ],
            ],
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, style: cairo(size: 12, color: ScanColors.crit)),
        ],
        if (_phase == _Phase.done && status?.result != null) ...[
          const SizedBox(height: 16),
          _resultBody(status!.result!),
        ],
      ],
    );
  }

  String _shorten(String value) {
    final clean = value.replaceAll(RegExp(r'\s+'), ' ').trim();
    return clean.length <= 240 ? clean : '${clean.substring(0, 240)}…';
  }

  String _clock(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  Widget _resultBody(DeepResult result) {
    final widgets = <Widget>[];
    if (result.active) {
      widgets.add(Panel(
        color: ScanColors.med.withValues(alpha: 0.10),
        child: Text(
          'ده فحص نشط مصرّح به على ${result.target}، اتسجل بتاريخه وتصريحه في التشغيل.',
          style: cairo(size: 12, color: ScanColors.med, height: 1.8),
        ),
      ));
      widgets.add(const SizedBox(height: 12));
    }

    if (result.total == 0) {
      widgets.add(Panel(
        color: ScanColors.ok.withValues(alpha: 0.10),
        child: Row(
          children: [
            const Icon(Icons.verified_rounded, color: ScanColors.ok, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text('مفيش أي نتيجة من الأدوات التلاتة. الفحص اشتغل ومفيش حاجة ظهرت.',
                  style: cairo(size: 13)),
            ),
          ],
        ),
      ));
    }

    if (result.nuclei.isNotEmpty) {
      widgets.add(SectionTitle(text: 'Nuclei · ${result.nuclei.length}'));
      for (final f in result.nuclei) {
        widgets.add(Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _deepCard(
            title: f.name,
            severity: f.severity,
            lines: [
              if ((f.url ?? '').isNotEmpty) ('اللينك', f.url!),
              if ((f.desc ?? '').isNotEmpty) ('الوصف', f.desc!),
              if ((f.id ?? '').isNotEmpty) ('المعرّف', f.id!),
              if ((f.matcher ?? '').isNotEmpty) ('المطابقة', f.matcher!),
            ],
          ),
        ));
      }
    }

    if (result.zap.isNotEmpty || result.zapOther.isNotEmpty) {
      widgets.add(SectionTitle(text: 'ZAP · ${result.zap.length + result.zapOther.length}'));
      for (final z in [...result.zap, ...result.zapOther]) {
        widgets.add(Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _deepCard(
            title: z.name,
            severity: z.risk,
            lines: [
              if ((z.desc ?? '').isNotEmpty) ('الوصف', z.desc!),
              if (z.uris.isNotEmpty) ('أمثلة', z.uris.join('\n')),
            ],
          ),
        ));
      }
    }

    if (result.nikto.isNotEmpty) {
      widgets.add(SectionTitle(text: 'Nikto · ${result.nikto.length}'));
      widgets.add(Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: result.nikto
              .map((line) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text('• $line', style: cairo(size: 12.5, color: ScanColors.text, height: 1.7)),
                  ))
              .toList(),
        ),
      ));
      widgets.add(const SizedBox(height: 12));
    }

    if (result.sqlmap.isNotEmpty) {
      widgets.add(SectionTitle(text: 'sqlmap · ${result.sqlmap.length}', color: ScanColors.crit));
      widgets.add(Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: result.sqlmap
              .map((line) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(line,
                        textDirection: TextDirection.ltr,
                        textAlign: TextAlign.left,
                        style: cairo(size: 12, color: ScanColors.text)),
                  ))
              .toList(),
        ),
      ));
      widgets.add(const SizedBox(height: 12));
    }

    if (result.notes.isNotEmpty) {
      widgets.add(SectionTitle(text: 'ملاحظات الأدوات'));
      widgets.add(Panel(
        color: ScanColors.card2,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: result.notes.entries
              .map((e) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text('${e.key}: ${e.value}', style: cairo(size: 12, color: ScanColors.muted)),
                  ))
              .toList(),
        ),
      ));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: widgets);
  }

  Widget _deepCard({
    required String title,
    required String severity,
    required List<(String, String)> lines,
  }) {
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text(title, style: cairo(size: 13.5, weight: FontWeight.w700))),
              SeverityPill(severity: severity),
            ],
          ),
          ...lines.map((entry) => LabeledText(
                label: entry.$1,
                text: _shorten(entry.$2),
                color: entry.$1 == 'الوصف' ? ScanColors.muted : null,
              )),
        ],
      ),
    );
  }
}
