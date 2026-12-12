import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

class ResultScreen extends StatelessWidget {
  const ResultScreen({super.key, required this.report});

  final ScanReport report;

  static const _order = ['critical', 'high', 'medium', 'low'];

  @override
  Widget build(BuildContext context) {
    final host = report.host ?? Uri.tryParse(report.target)?.host ?? report.target;
    return Scaffold(
      appBar: AppBar(
        title: Text(host, style: cairo(size: 16, weight: FontWeight.w700), textDirection: TextDirection.ltr),
        actions: [
          IconButton(
            tooltip: 'مشاركة التقرير',
            onPressed: () => _share(context),
            icon: const Icon(Icons.ios_share_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: report.failed ? _failure(context) : _report(context),
      ),
    );
  }

  Future<void> _share(BuildContext context) async {
    final text = report.toMarkdown();
    try {
      final dir = await getTemporaryDirectory();
      final safeHost = (report.host ?? 'report').replaceAll(RegExp(r'[^a-zA-Z0-9.-]'), '_');
      final stamp = DateTime.now().toIso8601String().replaceAll(':', '-').split('.').first;
      final file = File('${dir.path}/shokr-scan-$safeHost-$stamp.md');
      await file.writeAsString(text);
      await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path, mimeType: 'text/markdown')],
        text: 'تقرير Shokr Scan — ${report.target}',
      ));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('مقدرتش أشارك الملف: $e')));
    }
  }

  List<Widget> _failure(BuildContext context) {
    return [
      const SizedBox(height: 12),
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: ScanColors.crit.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(Icons.cloud_off_rounded, color: ScanColors.crit, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(report.title ?? 'الفحص متمّش',
                      style: cairo(size: 17, weight: FontWeight.w700)),
                ),
              ],
            ),
            if ((report.detail ?? '').isNotEmpty)
              LabeledText(label: 'اللي حصل', text: report.detail!, icon: Icons.info_outline_rounded),
            if ((report.meaning ?? '').isNotEmpty)
              LabeledText(
                  label: 'يعني إيه',
                  text: report.meaning!,
                  color: ScanColors.accent,
                  icon: Icons.lightbulb_outline_rounded),
            LabeledText(
              label: 'اللينك',
              text: report.target,
              icon: Icons.link_rounded,
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Panel(
        color: ScanColors.card2,
        child: Text(
          'مفيش درجة ولا ملاحظات هنا، لأن مفيش صفحة حقيقية رجعت من الموقع تتقاس. '
          'الأداة مبتخترعش نتيجة لما الصفحة مش موجودة.',
          style: cairo(size: 13, color: ScanColors.muted),
        ),
      ),
    ];
  }

  List<Widget> _report(BuildContext context) {
    final bySeverity = <String, List<Finding>>{};
    for (final f in report.findings) {
      final key = _order.contains(f.severity) ? f.severity : 'low';
      bySeverity.putIfAbsent(key, () => []).add(f);
    }
    final widgets = <Widget>[
      const SizedBox(height: 6),
      Center(child: ScoreRing(score: report.score, grade: report.grade)),
      const SizedBox(height: 14),
      if ((report.summary ?? '').isNotEmpty)
        Text(report.summary!,
            textAlign: TextAlign.center, style: cairo(size: 14, color: ScanColors.text, height: 1.75)),
      const SizedBox(height: 14),
      Panel(
        color: ScanColors.card2,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          children: [
            _row('اللينك اللي اتفحص', report.target, ltr: true),
            if (report.finalUrl != null && report.finalUrl != report.target)
              _row('وصل لـ', report.finalUrl!, ltr: true),
            if (report.httpStatus != null) _row('رد السيرفر', 'HTTP ${report.httpStatus}'),
            if (report.redirects.isNotEmpty) _row('تحويلات', report.redirects.join('  ·  '), ltr: true),
            if (report.scannedAt != null) _row('وقت الفحص', formatDate(report.scannedAt)),
            if (report.tookMs > 0) _row('أخد', '${(report.tookMs / 1000).toStringAsFixed(1)} ثانية'),
          ],
        ),
      ),
    ];

    if (report.partial && (report.partialNote ?? '').isNotEmpty) {
      widgets.add(const SizedBox(height: 12));
      widgets.add(Panel(
        color: ScanColors.med.withValues(alpha: 0.10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Icon(Icons.report_gmailerrorred_rounded, size: 18, color: ScanColors.med),
              const SizedBox(width: 6),
              Text('تقييم جزئي', style: cairo(size: 13.5, weight: FontWeight.w700, color: ScanColors.med)),
            ]),
            const SizedBox(height: 6),
            Text(report.partialNote!, style: cairo(size: 12.8, color: ScanColors.text)),
          ],
        ),
      ));
    }

    for (final sev in _order) {
      final items = bySeverity[sev];
      if (items == null || items.isEmpty) continue;
      widgets.add(const SizedBox(height: 18));
      widgets.add(SectionTitle(
        text: '${severityLabel(sev)} · ${items.length}',
        color: severityColor(sev),
      ));
      for (final f in items) {
        widgets.add(_findingCard(f));
        widgets.add(const SizedBox(height: 10));
      }
    }

    if (report.findings.isEmpty) {
      widgets.add(const SizedBox(height: 16));
      widgets.add(Panel(
        color: ScanColors.ok.withValues(alpha: 0.10),
        child: Row(children: [
          const Icon(Icons.verified_rounded, color: ScanColors.ok, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text('مفيش أي مشكلة في الحاجات اللي الأداة تقدر تشوفها من برّه.',
                style: cairo(size: 13.5, color: ScanColors.text)),
          ),
        ]),
      ));
    }

    if (report.passed.isNotEmpty) {
      widgets.add(const SizedBox(height: 18));
      widgets.add(_expander(
        title: 'اللي عدّى · ${report.passed.length}',
        color: ScanColors.ok,
        icon: Icons.check_circle_outline_rounded,
        children: report.passed
            .map((p) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.label, style: cairo(size: 13, weight: FontWeight.w700)),
                      Text(p.observed, style: cairo(size: 12.5, color: ScanColors.muted)),
                    ],
                  ),
                ))
            .toList(),
      ));
    }

    if (report.notChecked.isNotEmpty) {
      widgets.add(const SizedBox(height: 14));
      widgets.add(_expander(
        title: 'مش متفحص · ${report.notChecked.length}',
        color: ScanColors.muted,
        icon: Icons.help_outline_rounded,
        initiallyExpanded: true,
        children: report.notChecked
            .map((n) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 6, left: 8),
                        child: Icon(Icons.circle, size: 5, color: ScanColors.muted),
                      ),
                      Expanded(child: Text(n, style: cairo(size: 12.5, color: ScanColors.muted))),
                    ],
                  ),
                ))
            .toList(),
      ));
    }

    if ((report.limits ?? '').isNotEmpty) {
      widgets.add(const SizedBox(height: 18));
      widgets.add(Text(report.limits!, style: cairo(size: 11.5, color: ScanColors.muted, height: 1.8)));
    }
    return widgets;
  }

  Widget _row(String label, String value, {bool ltr = false}) {
    final left = ltr || !hasArabic(value);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 106,
            child: Text(label, style: cairo(size: 12, color: ScanColors.muted, height: 1.6)),
          ),
          Expanded(
            child: Text(
              value,
              textDirection: left ? TextDirection.ltr : null,
              textAlign: left ? TextAlign.left : TextAlign.right,
              style: cairo(size: 12.5, color: ScanColors.text, height: 1.6),
            ),
          ),
        ],
      ),
    );
  }

  Widget _findingCard(Finding f) {
    final color = severityColor(f.severity);
    return Material(
      color: ScanColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: ScanColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: ThemeData.dark().copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          iconColor: ScanColors.muted,
          collapsedIconColor: ScanColors.muted,
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          leading: Container(
            width: 4,
            height: 34,
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
          ),
          title: Row(
            children: [
              Expanded(child: Text(f.label, style: cairo(size: 13.8, weight: FontWeight.w700))),
              SeverityPill(severity: f.severity),
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(f.observed,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: cairo(size: 12, color: ScanColors.muted)),
          ),
          children: [
            LabeledText(label: 'اللي اتشاف', text: f.observed, icon: Icons.visibility_outlined),
            LabeledText(label: 'ليه مهم', text: f.why, icon: Icons.warning_amber_rounded),
            LabeledText(
                label: 'الإصلاح', text: f.fix, color: ScanColors.accent, icon: Icons.build_outlined),
          ],
        ),
      ),
    );
  }

  Widget _expander({
    required String title,
    required Color color,
    required IconData icon,
    required List<Widget> children,
    bool initiallyExpanded = false,
  }) {
    return Material(
      color: ScanColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: ScanColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: ThemeData.dark().copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          tilePadding: const EdgeInsets.symmetric(horizontal: 14),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          iconColor: ScanColors.muted,
          collapsedIconColor: ScanColors.muted,
          leading: Icon(icon, size: 18, color: color),
          title: Text(title, style: cairo(size: 13.5, weight: FontWeight.w700, color: color)),
          children: children,
        ),
      ),
    );
  }
}
