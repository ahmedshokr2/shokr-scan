import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

/// دايرة الدرجة: قوس بيتلوّن حسب التقدير.
class ScoreRing extends StatelessWidget {
  const ScoreRing({super.key, required this.score, required this.grade, this.size = 132});

  final int score;
  final String? grade;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = gradeColor(grade);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size(size, size),
            painter: _RingPainter(score: score, color: color),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$score',
                  style: cairo(size: 34, weight: FontWeight.w800, color: ScanColors.text, height: 1.1)),
              Text('من 100',
                  style: cairo(size: 11.5, color: ScanColors.muted, height: 1.4)),
              if (grade != null)
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: color.withValues(alpha: 0.45)),
                  ),
                  child: Text(grade!, style: cairo(size: 12, weight: FontWeight.w700, color: color, height: 1.3)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.score, required this.color});

  final int score;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.075;
    final rect = Offset(stroke / 2, stroke / 2) & Size(size.width - stroke, size.height - stroke);
    final bg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = ScanColors.line;
    canvas.drawArc(rect, 0, math.pi * 2, false, bg);

    final value = score.clamp(0, 100) / 100.0;
    final fg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: math.pi * 1.5,
        colors: [color.withValues(alpha: 0.55), color],
      ).createShader(rect);
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * value, false, fg);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.score != score || old.color != color;
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.color});

  final Widget child;
  final EdgeInsets padding;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? ScanColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ScanColors.line),
      ),
      child: child,
    );
  }
}

class SeverityPill extends StatelessWidget {
  const SeverityPill({super.key, required this.severity});

  final String severity;

  @override
  Widget build(BuildContext context) {
    final color = severityColor(severity);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(severityLabel(severity), style: cairo(size: 11, weight: FontWeight.w700, color: color, height: 1.4)),
    );
  }
}

/// بلوك «اللي اتشاف / ليه مهم / الإصلاح».
class LabeledText extends StatelessWidget {
  const LabeledText({super.key, required this.label, required this.text, this.color, this.icon});

  final String label;
  final String text;
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    if (text.trim().isEmpty) return const SizedBox.shrink();
    final ltr = !hasArabic(text);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 14, color: color ?? ScanColors.muted),
                const SizedBox(width: 6),
              ],
              Text(label,
                  style: cairo(
                      size: 12, weight: FontWeight.w700, color: color ?? ScanColors.muted, height: 1.4)),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            text,
            textDirection: ltr ? TextDirection.ltr : null,
            textAlign: ltr ? TextAlign.left : TextAlign.right,
            style: cairo(size: 13.5, color: ScanColors.text, height: 1.75),
          ),
        ],
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle({super.key, required this.text, this.trailing, this.color});

  final String text;
  final Widget? trailing;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, top: 4),
      child: Row(
        children: [
          Text(text, style: cairo(size: 15, weight: FontWeight.w700, color: color ?? ScanColors.text)),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    );
  }
}

class PillButton extends StatelessWidget {
  const PillButton({super.key, required this.label, required this.onTap, this.selected = false});

  final String label;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? ScanColors.accent.withValues(alpha: 0.16) : ScanColors.card2,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? ScanColors.accent.withValues(alpha: 0.5) : ScanColors.line),
          ),
          child: Text(label,
              style: cairo(
                  size: 12.5,
                  color: selected ? ScanColors.accent : ScanColors.muted,
                  weight: FontWeight.w600,
                  height: 1.4)),
        ),
      ),
    );
  }
}

/// زر عريض أخضر للتأكيد.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: enabled
              ? const LinearGradient(colors: [ScanColors.accent, Color(0xFF3EE0B6)])
              : null,
          color: enabled ? null : ScanColors.line,
          borderRadius: BorderRadius.circular(12),
        ),
        child: TextButton(
          onPressed: enabled ? onPressed : null,
          style: TextButton.styleFrom(
            foregroundColor: const Color(0xFF04231B),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: loading
              ? const SizedBox(
                  width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: Color(0xFF04231B)))
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 19, color: const Color(0xFF04231B)),
                      const SizedBox(width: 8),
                    ],
                    Text(label,
                        style: cairo(size: 16, weight: FontWeight.w700, color: const Color(0xFF04231B), height: 1.2)),
                  ],
                ),
        ),
      ),
    );
  }
}

class GhostButton extends StatelessWidget {
  const GhostButton({super.key, required this.label, required this.onPressed, this.icon});

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: icon == null ? const SizedBox.shrink() : Icon(icon, size: 18, color: ScanColors.text),
        label: Text(label, style: cairo(size: 14.5, weight: FontWeight.w600)),
        style: OutlinedButton.styleFrom(
          foregroundColor: ScanColors.text,
          side: const BorderSide(color: ScanColors.line),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }
}

String timeAgo(DateTime? when) {
  if (when == null) return '';
  final diff = DateTime.now().difference(when);
  if (diff.inMinutes < 1) return 'الآن';
  if (diff.inMinutes < 60) return 'من ${diff.inMinutes} دقيقة';
  if (diff.inHours < 24) return 'من ${diff.inHours} ساعة';
  if (diff.inDays < 30) return 'من ${diff.inDays} يوم';
  final months = (diff.inDays / 30).floor();
  return months <= 1 ? 'من شهر' : 'من $months شهور';
}

String formatDate(DateTime? when) {
  if (when == null) return '';
  final local = when.toLocal();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)} ${two(local.hour)}:${two(local.minute)}';
}
