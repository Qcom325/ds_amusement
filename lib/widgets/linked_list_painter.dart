import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/level_step.dart';

/// 链表可视化画笔：把结点和 next 箭头全部画在画布上。
///
/// 为什么改用 CustomPainter（而不是之前的 Row + 一堆 Widget）？
/// 因为箭头要"从无到有地生长"，这需要按动画进度逐帧画一段线段，
/// CustomPaint 的 paint() 每帧都会被调用，正好适合这种逐帧绘制。
///
/// [progress] 取 0~1，由 AnimationController 驱动；
/// [stepPosition] 是当前第几步（0 开始），用来决定哪几条箭头要做动画。
class LinkedListPainter extends CustomPainter {
  const LinkedListPainter({
    required this.step,
    required this.progress,
    required this.stepPosition,
  });

  final LevelStep step;
  final double progress;
  final int stepPosition;

  // 画布尺寸常量（逻辑像素）
  static const double nodeW = 52;
  static const double nodeH = 52;
  static const double gap = 42;
  static const double firstX = 54;
  static const double centerY = 46;
  static const double canvasH = 92;

  /// 第 i 个结点左上角的 x 坐标。
  double nodeX(int i) => firstX + i * (nodeW + gap);

  @override
  void paint(Canvas canvas, Size size) {
    final nodes = _buildDisplayNodes();
    final n = nodes.length;

    // ① 先画箭头（在结点下面，避免压住结点）
    for (var i = 0; i < n - 1; i++) {
      final from = nodes[i];
      final to = nodes[i + 1];
      final animated = _shouldAnimateArrow(i);
      final t = animated ? Curves.easeOut.transform(progress.clamp(0.0, 1.0)) : 1.0;
      final start = Offset(nodeX(i) + nodeW + 2, centerY);
      final end = Offset(nodeX(i + 1) - 4, centerY);
      _drawArrow(
        canvas,
        start,
        Offset.lerp(start, end, t)!,
        Paint()
          ..color = (from.highlight || to.pending)
              ? const Color(0xFF4A90D9)
              : const Color(0xFF8C8172)
          ..strokeWidth = (from.highlight || to.pending) ? 2.5 : 2,
      );
    }

    // ② head 头指针箭头：头插那一步会滑向新结点
    final headAnimated = step.headPointsToNew && stepPosition >= 2;
    final ht = headAnimated
        ? Curves.easeOut.transform(progress.clamp(0.0, 1.0))
        : 1.0;
    final headStart = Offset(10, 24);
    final headEnd = Offset(nodeX(0) - 4, centerY);
    _drawArrow(
      canvas,
      headStart,
      Offset.lerp(headStart, headEnd, ht)!,
      Paint()
        ..color = const Color(0xFFD85A30)
        ..strokeWidth = 2.2,
    );
    _drawText(canvas, 'head', const Offset(6, 4),
        color: const Color(0xFFD85A30), size: 12, weight: FontWeight.w700);

    // ③ 再画结点（盖住箭头端点）
    for (var i = 0; i < n; i++) {
      _drawNode(canvas, nodes[i], nodeX(i));
    }

    // ④ 结尾 null
    if (n > 0) {
      _drawText(canvas, 'null', Offset(nodeX(n - 1) + nodeW + 6, centerY - 8),
          color: const Color(0xFF8C8172), size: 13);
    }
  }

  /// 组装要显示的结点：已有结点 + 待插入的虚线结点（插到 insertAtIndex 位置）。
  List<_DisplayNode> _buildDisplayNodes() {
    final list = <_DisplayNode>[];
    for (var i = 0; i < step.values.length; i++) {
      list.add(_DisplayNode(
        value: step.values[i],
        pending: false,
        highlight: step.highlightIndex == i,
      ));
    }
    if (step.insertAtIndex != null && step.pendingData != null) {
      final at = step.insertAtIndex!.clamp(0, list.length);
      list.insert(
        at,
        _DisplayNode(value: step.pendingData!, pending: true, highlight: false),
      );
    }
    return list;
  }

  /// 第 3 步（stepPosition==2）是真正改指针的一步：
  /// 中间插时前驱和新结点的两条 next 箭头生长；头插时新结点→原头结点那条生长。
  bool _shouldAnimateArrow(int i) {
    if (stepPosition != 2) return false;
    if (step.headPointsToNew) return i == 0;
    return i == 0 || i == 1;
  }

  void _drawNode(Canvas canvas, _DisplayNode node, double x) {
    // 待插入结点在前两步有一个从小到大的出现动画
    double scale = 1.0;
    if (node.pending && stepPosition <= 1) {
      scale = 0.6 + 0.4 * Curves.easeOut.transform(progress.clamp(0.0, 1.0));
    }
    final w = nodeW * scale;
    final h = nodeH * scale;
    final left = x + (nodeW - w) / 2;
    final top = centerY - h / 2;
    final rect = Rect.fromLTWH(left, top, w, h);

    final borderColor = node.highlight
        ? const Color(0xFF4A90D9)
        : node.pending
            ? const Color(0xFF4A90D9)
            : const Color(0xFF7FA35A);

    // 高亮结点：淡蓝填充 + 呼吸描边
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(8)),
      Paint()
        ..color = node.highlight
            ? const Color(0xFFDCEBFA)
            : (node.pending ? const Color(0xFFF7FBFF) : Colors.white)
        ..style = PaintingStyle.fill,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(8)),
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = node.highlight ? 3 : 2,
    );

    if (node.highlight) {
      // 呼吸圈：透明度随进度起伏，让"当前操作的结点"更醒目
      final alpha = 0.15 + 0.2 * math.sin(progress * math.pi).abs();
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          rect.inflate(5),
          const Radius.circular(12),
        ),
        Paint()
          ..color = const Color(0xFF4A90D9).withOpacity(alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }

    // 结点里的值（居中）
    final textPainter = TextPainter(
      text: TextSpan(
        text: '${node.value}',
        style: TextStyle(
          fontSize: 18 * scale,
          fontWeight: FontWeight.w700,
          color: node.pending ? const Color(0xFF4A90D9) : const Color(0xFF3A2E1F),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(
      canvas,
      Offset(
        left + (w - textPainter.width) / 2,
        top + (h - textPainter.height) / 2,
      ),
    );
  }

  /// 画一条带箭头的线：end 可以只画到一半（动画中间帧）。
  void _drawArrow(Canvas canvas, Offset start, Offset end, Paint paint) {
    if ((end - start).distance < 1) return;
    canvas.drawLine(start, end, paint);
    final angle = (end - start).direction;
    const headLen = 8.0;
    // 箭头两条翼：从终点往回、分别偏转 ±2.6 弧度。
    // Offset.fromPolar 在此版本不存在，用 cos/sin 自己算。
    final wing1 = Offset(
      math.cos(angle + 2.6) * headLen,
      math.sin(angle + 2.6) * headLen,
    );
    final wing2 = Offset(
      math.cos(angle - 2.6) * headLen,
      math.sin(angle - 2.6) * headLen,
    );
    canvas.drawLine(end + wing1, end, paint);
    canvas.drawLine(end + wing2, end, paint);
  }

  void _drawText(
    Canvas canvas,
    String text,
    Offset pos, {
    required Color color,
    required double size,
    FontWeight weight = FontWeight.w400,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontSize: size, color: color, fontWeight: weight),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, pos);
  }

  @override
  bool shouldRepaint(covariant LinkedListPainter old) =>
      old.step != step ||
      old.progress != progress ||
      old.stepPosition != stepPosition;
}

/// 画布内部用的"结点显示信息"。
class _DisplayNode {
  const _DisplayNode({
    required this.value,
    required this.pending,
    required this.highlight,
  });

  final int value;
  final bool pending;
  final bool highlight;
}
