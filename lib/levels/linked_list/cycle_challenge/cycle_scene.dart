import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'cycle_flow.dart';

/// 龟兔判环的画面（只负责画，不负责规则判定）。
///
/// 设计要点（对应"缩小视野"的要求）：
///  1. 所有节点一律摆在一条水平直线上——不再画圆圈。圆圈一眼就暴露有没有环，
///     直线 + 窄镜头才能让玩家靠"兔子又走回老地方"自己发现环。
///  2. 镜头只开一个窄窗口（约 4 个节点宽），以兔子为中心跟着兔子平移；
///     窗口外的节点被裁掉，玩家看不到链表全长，也就无法一眼判断有没有环。
///  3. 无环：尾部节点的箭头指向"结束牌"（悬空的终点牌）。
///     有环：尾部节点的回头箭头不画出来（悄悄返回入口），玩家只能靠
///     "兔子又回到了走过的节点"这一事实来发现环。
///  4. 画序：箭头在下层 → 节点 → 乌龟 → 兔子 → 相遇金圈（最上层）。
class CycleScene extends StatelessWidget {
  const CycleScene({super.key, required this.state});

  final CycleState state;

  @override
  Widget build(BuildContext context) {
    // 外层给多大就画多大；painter 内部再把镜头窗口居中裁出来。
    return CustomPaint(painter: CycleCameraPainter(state));
  }
}

// ── 几何常量（虚拟坐标：镜头会平移，坐标值本身不必贴合屏幕） ──

const double kNodeW = 40;
const double kNodeH = 30;
const double kTailGapX = 92; // 相邻节点的间距
const double kBaseY = 240; // 节点所在的水平线

/// 镜头窗口尺寸：约 3.9 个节点宽，玩家一次只能看到 4 个左右节点。
const double kWindowW = 360;
const double kWindowH = 150;

const Color kNodeFill = Color(0xFFE6F1FB);
const Color kNodeBorder = Color(0xFF185FA5);
const Color kNodeText = Color(0xFF0C447C);
const Color kEndFill = Color(0xFFF4F1EA);
const Color kEndBorder = Color(0xFFA32D2D);
const Color kTortoiseColor = Color(0xFF0F6E56);
const Color kHareColor = Color(0xFF993C1D);
const Color kArrowColor = Color(0xFF185FA5);
const Color kMeetFlashColor = Color(0xFFEF9F27);

/// 节点的圆心（虚拟坐标）：一律摆在直线上，下标越大越靠右。
/// 链表有没有环、环从哪开始，都不体现在布局上——这是"看不出来"的关键。
Offset nodeCenter(CyclePuzzle p, int index) =>
    Offset(index * kTailGapX, kBaseY);

/// 结束牌的圆心（摆在尾段直线的延长线上）。只有无环的链表才有。
Offset endCenter(CyclePuzzle p) => Offset(p.nodeCount * kTailGapX, kBaseY);

class CycleCameraPainter extends CustomPainter {
  CycleCameraPainter(this.state);

  final CycleState state;

  @override
  void paint(Canvas canvas, Size size) {
    final p = state.puzzle;

    // 镜头窗口：居中、限宽限高（窄屏时退化为可用尺寸）。
    final winW = math.min(kWindowW, size.width);
    final winH = math.min(kWindowH, size.height);
    final win = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2),
      width: winW,
      height: winH,
    );
    final windowRRect = RRect.fromRectAndRadius(win, const Radius.circular(12));
    canvas.drawRRect(windowRRect, Paint()..color = Colors.white);
    canvas.drawRRect(
      windowRRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0xFFD6CBB6),
    );

    // 焦点 = 兔子当前位置（兔子在结束牌上时用结束牌的坐标）。
    // 平移坐标系让焦点落在窗口正中；clip 之后窗口外的内容一律看不见。
    final focus =
        state.harePos < 0 ? endCenter(p) : nodeCenter(p, state.harePos);
    canvas.save();
    canvas.clipRRect(windowRRect.deflate(1));
    canvas.translate(win.center.dx - focus.dx, win.center.dy - focus.dy);

    // 1) 箭头（下层）。
    // 只有"指向下一个节点 i+1"和"无环时指向结束牌"才画；
    // 有环时最后一个节点的回头箭头刻意不画——悄悄返回，不暴露环的结构。
    for (var i = 0; i < p.nodeCount; i++) {
      final j = p.next[i];
      if (j == i + 1) {
        _drawArrow(canvas, nodeCenter(p, i), nodeCenter(p, j), endPad: 24);
      } else if (j < 0) {
        _drawArrow(canvas, nodeCenter(p, i), endCenter(p), endPad: 40);
      }
      // j >= 0 && j != i + 1：回头箭头，不画。
    }

    // 2) 结束牌（只有无环的链表才有；有环时它不存在）。
    if (!p.hasCycle) {
      _drawBox(canvas, endCenter(p), '结束牌',
          width: 72,
          height: kNodeH,
          fill: kEndFill,
          border: kEndBorder,
          textColor: kEndBorder);
    }

    // 3) 节点（编号 = 下标 + 1）。
    for (var i = 0; i < p.nodeCount; i++) {
      _drawBox(canvas, nodeCenter(p, i), '${i + 1}',
          width: kNodeW,
          height: kNodeH,
          fill: kNodeFill,
          border: kNodeBorder,
          textColor: kNodeText);
    }

    // 4) 乌龟（中层）与兔子（最上层）。
    if (state.tortPos >= 0) {
      _drawPointer(canvas, nodeCenter(p, state.tortPos), '乌龟',
          kTortoiseColor,
          labelRight: state.tortPos == state.harePos);
    }
    if (state.harePos >= 0) {
      _drawPointer(canvas, nodeCenter(p, state.harePos), '兔子', kHareColor,
          labelRight: state.tortPos == state.harePos);
    }

    // 5) 相遇金圈（最顶层）。
    if (state.stop == CycleStop.metEach && state.harePos >= 0) {
      final c = nodeCenter(p, state.harePos);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
              center: c, width: kNodeW + 20, height: kNodeH + 20),
          const Radius.circular(10),
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..color = kMeetFlashColor,
      );
    }

    canvas.restore();
  }

  // ── 画零件的小工具 ──
  // canvas 是 paint() 的局部参数，类里的其它方法看不见它；所以四个小工具
  // 都把 canvas 作为第一个参数显式接进来，"谁要画，谁就拿到画布"。

  void _drawBox(Canvas canvas, Offset c, String label,
      {required double width,
      required double height,
      required Color fill,
      required Color border,
      required Color textColor}) {
    final rect = Rect.fromCenter(center: c, width: width, height: height);
    final rrect =
        RRect.fromRectAndRadius(rect, const Radius.circular(8));
    canvas.drawRRect(rrect, Paint()..color = fill);
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = border,
    );
    _drawText(canvas, label, c, 14, textColor);
  }

  void _drawPointer(Canvas canvas, Offset c, String label, Color color,
      {required bool labelRight}) {
    // 指针 = 套在节点外圈的粗描边。
    final rect =
        Rect.fromCenter(center: c, width: kNodeW, height: kNodeH)
            .inflate(3);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(10)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = color,
    );
    // 名字画在节点上方；两针同格时一个靠左一个靠右，避免重叠。
    final dx = labelRight ? (label == '兔子' ? 32.0 : -32.0) : 0.0;
    _drawText(canvas, label, c + Offset(dx, -(kNodeH / 2 + 14)), 11, color);
  }

  void _drawArrow(Canvas canvas, Offset from, Offset to,
      {required double endPad}) {
    final delta = to - from;
    final len = delta.distance;
    if (len <= 2) return;
    final u = delta / len; // 单位方向向量
    final start = from + u * 24;
    final end = to - u * endPad;
    if ((end - start).distance <= 2) return;
    final linePaint = Paint()
      ..color = kArrowColor
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    canvas.drawLine(start, end, linePaint);
    // 箭头小三角。
    final back = end - u * 8;
    final wing = Offset(-u.dy, u.dx) * 4;
    canvas.drawPath(
      Path()
        ..moveTo(end.dx, end.dy)
        ..lineTo(back.dx + wing.dx, back.dy + wing.dy)
        ..lineTo(back.dx - wing.dx, back.dy - wing.dy)
        ..close(),
      Paint()..color = kArrowColor,
    );
  }

  void _drawText(Canvas canvas, String text, Offset center, double fontSize,
      Color color,
      {FontWeight weight = FontWeight.w700}) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
            fontSize: fontSize, color: color, fontWeight: weight),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  // 状态对象每步会被就地修改（step() 改字段、不换对象），
  // 所以不能靠"对象是否相同"判断要不要重画，干脆每次都重画——
  // 画的内容最多几十个零件，开销可以忽略。
  @override
  bool shouldRepaint(covariant CycleCameraPainter oldDelegate) => true;
}
