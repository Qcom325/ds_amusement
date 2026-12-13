import 'package:flutter/material.dart';

import 'pipeline_flow.dart';

/// 「转换流水线（前缀还原）」的画面：输入队列（上）+ 槽位构造区（中）。
///
/// 纯静态布局：位置全部由常量/纯函数算出，绘制与点击命中共用同一套 rect。
/// 没有逐帧动画，操作即时生效，天然规避 Timer 迟到帧的问题。
/// 拼装面板不用画布画，由页面用普通 Flutter 组件摆在画布下方。
class PipelineScene extends StatelessWidget {
  const PipelineScene({super.key, required this.state});

  final PipelineState state;

  static const double canvasW = 800;
  static const double canvasH = 260;

  // ── 输入队列（上） ──
  static const double tokW = 52;
  static const double tokH = 42;
  static const double tokGap = 12;
  static const double tokX0 = 24;
  static const double tokY = 30;

  // ── 构造区（槽位树，中） ──
  static const double leafH = 44; // 空位/半成品卡的高度
  static const double boxH = 56; // 运算符容器的高度（上下各留 6px 包住孩子）
  static const double boxPad = 10; // 运算符容器的左右内边距
  static const double opW = 32; // 运算符小方块的宽
  static const double gapX = 8; // 兄弟之间的水平间距
  static const double treeY = 118; // 根容器的 y

  static Rect tokenRect(int i) =>
      Rect.fromLTWH(tokX0 + i * (tokW + tokGap), tokY, tokW, tokH);

  /// 命中检测：点到了第几张队列牌（页面只放行"队头"那张）。
  static int? tokenIndexAt(Offset pos, int tokenCount) {
    for (var i = 0; i < tokenCount; i++) {
      if (tokenRect(i).contains(pos)) return i;
    }
    return null;
  }

  /// L2 教学用：当前"最左空位"的画布矩形。
  /// 复用与绘制完全相同的布局算法，保证引导线终点和蓝光空位严丝合缝。
  static Rect? activeSlotRect(PipelineState state) {
    final active = state.findActiveSlot();
    if (active == null) return null;
    final x0 = (canvasW - nodeWidth(state.root)) / 2;
    Rect? found;

    void walk(PrefixNode node, double x, double y) {
      if (found != null) return;
      if (identical(node, active)) {
        found = Rect.fromLTWH(x, y, nodeWidth(node), leafH);
        return;
      }
      if (node.isOperator && node.piece == null) {
        var cx = x + boxPad + opW + gapX;
        walk(node.left!, cx, y + 6);
        cx += nodeWidth(node.left!) + gapX;
        walk(node.right!, cx, y + 6);
      }
    }

    walk(state.root, x0, treeY);
    return found;
  }

  /// 节点宽度：拼装完成的节点按文本算（它虽然还留着 op，但已经是半成品）；
  /// 运算符容器 = 内边距 + 运算符块 + 左右孩子；空位固定宽。
  static double nodeWidth(PrefixNode node) {
    if (node.piece != null) {
      final w = 20.0 + node.piece!.text.length * 12.0;
      if (w < 52) return 52;
      if (w > 240) return 240;
      return w;
    }
    if (node.isOperator) {
      return boxPad * 2 +
          opW +
          gapX +
          nodeWidth(node.left!) +
          gapX +
          nodeWidth(node.right!);
    }
    return 52;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: canvasW,
      height: canvasH,
      child: CustomPaint(painter: _PipelinePainter(state: state)),
    );
  }
}

class _PipelinePainter extends CustomPainter {
  const _PipelinePainter({required this.state});

  final PipelineState state;

  // 配色与队列画布一致：暖棕描边 + 蓝色高亮；拼装面板节点用琥珀色。
  static const Color _borderCol = Color(0xFF8C8172);
  static const Color _hiCol = Color(0xFF4A90D9);
  static const Color _textCol = Color(0xFF3B3A36);
  static const Color _tealCol = Color(0xFF0F766E);
  static const Color _amberCol = Color(0xFFF59E0B);
  static const Color _greenCol = Color(0xFF7FA35A);
  static const Color _labelCol = Color(0xFF8C8172);

  @override
  void paint(Canvas canvas, Size size) {
    _drawLabels(canvas);
    _drawTokens(canvas);
    _drawTree(canvas);
    _drawGuide(canvas); // L2：队头牌 → 最左空位的引导箭头（画在树上方）
    _drawHint(canvas);
  }

  /// L2 教学：从队头牌画一条虚线箭头到当前空位，让"下一张填这里"看得见。
  /// 面板打开/已完成/牌出完时不画，避免误导。
  void _drawGuide(Canvas canvas) {
    if (state.hasPendingPanel || state.finished || state.allTokensDone) return;
    final from = PipelineScene.tokenRect(state.tokenIndex);
    final to = PipelineScene.activeSlotRect(state);
    if (to == null) return;

    final a = Offset(from.center.dx, from.bottom + 6);
    final b = Offset(to.center.dx, to.top - 8);
    final paint = Paint()
      ..color = _hiCol.withOpacity(0.55)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;
    // 折线：先竖直下来，再水平对齐空位，最后竖直落下去。
    final midY = (a.dy + b.dy) / 2;
    final path = Path()
      ..moveTo(a.dx, a.dy)
      ..lineTo(a.dx, midY)
      ..lineTo(b.dx, midY)
      ..lineTo(b.dx, b.dy);
    canvas.drawPath(path, paint);
    // 箭头尖。
    canvas.drawPath(
      Path()
        ..moveTo(b.dx, b.dy)
        ..lineTo(b.dx - 4, b.dy - 6)
        ..lineTo(b.dx + 4, b.dy - 6)
        ..close(),
      Paint()..color = _hiCol.withOpacity(0.55),
    );
  }

  void _drawLabels(Canvas canvas) {
    _drawText(canvas, '输入队列（前缀式 · 点发光的队头牌出队）',
        const Offset(PipelineScene.tokX0, 14), fontSize: 12, color: _labelCol);
    _drawText(canvas, '构造区（下一张牌永远填最左边的空位）',
        const Offset(PipelineScene.tokX0, 100), fontSize: 12, color: _tealCol);
  }

  // ── 队列牌：已出队 = 灰；队头 = 蓝色高亮；未到 = 普通 ──
  void _drawTokens(Canvas canvas) {
    final tokens = state.question.tokens;
    for (var i = 0; i < tokens.length; i++) {
      final processed = i < state.tokenIndex;
      final isHead = i == state.tokenIndex;
      _drawCard(
        canvas,
        PipelineScene.tokenRect(i),
        tokens[i],
        fill: processed ? const Color(0xFFE8E4DA) : Colors.white,
        border: isHead ? _hiCol : _borderCol,
        borderWidth: isHead ? 3.0 : 1.5,
        textColor: processed ? const Color(0xFF9A948A) : _textCol,
        dashed: false,
      );
      if (isHead) {
        // 队头标注：画在牌的正下方。
        final rect = PipelineScene.tokenRect(i);
        _drawText(canvas, '▲ 队头',
            Offset(rect.center.dx - 26, rect.bottom + 4),
            fontSize: 12, color: _hiCol, bold: true);
      }
    }
  }

  // ── 构造区：根容器水平居中，递归画槽位树 ──
  void _drawTree(Canvas canvas) {
    final totalW = PipelineScene.nodeWidth(state.root);
    final x0 = (PipelineScene.canvasW - totalW) / 2;
    final active =
        state.hasPendingPanel ? null : state.findActiveSlot();
    _drawNode(canvas, state.root, x0, PipelineScene.treeY, active);
  }

  /// 画一个节点，返回它的右边缘 x（父级用来排下一个兄弟）。
  double _drawNode(
      Canvas canvas, PrefixNode node, double x, double y, PrefixNode? active) {
    final w = PipelineScene.nodeWidth(node);
    if (node.isOperator && node.piece == null) {
      final isPending = identical(node, state.pendingNode);
      final rect = Rect.fromLTWH(x, y, w, PipelineScene.boxH);
      // 容器：把"运算符 + 左右孩子"圈成一组。
      final rrect =
          RRect.fromRectAndRadius(rect, const Radius.circular(10));
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = isPending
              ? const Color(0xFFFFF8E7)
              : const Color(0xFFEFF7F3),
      );
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = isPending ? _amberCol : _tealCol
          ..style = PaintingStyle.stroke
          ..strokeWidth = isPending ? 3.0 : 1.5,
      );
      // 运算符小方块。
      var cx = x + PipelineScene.boxPad;
      final chip = Rect.fromLTWH(cx, y + 12, PipelineScene.opW, 32);
      _drawCard(canvas, chip, node.op!,
          fill: Colors.white,
          border: isPending ? _amberCol : _tealCol,
          borderWidth: 2.0,
          textColor: isPending ? const Color(0xFF92400E) : _tealCol,
          dashed: false);
      cx += PipelineScene.opW + PipelineScene.gapX;
      // 左右孩子（在容器内部，垂直方向往里缩 6px）。
      // L3 教学：运算符刚裂槽时，在两个孩子正上方标"左/右"，
      // 让"先填左、再填右"有可见依据；孩子一旦填上就撤掉标签。
      final leftX = cx;
      final leftW = PipelineScene.nodeWidth(node.left!);
      cx = _drawNode(canvas, node.left!, cx, y + 6, active) +
          PipelineScene.gapX;
      final rightX = cx;
      final rightW = PipelineScene.nodeWidth(node.right!);
      _drawNode(canvas, node.right!, cx, y + 6, active);
      if (node.left!.piece == null) {
        _drawText(canvas, '左', Offset(leftX + leftW / 2, y - 2),
            fontSize: 11, color: _tealCol, bold: true, center: true);
      }
      if (node.right!.piece == null) {
        _drawText(canvas, '右', Offset(rightX + rightW / 2, y - 2),
            fontSize: 11, color: _tealCol, bold: true, center: true);
      }
      return x + w;
    }
    // 叶子：空位或半成品卡。
    final rect = Rect.fromLTWH(x, y, w, PipelineScene.leafH);
    if (node.piece == null) {
      final isActive = identical(node, active);
      _drawCard(
        canvas,
        rect,
        '？',
        fill: isActive ? const Color(0xFFEAF3FC) : Colors.white,
        border: isActive ? _hiCol : _borderCol,
        borderWidth: isActive ? 3.0 : 1.5,
        textColor: isActive ? _hiCol : _borderCol,
        dashed: !isActive,
      );
    } else {
      final isRootDone =
          identical(node, state.root) && state.finished;
      _drawCard(
        canvas,
        rect,
        node.piece!.text,
        fill: Colors.white,
        border: isRootDone ? _greenCol : _borderCol,
        borderWidth: isRootDone ? 2.5 : 1.5,
        textColor: _textCol,
        dashed: false,
        fontSize: node.piece!.text.length > 5 ? 14 : 18,
      );
    }
    return x + w;
  }

  // ── 底部动态提示 ──
  void _drawHint(Canvas canvas) {
    final String hint;
    if (state.hasPendingPanel) {
      hint = '拼装面板已打开（画布下方）——决定括号后才能继续出队。';
    } else if (state.finished) {
      hint = '还原完成：${state.root.piece!.text}';
    } else {
      hint = '▼ 发蓝光的空位就是下一张牌的去处。';
    }
    _drawText(canvas, hint,
        const Offset(PipelineScene.tokX0, 236), fontSize: 12, color: _labelCol);
  }

  // ── 画卡片：圆角矩形 + 居中文字（dashed 时画虚线框） ──
  void _drawCard(Canvas canvas, Rect rect, String label,
      {required Color fill,
      required Color border,
      required double borderWidth,
      required Color textColor,
      required bool dashed,
      double fontSize = 18}) {
    final rrect =
        RRect.fromRectAndRadius(rect, const Radius.circular(8));
    canvas.drawRRect(rrect, Paint()..color = fill);
    if (dashed) {
      _drawDashedRRect(canvas, rect, border);
    } else {
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = border
          ..style = PaintingStyle.stroke
          ..strokeWidth = borderWidth,
      );
    }
    if (label.isNotEmpty) {
      _drawText(canvas, label, rect.center,
          fontSize: fontSize, color: textColor, bold: true, center: true);
    }
  }

  void _drawDashedRRect(Canvas canvas, Rect rect, Color color) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    void dashLine(Offset a, Offset b) {
      final total = (b - a).distance;
      if (total <= 0) return;
      final dir = (b - a) / total;
      const dash = 5.0;
      const gap = 4.0;
      double d = 0;
      while (d < total) {
        final end = d + dash > total ? total : d + dash;
        canvas.drawLine(a + dir * d, a + dir * end, paint);
        d += dash + gap;
      }
    }

    // 四条直边画虚线，角落不追求贴合圆角。
    dashLine(Offset(rect.left + 8, rect.top), Offset(rect.right - 8, rect.top));
    dashLine(Offset(rect.right, rect.top + 8),
        Offset(rect.right, rect.bottom - 8));
    dashLine(Offset(rect.left + 8, rect.bottom),
        Offset(rect.right - 8, rect.bottom));
    dashLine(Offset(rect.left, rect.top + 8),
        Offset(rect.left, rect.bottom - 8));
  }

  /// 画文字。center 为 true 时以给定点为中心（卡片文字用），
  /// 否则以给定点为左端点（区域标签用）。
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
    final origin = center
        ? Offset(pos.dx - tp.width / 2, pos.dy - tp.height / 2)
        : pos;
    tp.paint(canvas, origin);
  }

  // 状态对象每步会被就地修改（dequeue/confirmMerge 改字段、不换对象），
  // 所以不能靠"对象是否相同"判断要不要重画，干脆每次都重画——
  // 画的内容只有几十张卡片，开销可以忽略。
  @override
  bool shouldRepaint(covariant _PipelinePainter oldDelegate) => true;
}
