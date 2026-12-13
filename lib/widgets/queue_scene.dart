import 'package:flutter/material.dart';

import '../logic/insert_flow.dart';
import '../logic/queue_flow.dart';

/// 会动的队列画布：一排元素、队头/队尾标注、对话气泡。
///
/// 与 LinkedListScene 同思路：无状态，靠外部每帧传入 QueueFrame 重画。
///  - 队头标注在最左，队尾标注在最右（先进先出：左出头，右进人）；
///  - appear：新节点在自己将要进入的队尾空位上方淡入；
///  - enter：新节点从上方垂直滑入队尾空位；
///  - leave：队头元素向左滑出并淡出，其余元素整体左移补位；
///  - 队列为空时画一个虚线框占位。
class QueueScene extends StatelessWidget {
  const QueueScene({super.key, required this.frame, this.height = 300});

  final QueueFrame frame;
  final double height;

  static const double nodeW = 92.0;
  static const double nodeH = 46.0;
  static const double gap = 46.0; // 相邻节点的水平间隔
  static const double frontZone = 78.0; // 画布左侧留给"队头"标注的区域
  static const double mainY = 200.0; // 节点行的 y
  static const double floatY = 86.0; // 新节点浮现的 y

  static double slotLeft(int i) => frontZone + i * (nodeW + gap);

  /// 画布宽度：队头区 + （现有元素 + 1 个空位）× 格宽 + 队尾标注区。
  double get width =>
      frontZone + (frame.nodes.length + 1) * (nodeW + gap) + 70.0;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: width,
        height: height,
        child: CustomPaint(
          painter: _QueuePainter(frame: frame),
        ),
      ),
    );
  }
}

class _QueuePainter extends CustomPainter {
  const _QueuePainter({required this.frame});

  final QueueFrame frame;

  // 配色与链表画布一致：暖棕描边 + 蓝色高亮。
  static const Color _borderCol = Color(0xFF8C8172);
  static const Color _hiCol = Color(0xFF4A90D9);
  static const Color _textCol = Color(0xFF3B3A36);
  static const Color _bubbleFill = Color(0xFFFFF6DA);
  static const Color _bubbleBorder = Color(0xFFD8923F);

  @override
  void paint(Canvas canvas, Size size) {
    final leaving = frame.phase == QueuePhase.leave;
    final p = leaving ? frame.leaveProgress.clamp(0.0, 1.0) : 0.0;
    final n = frame.nodes.length;

    // ① 端点标注：队头（左）/ 队尾（右）。空队列时两个都指向 0 号虚线格。
    _drawEndLabels(canvas, n, p);

    // ② 入队动画时，先画出队尾空位的虚线框（新节点要进去的位置）。
    if (frame.floating != null) {
      _dashedRect(
        canvas,
        Rect.fromLTWH(QueueScene.slotLeft(n), QueueScene.mainY,
            QueueScene.nodeW, QueueScene.nodeH),
        Paint()
          ..color = _borderCol.withOpacity(0.6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }

    // ③ 队列里的元素。leave 阶段：下标 0 的队头向左滑出并淡出，
    //    其余元素整体左移一格补位；删最后一个元素时没有"其余"，不用移。
    for (var i = 0; i < n; i++) {
      double x = QueueScene.slotLeft(i).toDouble();
      double alpha = 1.0;
      if (leaving) {
        if (i == 0) {
          x -= 44.0 * p; // 队头向左滑出一小段，表示"从队头离开"
          alpha = 1.0 - p;
        } else {
          x -= (QueueScene.nodeW + QueueScene.gap) * p; // 左移补位
        }
      }
      _drawNode(
        canvas,
        Offset(x, QueueScene.mainY),
        frame.nodes[i],
        alpha: alpha.clamp(0.0, 1.0),
        highlight: frame.highlightNode == i,
      );
    }

    // ④ 空队列占位框（没有元素也没有新节点正在入队时）。
    if (n == 0 && frame.floating == null) {
      _dashedRect(
        canvas,
        Rect.fromLTWH(QueueScene.slotLeft(0), QueueScene.mainY,
            QueueScene.nodeW, QueueScene.nodeH),
        Paint()
          ..color = _borderCol.withOpacity(0.6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
      _drawText(
        canvas,
        '（空）',
        Offset(QueueScene.slotLeft(0) + QueueScene.nodeW / 2,
            QueueScene.mainY + QueueScene.nodeH / 2),
        fontSize: 14,
        color: _borderCol,
        center: true,
      );
    }

    // ⑤ 正在入队的新节点：appear 在队尾空位上方淡入；enter 垂直滑入。
    if (frame.floating != null) {
      final a = frame.appearProgress.clamp(0.0, 1.0);
      final e = frame.enterProgress.clamp(0.0, 1.0);
      final slotX = QueueScene.slotLeft(n);
      // appear：y 从 floatY 上方 18px 落到 floatY，透明度随进度；
      // enter：从 floatY 滑到 mainY。
      final startY = QueueScene.floatY - 18.0;
      final y = frame.phase == QueuePhase.enter
          ? startY + (QueueScene.mainY - startY) * e
          : startY + 18.0 * a;
      final alpha = frame.phase == QueuePhase.enter ? 1.0 : a;
      _drawNode(
        canvas,
        Offset(slotX, y),
        frame.floating!,
        alpha: alpha,
        highlight: true, // 新节点用蓝色高亮，入队完成后归位为普通样式
      );
    }

    // ⑥ 对话气泡（旁白由页面画在下方的旁白框里，这里只画角色气泡）。
    for (final line in frame.lines) {
      if (line.speaker == '旁白') continue;
      final target = _anchorTarget(line, p);
      if (target != null) _drawBubble(canvas, line.text, target, size.width);
    }
  }

  /// 气泡箭头要指向的目标点（节点/新节点的中心）。
  Offset? _anchorTarget(Line line, double p) {
    final n = frame.nodes.length;
    if (line.anchor == SpeakerAnchor.newNode && frame.floating != null) {
      final e = frame.enterProgress.clamp(0.0, 1.0);
      final startY = QueueScene.floatY - 18.0;
      final y = frame.phase == QueuePhase.enter
          ? startY + (QueueScene.mainY - startY) * e
          : QueueScene.floatY;
      return Offset(
          QueueScene.slotLeft(n) + QueueScene.nodeW / 2, y + QueueScene.nodeH / 2);
    }
    if (line.anchor == SpeakerAnchor.node &&
        line.anchorIndex >= 0 &&
        line.anchorIndex < n) {
      double x = QueueScene.slotLeft(line.anchorIndex);
      if (frame.phase == QueuePhase.leave) {
        if (line.anchorIndex == 0) {
          x -= 44.0 * p;
        } else {
          x -= (QueueScene.nodeW + QueueScene.gap) * p;
        }
      }
      return Offset(
          x + QueueScene.nodeW / 2, QueueScene.mainY + QueueScene.nodeH / 2);
    }
    return null;
  }

  /// 队头/队尾标注：文字 + 指向端点的箭头。
  void _drawEndLabels(Canvas canvas, int n, double p) {
    final y = QueueScene.mainY + QueueScene.nodeH / 2;
    // 队头：文字在左侧区域，箭头指向 0 号格的左边缘。
    _drawText(canvas, '队头', Offset(16, y), fontSize: 15,
        color: _borderCol, bold: true);
    _arrow(canvas, Offset(50, y), Offset(QueueScene.slotLeft(0) - 6, y),
        _borderCol);

    // 队尾：文字在最后一个元素的右侧，箭头从元素右边缘指过去。
    // leave 阶段最后一个元素也在左移，箭头跟着挪。
    final tailSlot = n == 0 ? 0 : n - 1;
    final tailRight = QueueScene.slotLeft(tailSlot) +
        QueueScene.nodeW -
        (n > 1 ? (QueueScene.nodeW + QueueScene.gap) * p : 0.0);
    _arrow(canvas, Offset(tailRight + 6, y), Offset(tailRight + 48, y),
        _borderCol);
    _drawText(canvas, '队尾', Offset(tailRight + 54, y), fontSize: 15,
        color: _borderCol, bold: true);
  }

  /// 画一个节点：圆角矩形 + 居中文字。
  void _drawNode(Canvas canvas, Offset topLeft, String data,
      {double alpha = 1.0, bool highlight = false}) {
    final rect = Rect.fromLTWH(topLeft.dx, topLeft.dy, QueueScene.nodeW,
        QueueScene.nodeH);
    final rrect =
        RRect.fromRectAndRadius(rect, const Radius.circular(10));
    canvas.drawRRect(
      rrect,
      Paint()..color = Colors.white.withOpacity(alpha),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = (highlight ? _hiCol : _borderCol).withOpacity(alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = highlight ? 3.0 : 2.0,
    );
    _drawText(
      canvas,
      data,
      Offset(rect.center.dx, rect.center.dy),
      fontSize: 16,
      color: _textCol.withOpacity(alpha),
      bold: true,
      center: true,
    );
  }

  /// 漫画气泡：在目标点上方画一个圆角框 + 向下的箭头。
  /// 宽度随文本自适应（上限 460，长句不溢出），水平位置夹在画布内；
  /// 纵向以目标点为准（说话对象在上面时气泡也跟着抬上去，不出画布顶）。
  void _drawBubble(Canvas canvas, String text, Offset target, double canvasW) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
            fontSize: 13, height: 1.4, color: Color(0xFF4A3F2E)),
      ),
      textDirection: TextDirection.ltr,
    );
    // 先不限宽量一次，超了再按 460 重排。
    tp.layout(maxWidth: 460);
    final rectW = (tp.width + 24.0).clamp(90.0, 460.0);
    tp.layout(maxWidth: rectW - 24);
    final rectH = tp.height + 18.0;

    // 水平居中于目标，夹在画布内；画布太窄放不下时靠左。
    var left = target.dx - rectW / 2;
    final maxLeft = canvasW - rectW - 8.0;
    left = maxLeft < 8.0 ? 8.0 : left.clamp(8.0, maxLeft);
    // 气泡底边在目标点上方一点；再保证气泡顶不出画布（top >= 8）。
    final bottom =
        (target.dy - QueueScene.nodeH / 2 - 12.0).clamp(rectH + 8.0, 1 << 20);
    final rect = Rect.fromLTWH(left, bottom - rectH, rectW, rectH);

    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(10)),
      Paint()..color = _bubbleFill,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(10)),
      Paint()
        ..color = _bubbleBorder
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // 气泡底边的小三角，尖角对准说话对象（x 夹在气泡范围内）。
    final apexX = target.dx.clamp(rect.left + 20.0, rect.right - 20.0);
    final apex = Offset(apexX, bottom + 10.0);
    final path = Path()
      ..moveTo(apexX - 8, bottom - 1)
      ..lineTo(apexX + 8, bottom - 1)
      ..lineTo(apex.dx, apex.dy)
      ..close();
    canvas.drawPath(path, Paint()..color = _bubbleFill);
    canvas.drawPath(
      path,
      Paint()
        ..color = _bubbleBorder
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // 文字摆进气泡（垂直居中）。
    tp.paint(
      canvas,
      Offset(rect.left + 12, rect.top + (rectH - tp.height) / 2),
    );
  }

  /// 一条带箭头的直线。
  void _arrow(Canvas canvas, Offset from, Offset to, Color color) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(from, to, paint);
    // 箭头头部：两根短线组成 V。
    final dir = (to - from) / (to - from).distance;
    final back = Offset(-dir.dx, -dir.dy);
    final normal = Offset(-dir.dy, dir.dx);
    canvas.drawLine(to, to + back * 8 + normal * 4, paint);
    canvas.drawLine(to, to + back * 8 - normal * 4, paint);
  }

  /// 虚线圆角矩形（空队列 / 队尾空位占位）。
  void _dashedRect(Canvas canvas, Rect rect, Paint paint) {
    void dashedLine(Offset a, Offset b) {
      final total = (b - a).distance;
      if (total <= 0) return;
      final dir = (b - a) / total;
      const dash = 5.0;
      const space = 4.0;
      double d = 0;
      while (d < total) {
        final end = d + dash > total ? total : d + dash;
        canvas.drawLine(a + dir * d, a + dir * end, paint);
        d += dash + space;
      }
    }

    dashedLine(rect.topLeft, rect.topRight);
    dashedLine(rect.topRight, rect.bottomRight);
    dashedLine(rect.bottomRight, rect.bottomLeft);
    dashedLine(rect.bottomLeft, rect.topLeft);
  }

  /// 画文字。center 为 true 时以给定点为中心，否则以给定点为左端点。
  void _drawText(Canvas canvas, String text, Offset pos,
      {double fontSize = 14,
      Color color = _textCol,
      bool bold = false,
      bool center = false}) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final origin =
        center ? Offset(pos.dx - tp.width / 2, pos.dy - tp.height / 2) : pos;
    tp.paint(canvas, origin);
  }

  @override
  bool shouldRepaint(covariant _QueuePainter oldDelegate) {
    return oldDelegate.frame != frame;
  }
}
