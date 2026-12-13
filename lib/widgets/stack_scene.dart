import 'package:flutter/material.dart';

import '../logic/insert_flow.dart';
import '../logic/stack_flow.dart';

/// 会动的栈画布：纵向一列元素、栈顶/栈底指针、对话气泡。
///
/// 与 QueueScene 同思路：无状态，靠外部每帧传入 StackFrame 重画。
///  - 栈顶在上、栈底在下（后进先出：从顶上进，也从顶上出）；
///  - appear：新节点在「栈的左侧」、与栈顶空位齐平处淡入；
///  - enter：栈顶指针先上移一格，新节点再从左侧水平滑进栈顶空位；
///  - leave：栈顶指针先下移一格，栈顶元素再向上滑出淡出
///    （其余元素不动——出栈后下面的元素不需要"补位"）；
///  - 栈为空时画一个虚线框占位。
///
/// reserveTop 控制是否在栈顶上方预留一个空位 + 大块顶部区域：
/// 入栈/出栈动画页需要（默认 true）；「认识栈」是静态展示，传 false
/// 用紧凑画布，把高度让给下方的文字。
class StackScene extends StatelessWidget {
  const StackScene({
    super.key,
    required this.frame,
    this.reserveTop = true,
  });

  final StackFrame frame;
  final bool reserveTop;

  static const double nodeW = 92.0;
  static const double nodeH = 40.0;
  static const double gap = 16.0; // 纵向相邻节点的间隔
  static const double nodeX = 170.0; // 节点列的左缘 x（列偏左，右侧留给标注）
  static const double floatingLeftX = 40.0; // 新节点第 1 步出现时所在的左侧 x
  static const double bottomPad = 52.0; // 画布底部留给"栈底"标注的区域
  static const double topPad = 92.0; // 动画页：顶部留给新节点浮现 + 气泡的区域
  static const double compactTopPad = 24.0; // 静态展示页：不预留空位，顶部收紧
  static const double canvasW = 470.0;

  double get _top => reserveTop ? topPad : compactTopPad;

  /// 额外预留的空位格数：动画页在栈顶上方多留一格给新节点，静态页不留。
  int get _extraSlots => reserveTop ? 1 : 0;

  /// 画布高度：顶部区域 +（现有元素 + 预留空位）× 格高 + 底部标注区。
  /// 栈是纵向生长的，高度随元素个数动态变化。
  double get height =>
      _top + (frame.nodes.length + _extraSlots) * (nodeH + gap) + bottomPad;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: canvasW,
      height: height,
      child: CustomPaint(
        painter: _StackPainter(frame: frame, height: height),
      ),
    );
  }
}

class _StackPainter extends CustomPainter {
  const _StackPainter({required this.frame, required this.height});

  final StackFrame frame;
  final double height;

  // 配色与链表/队列画布一致：暖棕描边 + 蓝色高亮。
  static const Color _borderCol = Color(0xFF8C8172);
  static const Color _hiCol = Color(0xFF4A90D9);
  static const Color _textCol = Color(0xFF3B3A36);
  static const Color _bubbleFill = Color(0xFFFFF6DA);
  static const Color _bubbleBorder = Color(0xFFD8923F);

  /// 第 i 格左上角 y：从画布底（扣掉栈底标注区）往上数。
  /// 与 StackScene.height 共用同一套公式，紧凑/动画两种画布都对齐。
  double _slotY(int i) => height -
      StackScene.bottomPad -
      (i + 1) * StackScene.nodeH -
      i * StackScene.gap;

  /// 栈顶指针当前指向的格子中心 y（按阶段 + topPointer 进度插值）。
  double _topPointerCenterY(int n) {
    // 0 = 还指着当前栈顶格（下标 n-1；空栈时指第 0 格）。
    final cur = _slotY(n == 0 ? 0 : n - 1) + StackScene.nodeH / 2;
    final t = frame.topPointer.clamp(0.0, 1.0);
    if (frame.phase == StackPhase.enter) {
      // 上移一格：旧栈顶格 → 新的栈顶空位格（第 n 格）。
      final target = _slotY(n) + StackScene.nodeH / 2;
      return cur + (target - cur) * t;
    }
    if (frame.phase == StackPhase.leave) {
      // 下移一格：栈顶格 → 它下面那一格；删到空时指向第 0 格。
      final target = _slotY(n >= 2 ? n - 2 : 0) + StackScene.nodeH / 2;
      return cur + (target - cur) * t;
    }
    return cur;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final leaving = frame.phase == StackPhase.leave;
    final p = leaving ? frame.leaveProgress.clamp(0.0, 1.0) : 0.0;
    final n = frame.nodes.length;

    // ① 端点标注：栈顶指针（上方）/ 栈底（下方）。
    _drawEndLabels(canvas, n);

    // ② 入栈动画时，先画出栈顶空位的虚线框（新节点要进去的位置）。
    if (frame.floating != null) {
      _dashedRect(
        canvas,
        Rect.fromLTWH(StackScene.nodeX, _slotY(n), StackScene.nodeW,
            StackScene.nodeH),
        Paint()
          ..color = _borderCol.withOpacity(0.6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }

    // ③ 栈里的元素。leave 阶段：只有栈顶（下标 n-1）向上滑出并淡出，
    //    其余元素位置不动。
    for (var i = 0; i < n; i++) {
      double y = _slotY(i);
      double alpha = 1.0;
      if (leaving && i == n - 1) {
        y -= 30.0 * p; // 栈顶向上滑出一小段，表示"从栈顶离开"
        alpha = 1.0 - p;
      }
      _drawNode(
        canvas,
        Offset(StackScene.nodeX, y),
        frame.nodes[i],
        alpha: alpha.clamp(0.0, 1.0),
        highlight: frame.highlightNode == i,
      );
    }

    // ④ 空栈占位框（没有元素也没有新节点正在入栈时）。
    if (n == 0 && frame.floating == null) {
      _dashedRect(
        canvas,
        Rect.fromLTWH(StackScene.nodeX, _slotY(0), StackScene.nodeW,
            StackScene.nodeH),
        Paint()
          ..color = _borderCol.withOpacity(0.6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
      _drawText(
        canvas,
        '（空）',
        Offset(StackScene.nodeX + StackScene.nodeW / 2,
            _slotY(0) + StackScene.nodeH / 2),
        fontSize: 14,
        color: _borderCol,
        center: true,
      );
    }

    // ⑤ 正在入栈的新节点：appear 在栈左侧（与栈顶空位齐平）淡入；
    //    enter 从左侧水平滑进栈顶空位。
    if (frame.floating != null) {
      final a = frame.appearProgress.clamp(0.0, 1.0);
      final e = frame.enterProgress.clamp(0.0, 1.0);
      final slotY = _slotY(n);
      final double x;
      final double alpha;
      if (frame.phase == StackPhase.enter) {
        x = StackScene.floatingLeftX +
            (StackScene.nodeX - StackScene.floatingLeftX) * e;
        alpha = 1.0;
      } else {
        x = StackScene.floatingLeftX;
        alpha = a;
      }
      _drawNode(
        canvas,
        Offset(x, slotY),
        frame.floating!,
        alpha: alpha,
        highlight: true, // 新节点用蓝色高亮，入栈完成后归位为普通样式
      );
    }

    // ⑥ 对话气泡（旁白由页面画在下方的旁白框里，这里只画角色气泡）。
    for (final line in frame.lines) {
      if (line.speaker == '旁白') continue;
      final target = _anchorTarget(line, p);
      if (target != null) _drawBubble(canvas, line.text, target);
    }
  }

  /// 气泡箭头要指向的目标点（节点/新节点的中心）。
  Offset? _anchorTarget(Line line, double p) {
    final n = frame.nodes.length;
    if (line.anchor == SpeakerAnchor.newNode && frame.floating != null) {
      final e = frame.enterProgress.clamp(0.0, 1.0);
      final slotY = _slotY(n);
      // 新节点在左侧（appear）或正从左侧滑向栈顶（enter），气泡跟着它。
      final x = frame.phase == StackPhase.enter
          ? StackScene.floatingLeftX +
              (StackScene.nodeX - StackScene.floatingLeftX) * e
          : StackScene.floatingLeftX;
      return Offset(x + StackScene.nodeW / 2, slotY + StackScene.nodeH / 2);
    }
    if (line.anchor == SpeakerAnchor.node &&
        line.anchorIndex >= 0 &&
        line.anchorIndex < n) {
      double y = _slotY(line.anchorIndex);
      // 栈顶元素出栈时气泡跟着它一起往上走。
      if (frame.phase == StackPhase.leave && line.anchorIndex == n - 1) {
        y -= 30.0 * p;
      }
      return Offset(
          StackScene.nodeX + StackScene.nodeW / 2, y + StackScene.nodeH / 2);
    }
    return null;
  }

  /// 栈顶 / 栈底标注：文字 + 指向端点的箭头。
  void _drawEndLabels(Canvas canvas, int n) {
    // 栈底：文字在底部区域，箭头从下往上指 0 号格的底边。
    final bottomY = _slotY(0) + StackScene.nodeH;
    _arrow(
        canvas,
        Offset(StackScene.nodeX + StackScene.nodeW / 2 - 24, bottomY + 10),
        Offset(StackScene.nodeX + StackScene.nodeW / 2 - 24, bottomY + 2),
        _borderCol);
    _drawText(
        canvas,
        '栈底',
        Offset(StackScene.nodeX + StackScene.nodeW / 2 - 24, bottomY + 24),
        fontSize: 15,
        color: _borderCol,
        bold: true,
        center: true);

    // 栈顶指针：文字在最上面元素的右侧，箭头从右往左指。
    // 位置由 _topPointerCenterY 决定：enter 时上移一格、leave 时下移一格。
    final centerY = _topPointerCenterY(n);
    final xRight = StackScene.nodeX + StackScene.nodeW;
    _arrow(canvas, Offset(xRight + 8, centerY), Offset(xRight + 44, centerY),
        _borderCol);
    _drawText(canvas, '栈顶', Offset(xRight + 50, centerY), fontSize: 15,
        color: _borderCol, bold: true);
  }

  /// 画一个节点：圆角矩形 + 居中文字。
  void _drawNode(Canvas canvas, Offset topLeft, String data,
      {double alpha = 1.0, bool highlight = false}) {
    final rect = Rect.fromLTWH(
        topLeft.dx, topLeft.dy, StackScene.nodeW, StackScene.nodeH);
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
  /// 纵向保证气泡顶不出画布（与 QueueScene 同一套约定）。
  void _drawBubble(Canvas canvas, String text, Offset target) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
            fontSize: 13, height: 1.4, color: Color(0xFF4A3F2E)),
      ),
      textDirection: TextDirection.ltr,
    );
    tp.layout(maxWidth: 460);
    final rectW = (tp.width + 24.0).clamp(90.0, 460.0);
    tp.layout(maxWidth: rectW - 24);
    final rectH = tp.height + 18.0;

    // 水平居中于目标，夹在画布内；画布太窄放不下时靠左。
    var left = target.dx - rectW / 2;
    final maxLeft = StackScene.canvasW - rectW - 8.0;
    left = maxLeft < 8.0 ? 8.0 : left.clamp(8.0, maxLeft);
    // 气泡底边在目标点上方一点；再保证气泡顶不出画布（top >= 8）。
    final bottom =
        (target.dy - StackScene.nodeH / 2 - 12.0).clamp(rectH + 8.0, 1 << 20);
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
    final path = Path()
      ..moveTo(apexX - 8, bottom - 1)
      ..lineTo(apexX + 8, bottom - 1)
      ..lineTo(apexX, bottom + 10.0)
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
    final dir = (to - from) / (to - from).distance;
    final back = Offset(-dir.dx, -dir.dy);
    final normal = Offset(-dir.dy, dir.dx);
    canvas.drawLine(to, to + back * 8 + normal * 4, paint);
    canvas.drawLine(to, to + back * 8 - normal * 4, paint);
  }

  /// 虚线圆角矩形（空栈 / 栈顶空位占位）。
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
  bool shouldRepaint(covariant _StackPainter oldDelegate) {
    return oldDelegate.frame != frame;
  }
}
