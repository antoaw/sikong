import 'dart:math' as math;
import 'package:flutter/material.dart';

class DonutSlice {
  final String id;
  final String label;
  final double value;
  final Color color;
  final String valueText;

  const DonutSlice({
    required this.id,
    required this.label,
    required this.value,
    required this.color,
    required this.valueText,
  });
}

/// Diagram lingkaran (Donut Chart) ringan berbasis CustomPainter dengan dukungan
/// ketuk pada irisan diagram maupun baris legenda, serta kondisi kosong ramah.
class DonutChartWidget extends StatelessWidget {
  final List<DonutSlice> slices;
  final String centerTitle;
  final String centerSubtitle;
  final double size;
  final double strokeWidth;
  final ValueChanged<DonutSlice>? onSliceTap;
  final String emptyMessage;
  final bool compact;

  const DonutChartWidget({
    super.key,
    required this.slices,
    required this.centerTitle,
    required this.centerSubtitle,
    this.size = 164,
    this.strokeWidth = 24,
    this.onSliceTap,
    this.emptyMessage = 'Belum ada data.',
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final activeSlices = slices.where((s) => s.value > 0).toList();
    final total = activeSlices.fold<double>(0, (sum, s) => sum + s.value);

    if (total <= 0) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.donut_large_outlined,
              size: compact ? 44 : 58,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 8),
            Text(
              emptyMessage,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: Colors.black54),
            ),
          ],
        ),
      );
    }

    final donut = GestureDetector(
      onTapUp: onSliceTap == null
          ? null
          : (details) {
              final center = Offset(size / 2, size / 2);
              final delta = details.localPosition - center;
              final dist = delta.distance;
              final outerR = size / 2;
              final innerR = outerR - strokeWidth - 10;
              if (dist < innerR || dist > outerR + 6) return;
              // Sudut mulai dari jam 12 (-pi/2) searah jarum jam
              var angle = math.atan2(delta.dy, delta.dx) + math.pi / 2;
              if (angle < 0) angle += 2 * math.pi;

              var acc = 0.0;
              for (final s in activeSlices) {
                final sweep = (s.value / total) * 2 * math.pi;
                if (angle >= acc && angle <= acc + sweep) {
                  onSliceTap!(s);
                  return;
                }
                acc += sweep;
              }
            },
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: Size(size, size),
              painter: _DonutPainter(
                slices: activeSlices,
                total: total,
                strokeWidth: strokeWidth,
              ),
            ),
            Padding(
              padding: EdgeInsets.all(strokeWidth + 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      centerTitle,
                      style: TextStyle(
                        fontSize: compact ? 18 : 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.green.shade900,
                      ),
                    ),
                  ),
                  if (centerSubtitle.isNotEmpty)
                    Text(
                      centerSubtitle,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: compact ? 10.5 : 12,
                        color: Colors.black54,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    final legend = Column(
      mainAxisSize: MainAxisSize.min,
      children: slices.map((s) {
        final pct = total > 0 ? ((s.value / total) * 100).round() : 0;
        return InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onSliceTap == null ? null : () => onSliceTap!(s),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
              child: Row(
                children: [
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: s.color,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      s.label,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${s.valueText} ($pct%)',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (onSliceTap != null)
                    const Icon(Icons.chevron_right, size: 18, color: Colors.grey),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );

    if (compact) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          donut,
          const SizedBox(width: 12),
          Expanded(child: legend),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Center(child: donut),
        const SizedBox(height: 12),
        legend,
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<DonutSlice> slices;
  final double total;
  final double strokeWidth;

  const _DonutPainter({
    required this.slices,
    required this.total,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: (size.shortestSide - strokeWidth) / 2,
    );
    var startAngle = -math.pi / 2;
    for (final slice in slices) {
      final sweep = (slice.value / total) * 2 * math.pi;
      final paint = Paint()
        ..color = slice.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(rect, startAngle, sweep, false, paint);
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) =>
      oldDelegate.total != total || oldDelegate.slices != slices;
}
