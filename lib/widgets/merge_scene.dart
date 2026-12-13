import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../logic/merge_flow.dart';

/// 「双链合一」画布：两行源链节点 + 三个指南针 + 结束牌。
///
/// 本关节点位置全部固定（玩家只改指针、不移动节点），所以几何信息是
/// 常量的纯函数——绘制（painter）和命中检测（页面层点到了什么）共享
/// 同一套静态布局函数，不会出现"画的位置和点的位置对不上"。
///
/// 命中约定：
///  - 指针区域 = 指南针标签框 + 每个节点的**右半格**（指针格）；
///  - 目标区域 = 每个节点的**左半格**（数字格）+ 结束牌。
class MergeScene extends StatelessWidget {
  const MergeScene({
    super.key,
    required this.state,
    this.armed,
    this.flash,
    this.onTap,
  });

  final MergeState state;
  final PointerRef? armed; // 已选中、等待指定目标的指针
  final PointerRef? flash; // 刚改完指向、短暂高亮的指针
  final void Function(Offset canvasPos)? onTap; // 点击回调（画布坐标）

  // ── 布局常量（静态，供命中检测与绘制共用）──
  static const double headZone = 130; // 左边距：放指南针标签
  static const double nodeW = 92;
  static const double nodeH = 48;
  static const double gapX = 46;
  static const double rowATop = 64; // A 链 4 个节点的顶部 y
  static const double rowBTop = 150; // B 链 4 个节点的顶部 y
  static const double resultY = 244; // 「结果」指南针的 y（中心）
  static const double endLeft = headZone + 4 * (nodeW + gapX) + 26;
  static const double endW = 92;
  static const double endH = 44;
  static const double canvasW = endLeft + endW + 24;
  static const double canvasH = 300;

  /// 第 slot 个槽位的节点左上角（两行共用同一套槽位 x）。
  static Offset slotTopLeft(int slot, {required bool rowA}) => Offset(
      headZone + slot * (nodeW + gapX), rowA ? rowATop : rowBTop);

  /// 节点下标 → 画布矩形（0..3 在 A 行，4..7 在 B 行）。
  static Rect nodeRect(int idx) {
    final tl = slotTopLeft(idx % 4, rowA: idx < 4);
    return Rect.fromLTWH(tl.dx, tl.dy, nodeW, nodeH);
  }

  /// 指南针标签（可点区域）矩形。
  static Rect compassRect(Compass c) {
    final y = switch (c) {
      Compass.a => rowATop + nodeH / 2,
      Compass.b => rowBTop + nodeH / 2,
      Compass.result => resultY,
    };
    return Rect.fromLTWH(8, y - 16, 46, 32);
  }

  /// 结束牌矩形（垂直居中于两行之间）。
  static Rect get endRect => Rect.fromLTWH(
      endLeft,
      (rowATop + rowBTop) / 2 + nodeH / 2 - endH / 2,
      endW,
      endH);

  /// 指针箭头的出发位置：节点指针格右缘 / 指南针标签右侧。
  static Offset pointerSource(PointerRef p) {
    if (p.isNext) {
      final r = nodeRect(p.node);
      return Offset(r.right, r.center.dy);
    }
    final label = compassRect(p.compass);
    return Offset(label.right + 4, label.center.dy);
  }

  /// 目标点（箭头终点）：节点左缘中点 / 结束牌左缘中点。
  static Offset targetPoint(int target) {
    if (target == MergeState.endMarker) {
      return Offset(endRect.left, endRect.center.dy);
    }
    final r = nodeRect(target);
    return Offset(r.left, r.center.dy);
  }

  /// 点中的指针（优先判定：先查指针，再查目标）。没有返回 null。
  static PointerRef? pointerAt(Offset pos) {
    for (final c in Compass.values) {
      if (compassRect(c).contains(pos)) return PointerRef.compass(c);
    }
    for (var i = 0; i < MergeState.nodeCount; i++) {
      final r = nodeRect(i);
      final ptrCell =
          Rect.fromLTWH(r.left + r.width / 2, r.top, r.width / 2, r.height);
      if (ptrCell.contains(pos)) return PointerRef.next(i);
    }
    return null;
  }

  /// 点中的目标：节点数字格（左半格）或结束牌。没有返回 null。
  static int? targetAt(Offset pos) {
    if (endRect.contains(pos)) return MergeState.endMarker;
    for (var i = 0; i < MergeState.nodeCount; i++) {
      final r = nodeRect(i);
      final dataCell = Rect.fromLTWH(r.left, r.top, r.width / 2, r.height);
      if (dataCell.contains(pos)) return i;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: canvasW,
        height: canvasH,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => onTap?.call(d.localPosition),
          child: CustomPaint(
            painter: _MergePainter(
              state: state,
              armed: armed,
              flash: flash,
            ),
          ),
        ),
      ),
    );
  }
}

class _MergePainter extends CustomPainter {
  _MergePainter({
    required this.state,
    required this.armed,
    required this.flash,
  });

  final MergeState state;
  final PointerRef? armed;
  final PointerRef? flash;

  static const Color green = Color(0xFF7FA35A);
  static const Color blueHi = Color(0xFF185FA5);
  static const Color gray = Color(0xFFB4AB99);
  static const Color lineGray = Color(0xFF8C8172);
  static const Color orange = Color(0xFFD85A30);

  @override
  void paint(Canvas canvas, Size size) {
    // 1. 普通指针箭头（画在节点下层：箭头从节点"背后"穿过，不遮数字）。
    for (final c in Compass.values) {
      final p = PointerRef.compass(c);
      if (p == armed || p == flash) continue;
      _drawArrow(canvas, p, color: orange, width: 2.5);
    }
    for (var i = 0; i < MergeState.nodeCount; i++) {
      final p = PointerRef.next(i);
      if (p == armed || p == flash) continue;
      _drawArrow(canvas, p, color: lineGray, width: 2.0);
    }
    // 2. 节点。
    for (var i = 0; i < MergeState.nodeCount; i++) {
      _drawNode(canvas, i);
    }
    // 3. 结束牌。
    _drawEndMarker(canvas);
    // 4. 指南针标签（最后画，盖住箭头起点）。
    _drawCompassLabels(canvas);
    // 5. 选中/刚改的指针：蓝色加粗，画在最上层。
    if (armed != null) {
      _drawArrow(canvas, armed!, color: blueHi, width: 4.5, glow: true);
    }
    if (flash != null) {
      _drawArrow(canvas, flash!, color: blueHi, width: 4.5, glow: true);
    }
  }

  /// 一根带箭头的指针线。
  ///
  /// 旧版画直线：跨行/回指的线会被中间节点盖住，玩家看不清指针去哪了。
  /// 新版先算锚点（从朝向目标的一侧出发、落到朝向源的一侧），再检查直线
  /// 是否穿过别的节点；穿过就改画一条绕行曲线（上方或下方绕开所有节点），
  /// 保证箭头全程可见。曲线与直线共用同一套终点切线画箭头。
  void _drawArrow(
    Canvas canvas,
    PointerRef p, {
    required Color color,
    required double width,
    bool glow = false,
  }) {
    final target = state.targetOf(p);
    final anchor = _anchors(p, target);
    final from = anchor.from;
    final to = anchor.to;
    if ((to - from).distance < 1) return;

    final geometry = _route(from, to, p.isNext ? p.node : -1, target);
    final paint = Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    if (glow) {
      canvas.drawPath(
        geometry.path,
        Paint()
          ..color = blueHi.withOpacity(0.25)
          ..strokeWidth = 11
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..style = PaintingStyle.stroke,
      );
    }
    canvas.drawPath(geometry.path, paint);

    // 箭头：沿路径终点切线画两条短线。
    final angle = math.atan2(geometry.tangent.dy, geometry.tangent.dx);
    const len = 8.0;
    canvas.drawLine(
        to + Offset(math.cos(angle + 2.6) * len, math.sin(angle + 2.6) * len),
        to,
        paint);
    canvas.drawLine(
        to + Offset(math.cos(angle - 2.6) * len, math.sin(angle - 2.6) * len),
        to,
        paint);
  }

  /// 起点/终点的锚点。节点指针从朝向目标的一侧出发、落到朝向源的一侧，
  /// 避免"从右往左指时线穿过整个节点"的情况；指南针和结束牌不变。
  _ArrowAnchor _anchors(PointerRef p, int target) {
    var from = MergeScene.pointerSource(p);
    var to = MergeScene.targetPoint(target);
    if (p.isNext && target != MergeState.endMarker) {
      final src = MergeScene.nodeRect(p.node);
      final dst = MergeScene.nodeRect(target);
      from = Offset(
          dst.center.dx >= src.center.dx ? src.right : src.left,
          src.center.dy);
      to = Offset(
          from.dx <= dst.center.dx ? dst.left : dst.right,
          dst.center.dy);
    }
    return _ArrowAnchor(from, to);
  }

  /// 路径规划：直线不撞别的节点就走直线；撞了就依次试上方/下方绕行曲线，
  /// 取第一条不撞任何节点的。全撞（极端布局）时兜底用上方曲线。
  _ArrowGeometry _route(Offset from, Offset to, int srcIdx, int dstIdx) {
    // 障碍 = 除起点/终点外的所有节点，外加不是终点时的结束牌。
    final obstacles = <Rect>[];
    for (var i = 0; i < MergeState.nodeCount; i++) {
      if (i == srcIdx || i == dstIdx) continue;
      obstacles.add(MergeScene.nodeRect(i).inflate(3));
    }
    if (dstIdx != MergeState.endMarker) {
      obstacles.add(MergeScene.endRect.inflate(3));
    }

    final straight = Path()..moveTo(from.dx, from.dy)..lineTo(to.dx, to.dy);
    if (!_hitsObstacle(from, to, null, obstacles)) {
      return _ArrowGeometry(straight, to - from);
    }

    // 三次贝塞尔：两个控制点都拉到同一条"通道"y 上，曲线中段离开节点带。
    // 上通道在 A 行上方（y≈20），下通道在 B 行下方（y≈250），都在画布内。
    final lanes = <double>[
      MergeScene.rowATop - 44,
      MergeScene.rowBTop + MergeScene.nodeH + 100,
    ];
    for (final laneY in lanes) {
      final path = Path()
        ..moveTo(from.dx, from.dy)
        ..cubicTo(from.dx, laneY, to.dx, laneY, to.dx, to.dy);
      if (!_hitsObstacle(from, to, laneY, obstacles)) {
        // 曲线终点切线方向 = to - 第二控制点(to.dx, laneY) = 纯竖直；
        // 但箭头画成朝节点方向更自然，这里统一用整体方向，视觉足够。
        return _ArrowGeometry(path, to - from);
      }
    }
    final fallbackY = lanes.first;
    return _ArrowGeometry(
      Path()
        ..moveTo(from.dx, from.dy)
        ..cubicTo(from.dx, fallbackY, to.dx, fallbackY, to.dx, to.dy),
      to - from,
    );
  }

  /// 采样路径（直线或三次贝塞尔），看中段是否落进任何障碍矩形。
  /// 两端 18px 内忽略——那是起点/终点自己的地盘。
  bool _hitsObstacle(
    Offset from,
    Offset to,
    double? laneY,
    List<Rect> obstacles,
  ) {
    const samples = 32;
    for (var k = 1; k < samples; k++) {
      final t = k / samples;
      final pt = laneY == null
          ? Offset.lerp(from, to, t)!
          : _cubicPoint(from, Offset(from.dx, laneY), Offset(to.dx, laneY), to, t);
      if ((pt - from).distance < 18 || (pt - to).distance < 18) continue;
      for (final r in obstacles) {
        if (r.contains(pt)) return true;
      }
    }
    return false;
  }

  Offset _cubicPoint(Offset p0, Offset p1, Offset p2, Offset p3, double t) {
    final u = 1 - t;
    return Offset(
      u * u * u * p0.dx +
          3 * u * u * t * p1.dx +
          3 * u * t * t * p2.dx +
          t * t * t * p3.dx,
      u * u * u * p0.dy +
          3 * u * u * t * p1.dy +
          3 * u * t * t * p2.dy +
          t * t * t * p3.dy,
    );
  }

  /// 节点：左半格数字（绿框），右半格指针（白底灰框 + 短横线）。
  /// 选中指针期间，所有数字格都是候选目标 → 边框换成蓝色提示"可以点我"。
  void _drawNode(Canvas canvas, int idx) {
    final r = MergeScene.nodeRect(idx);
    final dataRect = Rect.fromLTWH(r.left, r.top, r.width / 2, r.height);
    final ptrRect =
        Rect.fromLTWH(r.left + r.width / 2, r.top, r.width / 2, r.height);
    final isCandidate = armed != null;
    final borderColor = isCandidate ? blueHi : green;

    canvas.drawRRect(
        RRect.fromRectAndRadius(dataRect, const Radius.circular(6)),
        Paint()..color = const Color(0xFFECF5E4));
    canvas.drawRRect(
        RRect.fromRectAndRadius(dataRect, const Radius.circular(6)),
        Paint()
          ..color = borderColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5);
    canvas.drawRRect(
        RRect.fromRectAndRadius(ptrRect, const Radius.circular(6)),
        Paint()..color = Colors.white);
    canvas.drawRRect(
        RRect.fromRectAndRadius(ptrRect, const Radius.circular(6)),
        Paint()
          ..color = gray
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
    // 指针格里的短横线（指针格的视觉符号）。
    canvas.drawLine(
        Offset(ptrRect.left + 10, r.center.dy),
        Offset(ptrRect.right - 10, r.center.dy),
        Paint()
          ..color = gray
          ..strokeWidth = 2);
    _textCenter(canvas, '${MergeState.values[idx]}', dataRect.center,
        color: green, size: 18, bold: true);
  }

  /// 结束牌：所有链的终点。
  void _drawEndMarker(Canvas canvas) {
    final r = MergeScene.endRect;
    final isCandidate = armed != null;
    canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(8)),
        Paint()..color = const Color(0xFFF1EFE8));
    canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(8)),
        Paint()
          ..color = isCandidate ? blueHi : gray
          ..style = PaintingStyle.stroke
          ..strokeWidth = isCandidate ? 2.5 : 2);
    _textCenter(canvas, '结束牌', r.center,
        color: const Color(0xFF8C8172), size: 15, bold: true);
  }

  /// 指南针标签：可点的小圆角框 + 文字。选中时高亮蓝。
  void _drawCompassLabels(Canvas canvas) {
    for (final c in Compass.values) {
      final r = MergeScene.compassRect(c);
      final hi = armed == PointerRef.compass(c) || flash == PointerRef.compass(c);
      final color = hi ? blueHi : orange;
      canvas.drawRRect(
          RRect.fromRectAndRadius(r, const Radius.circular(6)),
          Paint()..color = hi ? const Color(0xFFDCEBFA) : const Color(0xFFF6EFE2));
      canvas.drawRRect(
          RRect.fromRectAndRadius(r, const Radius.circular(6)),
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5);
      _textCenter(canvas, _compassLabel(c), r.center,
          color: color, size: 14, bold: true);
    }
  }

  String _compassLabel(Compass c) => switch (c) {
        Compass.a => 'A头',
        Compass.b => 'B头',
        Compass.result => '结果',
      };

  /// 居中文字（以 [center] 为中心画）。
  void _textCenter(
    Canvas canvas,
    String text,
    Offset center, {
    required Color color,
    required double size,
    bool bold = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
            fontSize: size,
            color: color,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w400),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas,
        Offset(center.dx - tp.width / 2, center.dy - tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _MergePainter old) =>
      old.state != state || old.armed != armed || old.flash != flash;
}

/// 一根指针的起终点锚点（已按目标方向选好从节点的哪一侧出发/落到哪一侧）。
class _ArrowAnchor {
  const _ArrowAnchor(this.from, this.to);
  final Offset from;
  final Offset to;
}

/// 一根指针实际要画的几何：路径 + 终点箭头方向向量。
class _ArrowGeometry {
  const _ArrowGeometry(this.path, this.tangent);
  final Path path;
  final Offset tangent;
}
