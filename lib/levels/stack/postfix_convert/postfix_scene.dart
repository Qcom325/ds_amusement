import 'package:flutter/material.dart';

import 'postfix_flow.dart';

/// 「后缀还原」的画面：输入队列（上）+ 半成品栈（右）。
///
/// 纯静态布局：位置全部由常量/纯函数算出，绘制与点击命中共用同一套 rect。
/// 没有逐帧动画，操作即时生效，天然规避 Timer 迟到帧的问题。
/// 拼装面板不用画布画，由页面用普通 Flutter 组件摆在画布下方。
class PostfixScene extends StatelessWidget {
  const PostfixScene({super.key, required this.state});

  final PostfixState state;

  static const double canvasW = 800;
  static const double canvasH = 270;

  // ── 输入队列（上） ──
  static const double tokW = 52;
  static const double tokH = 42;
  static const double tokGap = 12;
  static const double tokX0 = 24;
  static const double tokY = 30;

  // ── 半成品栈（右） ──
  static const double stW = 170;
  static const double stH = 42;
  static const double stX = 560;
  static const double stBaseY = 252; // 栈底边的 y
  static const int stSlots = 4; // 最多画 4 层（本题最深 2 层，留余量）

  static Rect tokenRect(int i) =>
      Rect.fromLTWH(tokX0 + i * (tokW + tokGap), tokY, tokW, tokH);

  /// 栈的第 [level] 层（0 = 最底层）。
  static Rect stackRect(int level) =>
      Rect.fromLTWH(stX, stBaseY - (level + 1) * stH, stW, stH);

  /// 命中检测：点到了第几张队列牌（页面只放行"队头"那张）。
  static int? tokenIndexAt(Offset pos, int tokenCount) {
    for (var i = 0; i < tokenCount; i++) {
      if (tokenRect(i).contains(pos)) return i;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: canvasW,
      height: canvasH,
      child: CustomPaint(painter: _PostfixPainter(state: state)),
    );
  }
}

class _PostfixPainter extends CustomPainter {
  const _PostfixPainter({required this.state});

  final PostfixState state;

  // 配色与队列画布一致：暖棕描边 + 蓝色高亮；栈用橙棕。
  static const Color _borderCol = Color(0xFF8C8172);
  static const Color _hiCol = Color(0xFF4A90D9);
  static const Color _textCol = Color(0xFF3B3A36);
  static const Color _stackCol = Color(0xFF993C1D);
  static const Color _greenCol = Color(0xFF7FA35A);
  static const Color _labelCol = Color(0xFF8C8172);

  @override
  void paint(Canvas canvas, Size size) {
    _drawLabels(canvas);
    _drawTokens(canvas);
    _drawLeftNotes(canvas);
    _drawStack(canvas);
  }

  void _drawLabels(Canvas canvas) {
    _drawText(canvas, '输入队列（后缀式 · 点发光的队头牌出队）',
        const Offset(PostfixScene.tokX0, 14), fontSize: 12, color: _labelCol);
    _drawText(canvas, '栈（半成品：顶上放、顶上拿）',
        const Offset(PostfixScene.stX, 62), fontSize: 12, color: _stackCol);
  }

  // ── 队列牌：已出队 = 灰；队头 = 蓝色高亮；未到 = 普通 ──
  void _drawTokens(Canvas canvas) {
    final tokens = state.question.tokens;
    for (var i = 0; i < tokens.length; i++) {
      final processed = i < state.tokenIndex;
      final isHead = i == state.tokenIndex;
      _drawCard(
        canvas,
        PostfixScene.tokenRect(i),
        tokens[i],
        fill: processed ? const Color(0xFFE8E4DA) : Colors.white,
        border: isHead ? _hiCol : _borderCol,
        borderWidth: isHead ? 3.0 : 1.5,
        textColor: processed ? const Color(0xFF9A948A) : _textCol,
        dashed: false,
      );
      if (isHead) {
        final rect = PostfixScene.tokenRect(i);
        _drawText(canvas, '▲ 队头',
            Offset(rect.center.dx - 26, rect.bottom + 4),
            fontSize: 12, color: _hiCol, bold: true);
      }
    }
  }

  // ── 左侧静态玩法提示 + 动态状态行 ──
  void _drawLeftNotes(Canvas canvas) {
    _drawText(canvas, '数字出队 → 直接压栈',
        const Offset(24, 120), fontSize: 13, color: _labelCol);
    _drawText(canvas, '运算符出队 → 弹栈顶两块拼装',
        const Offset(24, 142), fontSize: 13, color: _labelCol);
    final String status;
    if (state.hasPendingPanel) {
      status = '拼装面板已打开（画布下方）';
    } else if (state.finished) {
      status = '还原完成：${state.stack.last.text}';
    } else {
      status = '';
    }
    if (status.isNotEmpty) {
      _drawText(canvas, status, const Offset(24, 172),
          fontSize: 13, color: _stackCol, bold: true);
    }
  }

  // ── 半成品栈：从下往上画；最上层是栈顶，高亮 + 标注 ──
  void _drawStack(Canvas canvas) {
    final stack = state.stack;
    for (var level = 0; level < PostfixScene.stSlots; level++) {
      final filled = level < stack.length;
      final isTop = filled && level == stack.length - 1;
      final text = filled ? stack[level].text : '';
      final isFinal = isTop && state.finished;
      _drawCard(
        canvas,
        PostfixScene.stackRect(level),
        text,
        fill: filled ? Colors.white : Colors.white.withOpacity(0.3),
        border: isTop
            ? (isFinal ? _greenCol : _stackCol)
            : (filled ? _stackCol : _borderCol),
        borderWidth: isTop ? (isFinal ? 2.5 : 3.0) : 1.5,
        textColor: filled ? _stackCol : _borderCol,
        dashed: !filled,
        fontSize: text.length >= 8 ? 13 : (text.length >= 5 ? 15 : 18),
      );
    }
    if (stack.isNotEmpty) {
      // 栈顶标注：文字画在栈的左侧。
      final topRect = PostfixScene.stackRect(stack.length - 1);
      _drawText(canvas, '栈顶 →',
          Offset(topRect.left - 56, topRect.center.dy),
          fontSize: 12, color: _stackCol, bold: true);
    } else {
      _drawText(canvas, '（空）', PostfixScene.stackRect(0).center,
          fontSize: 13, color: _borderCol, center: true);
    }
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
  bool shouldRepaint(covariant _PostfixPainter oldDelegate) => true;
}
