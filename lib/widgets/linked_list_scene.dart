import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../logic/insert_flow.dart';

/// 会动的链表画布：节点、节点之间的连接线（指针）、箭头、对话气泡。
///
/// 气泡画在画布内：
///  - 一般步骤：气泡在画布顶部，一根生硬的箭头指向说话对象（前一版本样式）；
///  - 第 3 步（找位置）：指针说的话气泡挪到画布下部（链表下方），箭头仍指说话的指针；
///    新节点说的话仍在顶部，不变。
class LinkedListScene extends StatelessWidget {
  const LinkedListScene({
    super.key,
    required this.nodes,
    required this.phase,
    this.lines = const [],
    this.floating,
    this.highlightPointer = kPointerNone,
    this.highlightNode = -1,
    this.newTarget = kPointerNone,
    this.showHead = true,
    this.arrowProgress = 1.0,
    this.gapProgress = 0.0,
    this.insertStage = 0,
    this.insertionIndex = -1,
    this.moveProgress = 0.0,
    this.settleProgress = 0.0,
    this.rerouteProgress = 0.0,
    // "改"关数据替换动画
    this.changeIndex = -1,
    this.changeProgress = 0.0,
    this.changeTo,
    // "删"关动画
    this.removeIndex = -1,
    this.removeStage = 0,
    this.removeProgress = 0.0,
    this.height = 330,
  });

  final List<int?> nodes;
  final InsertPhase phase;
  final List<Line> lines; // 画布内绘制气泡用
  final int? floating;
  final int highlightPointer;
  final int highlightNode;
  final int newTarget;
  final bool showHead;
  final double arrowProgress;
  final double gapProgress;
  final int insertStage;
  final int insertionIndex;
  final double moveProgress;
  final double settleProgress;
  final double rerouteProgress;
  final int changeIndex;
  final double changeProgress;
  final int? changeTo;
  final int removeIndex;
  final int removeStage;
  final double removeProgress;
  final double height;

  static const double nodeW = 92.0;
  static const double nodeH = 46.0;
  static const double gap = 46.0;
  static const double headZone = 100.0;

  double get width => headZone + (nodes.length + 1) * (nodeW + gap) + 60.0;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: width,
        height: height,
        child: CustomPaint(
          painter: _ScenePainter(
            nodes: nodes,
            phase: phase,
            lines: lines,
            floating: floating,
            highlightPointer: highlightPointer,
            highlightNode: highlightNode,
            newTarget: newTarget,
            showHead: showHead,
            arrowProgress: arrowProgress,
            gapProgress: gapProgress,
            insertStage: insertStage,
            insertionIndex: insertionIndex,
            moveProgress: moveProgress,
            settleProgress: settleProgress,
            rerouteProgress: rerouteProgress,
            changeIndex: changeIndex,
            changeProgress: changeProgress,
            changeTo: changeTo,
            removeIndex: removeIndex,
            removeStage: removeStage,
            removeProgress: removeProgress,
          ),
        ),
      ),
    );
  }
}

class _ScenePainter extends CustomPainter {
  _ScenePainter({
    required this.nodes,
    required this.phase,
    required this.lines,
    required this.floating,
    required this.highlightPointer,
    required this.highlightNode,
    required this.newTarget,
    required this.showHead,
    required this.arrowProgress,
    required this.gapProgress,
    required this.insertStage,
    required this.insertionIndex,
    required this.moveProgress,
    required this.settleProgress,
    required this.rerouteProgress,
    required this.changeIndex,
    required this.changeProgress,
    required this.changeTo,
    required this.removeIndex,
    required this.removeStage,
    required this.removeProgress,
  });

  final List<int?> nodes;
  final InsertPhase phase;
  final List<Line> lines;
  final int? floating;
  final int highlightPointer;
  final int highlightNode;
  final int newTarget;
  final bool showHead;
  final double arrowProgress;
  final double gapProgress;
  final int insertStage;
  final int insertionIndex;
  final double moveProgress;
  final double settleProgress;
  final double rerouteProgress;
  final int changeIndex;
  final double changeProgress;
  final int? changeTo;
  final int removeIndex;
  final int removeStage;
  final double removeProgress;

  static const double mainY = 225.0;  // 主链下移，给上方悬浮节点+气泡留空间
  static const double floatY = 130.0; // 悬浮新节点：顶部气泡(≤72)与主链(顶202)之间
  static const Color green = Color(0xFF7FA35A);
  static const Color blueHi = Color(0xFF185FA5);
  static const Color gray = Color(0xFFB4AB99);
  static const Color lineGray = Color(0xFF8C8172);
  static const Color orange = Color(0xFFD85A30);

  double nodeLeft(int i) =>
      LinkedListScene.headZone + i * (LinkedListScene.nodeW + LinkedListScene.gap);

  /// 后退位移：插入位置之后的节点右移一个身位。
  double get shift =>
      (LinkedListScene.nodeW + LinkedListScene.gap) * gapProgress;

  /// 节点 i 的实际 left（考虑插入后退 / 删除左移）。
  double leftOf(int i) {
    var left = nodeLeft(i);
    if (insertionIndex >= 0 && i >= insertionIndex && insertStage < 4) {
      left += shift;
    }
    // 删除关 stage3：被删节点之后的所有节点左移，补齐空位
    if (removeStage == 3 && i > removeIndex) {
      left -= (LinkedListScene.nodeW + LinkedListScene.gap) * removeProgress;
    }
    return left;
  }

  /// 最后一个节点的简化删除流程正在淡出（stage2 且删的正好是末尾节点）。
  /// 此时：不画跳指弯线，指向它的连线随它一起渐隐。
  bool get fadingLastNode =>
      removeIndex >= 0 &&
      removeStage == 2 &&
      removeIndex == nodes.length - 1;

  /// 新节点最终要占据的位置（插入处，不随后退）。
  double get newSlotLeft => nodeLeft(insertionIndex.clamp(0, nodes.length));

  double get canvasWidth =>
      LinkedListScene.headZone + (nodes.length + 1) * (LinkedListScene.nodeW + LinkedListScene.gap) + 60.0;

  /// 悬浮新节点的当前位置：始终在"插入位的正上方"，移入时只竖直下落。
  /// 这样左右两条指针线会从斜线自然变成水平线，符合真实链表插入。
  ({double left, double cy}) get floatingPos {
    final moving = insertStage >= 3;
    final t = moveProgress.clamp(0.0, 1.0);
    return (
      left: newSlotLeft, // 固定在插入位上方，不横穿已有节点
      cy: moving ? floatY + (mainY - floatY) * t : floatY,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    _drawHeadAndConnections(canvas);
    for (var i = 0; i < nodes.length; i++) {
      final isNew = insertStage >= 4 && i == insertionIndex;
      final isFound = i == highlightNode; // 查/改关：找到的节点高亮
      // 删除关：stage2 让被删节点随进度淡出；stage3（左移补齐）起它已经
      // "走"了，必须彻底不画。否则 stage3 的 removeProgress 从 0 重新开始，
      // 会让已经消失的节点又满血出现、再淡出一次（"消失后又出现"）。
      if (i == removeIndex && removeStage >= 3) continue;
      final fading = i == removeIndex && removeStage == 2;
      if (fading && removeProgress >= 1.0) continue; // 完全消失
      if (fading) {
        final fade = removeProgress.clamp(0.0, 1.0);
        canvas.saveLayer(
          Rect.fromLTWH(leftOf(i) - 6, mainY - LinkedListScene.nodeH,
              LinkedListScene.nodeW + 30, LinkedListScene.nodeH * 2),
          Paint()..color = Colors.white.withOpacity(1.0 - fade),
        );
        _drawNode(canvas, leftOf(i), mainY, nodes[i], i,
            isNewNode: isNew, isFound: isFound);
        canvas.restore();
      } else {
        _drawNode(canvas, leftOf(i), mainY, nodes[i], i,
            isNewNode: isNew, isFound: isFound);
      }
    }
    // 删除关：跳指的弯指针（stage1 拐弯移动，stage3 随左移渐直）。
    // 例外：删最后一个节点的简化流程（stage2 且删的是末尾）没有跳指动作，
    // 不能凭空画弯线。
    if (removeStage >= 1 && !fadingLastNode) _drawRemoveReroute(canvas);
    if (floating != null) {
      final fp = floatingPos;
      _drawNode(canvas, fp.left, fp.cy, floating, -1, isFloating: true);
      // 分镜1/2都画新节点的出边指针：指向"后面那个节点"的左侧中间，
      // 之后随新节点移入（分镜3）形变为正式连接线。
      if (insertStage <= 2) _drawNewOutArrow(canvas);
      // 分镜3：新节点移入时，画左右两条连接线
      if (insertStage == 3) _drawInsertArrows(canvas);
    }
    // 对话气泡画在画布内
    _drawBubbles(canvas);
  }

  /// head 指针 + 主链连接线。高亮的是连接线；分镜2 会 reroute 到新节点当前位置。
  /// 删除动画期间：跳过被删节点相邻的线（由 _drawRemoveReroute 画跳指弯线）。
  void _drawHeadAndConnections(canvas) {
    if (nodes.isEmpty) return;
    final y = mainY;
    final removing = removeStage >= 1;
    // 头插（insertionIndex==0）时，分镜1 head 若高亮成蓝，会和新节点出边蓝线
    // 都指向原第一个节点，形成"重影"。让 head 在分镜1保持橙色，
    // 只在 reroute（分镜2起）才高亮。index≠1 时 head 本就不高亮，不受影响。
    final headIsTarget = highlightPointer == kPointerHead;
    final headHi = headIsTarget && !(insertionIndex == 0 && insertStage < 2);
    // 删最后一个节点的简化流程里若链表只剩它一个（removeIndex==0），
    // head 线随节点一起渐隐，而不是瞬间消失。
    final headFading = fadingLastNode && removeIndex == 0;
    final headHidden = removing && removeIndex == 0 && !headFading;
    if (!headHidden) {
      final headAlpha =
          headFading ? (1.0 - removeProgress).clamp(0.0, 1.0) : 1.0;
      var headEnd = leftOf(0) - 8.0;
      var headEndY = y;
      if (headIsTarget && insertStage >= 2) {
        final fp = floatingPos;
        final t = rerouteProgress.clamp(0.0, 1.0);
        // 终点 = 新建节点的左侧中间（碰到节点，不是缩短到半空）
        headEnd = headEnd + (fp.left - headEnd) * t;
        headEndY = y + (fp.cy - y) * t;
      }
      _line(
        canvas,
        Offset(14.0, y),
        Offset(headEnd, headEndY),
        Paint()
          ..color = (headHi ? blueHi : orange).withOpacity(headAlpha)
          ..strokeWidth = (headHi ? 4.5 : 2.5),
      );
    }
    _text(canvas, 'head', Offset(14.0, y - 30.0),
        color: (headHi ? blueHi : orange), size: (headHi ? 15.0 : 13.0), bold: true);

    // 节点之间的连接线
    for (var i = 0; i < nodes.length - 1; i++) {
      // 删除动画：跳过"指向被删节点"的线（由跳指弯线替代）；
      // 被删节点自己的出线保留——stage1 时它仍指着下一个节点，
      // stage2 随节点一起淡出，stage3 节点已消失不再画。
      double outgoingFade = 1.0;
      if (removing && i == removeIndex - 1) {
        // 常规流程：跳指弯线已替代这条线，直接不画；
        // 最后节点的简化流程：这条线随被删节点一起渐隐（"不要再指向我"）。
        if (fadingLastNode) {
          outgoingFade = (1.0 - removeProgress).clamp(0.0, 1.0);
        } else {
          continue;
        }
      }
      if (removing && i == removeIndex) {
        if (removeStage >= 3) continue;
        if (removeStage == 2) outgoingFade = (1.0 - removeProgress).clamp(0.0, 1.0);
      }
      final hi = highlightPointer == i;
      var endX = leftOf(i + 1) - 8.0;
      var endY = y;
      if (hi && insertStage >= 2) {
        // 高亮指针改指向：终点从原目标平滑移到"新建节点的左侧中间"
        // （直接落到节点左边缘，不是 -8 缩在半空）
        final fp = floatingPos;
        final t = rerouteProgress.clamp(0.0, 1.0);
        endX = endX + (fp.left - endX) * t;
        endY = y + (fp.cy - y) * t;
      }
      final from = Offset(leftOf(i) + LinkedListScene.nodeW, y);
      final to = Offset(endX, endY);
      if (hi) {
        _line(canvas, from, to,
            Paint()..color = blueHi.withOpacity(0.25)..strokeWidth = 10.0);
        _line(canvas, from, to,
            Paint()..color = blueHi..strokeWidth = 4.5);
      } else {
        // 归位时，曾高亮的线从蓝渐变回棕（新节点左右两条都要渐变）
        final wasHi = insertStage >= 4 &&
            (i == insertionIndex - 1 || i == insertionIndex);
        final color = (wasHi && settleProgress < 1)
            ? Color.lerp(blueHi, lineGray, settleProgress)!
            : lineGray;
        _line(canvas, from, to,
            Paint()
              ..color = color.withOpacity(outgoingFade)
              ..strokeWidth = 2.0);
      }
    }
    // 最后一个节点往右的一小截（删除最后一个节点时随被删节点一起淡出/跳过）
    final last = nodes.length - 1;
    if (!(removing && removeIndex == last && removeStage >= 3)) {
      double stubFade = 1.0;
      if (removing && removeIndex == last && removeStage == 2) {
        stubFade = (1.0 - removeProgress).clamp(0.0, 1.0);
      }
      final from = Offset(leftOf(last) + LinkedListScene.nodeW, y);
      _line(canvas, from, from + const Offset(18.0, 0.0),
          Paint()
            ..color = lineGray.withOpacity(stubFade)
            ..strokeWidth = 2.0);
    }
  }

  /// 删除关的跳指弯线：前驱指针（或头指针）拐一个弯，
  /// 从被删节点上方越过，落到后一个节点的左侧中间。
  /// stage1=端点从被删节点移到后一个节点（全程带弯）；
  /// stage2=保持弯线（被删节点淡出）；stage3=随左移逐渐变回水平直线。
  void _drawRemoveReroute(Canvas canvas) {
    final y = mainY;
    final t = removeProgress.clamp(0.0, 1.0);
    // 起点：删第 1 个节点时是 head，否则是前驱节点的指针格右边缘
    final start = removeIndex == 0
        ? const Offset(14.0, mainY)
        : Offset(leftOf(removeIndex - 1) + LinkedListScene.nodeW, y);
    // 终点：后一个节点的左边缘；删最后一个节点时落在它原本的右端（指向空）
    final double endX0 = leftOf(removeIndex);
    final double endX1;
    if (removeIndex + 1 < nodes.length) {
      endX1 = leftOf(removeIndex + 1);
    } else {
      endX1 = leftOf(removeIndex) + LinkedListScene.nodeW;
    }
    final endX = removeStage == 1
        ? endX0 + (endX1 - endX0) * t
        : endX1; // stage2/3 终点已到位（stage3 由 leftOf 自动跟随左移）
    // 弯度：stage1/2 保持全弯（从被删节点上方越过，不遮挡）；
    // stage3 随左移逐渐压平，恢复成正常水平指针
    final bend = removeStage == 3 ? (1.0 - t) : 1.0;
    final ctrl = Offset((start.dx + endX) / 2.0, y - 110.0 * bend);

    final path = Path()
      ..moveTo(start.dx, start.dy)
      ..quadraticBezierTo(ctrl.dx, ctrl.dy, endX, y);
    final paint = Paint()
      ..color = blueHi
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;
    // 发光底
    canvas.drawPath(
        path,
        Paint()
          ..color = blueHi.withOpacity(0.25)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 11.0);
    canvas.drawPath(path, paint);
    // 末端小箭头
    final angle = removeStage == 3 && t > 0.85 ? 0.0 : -0.35;
    final tip = Offset(endX, y);
    const headLen = 9.0;
    final wing1 = Offset(math.cos(angle + 2.7) * headLen, math.sin(angle + 2.7) * headLen);
    final wing2 = Offset(math.cos(angle - 2.7) * headLen, math.sin(angle - 2.7) * headLen);
    canvas.drawLine(tip + wing1, tip, paint);
    canvas.drawLine(tip + wing2, tip, paint);
  }

  /// 画节点。没有虚线空位框——空位靠后续节点右移体现。
  void _drawNode(
    Canvas canvas,
    double left,
    double centerY,
    int? value,
    int index, {
    bool isFloating = false,
    bool isNewNode = false,
    bool isFound = false,
  }) {
    if (value == null) return; // 不画空位框
    final dataW = LinkedListScene.nodeW / 2.0;
    final top = centerY - LinkedListScene.nodeH / 2.0;
    final settling = isNewNode && settleProgress > 0 && settleProgress < 1;
    final dataColor = settling
        ? Color.lerp(const Color(0xFFDCEBFA), const Color(0xFFECF5E4), settleProgress)!
        : (isNewNode && settleProgress < 1)
            ? const Color(0xFFDCEBFA)
            : (isFound ? const Color(0xFFDCEBFA) : const Color(0xFFECF5E4));
    final borderColor = settling
        ? Color.lerp(blueHi, green, settleProgress)!
        : (isNewNode && settleProgress < 1) ? blueHi : (isFound ? blueHi : green);

    final dataRect = Rect.fromLTWH(left, top, dataW, LinkedListScene.nodeH);
    final ptrRect = Rect.fromLTWH(left + dataW, top, dataW, LinkedListScene.nodeH);
    canvas.drawRRect(RRect.fromRectAndRadius(dataRect, const Radius.circular(6.0)),
        Paint()..color = dataColor);
    canvas.drawRRect(RRect.fromRectAndRadius(dataRect, const Radius.circular(6.0)),
        Paint()..color = borderColor..style = PaintingStyle.stroke..strokeWidth = 2.5);
    canvas.drawRRect(RRect.fromRectAndRadius(ptrRect, const Radius.circular(6.0)),
        Paint()..color = Colors.white);
    canvas.drawRRect(RRect.fromRectAndRadius(ptrRect, const Radius.circular(6.0)),
        Paint()..color = gray..style = PaintingStyle.stroke..strokeWidth = 2.0);
    // 数据文本：改关时旧值淡出、新值淡入（一帧内重叠过渡）
    final changing = index == changeIndex && changeProgress > 0 && changeProgress < 1;
    if (changing && changeTo != null) {
      final t = changeProgress;
      _textFaded(canvas, '$value', Offset(left + dataW / 2.0 - 8.0, centerY - 12.0),
          color: borderColor, size: 18.0, opacity: 1.0 - t);
      _textFaded(canvas, '$changeTo', Offset(left + dataW / 2.0 - 8.0, centerY - 12.0),
          color: blueHi, size: 18.0, opacity: t);
    } else {
      _text(canvas, '$value', Offset(left + dataW / 2.0 - 8.0, centerY - 12.0),
          color: borderColor, size: 18.0, bold: true);
    }
    _line(canvas, Offset(left + dataW + 10.0, centerY),
        Offset(left + dataW + dataW - 10.0, centerY),
        Paint()
          ..color = (isNewNode && settleProgress < 1) ? blueHi : gray
          ..strokeWidth = 2.0);
  }

  /// 新节点的出边指针：连在目标节点（后退后的）左侧中间。
  void _drawNewOutArrow(canvas) {
    if (newTarget == kPointerNone || arrowProgress <= 0) return;
    final fp = floatingPos;
    final start = Offset(fp.left + LinkedListScene.nodeW, fp.cy);
    final p = Paint()
      ..color = blueHi
      ..strokeWidth = (insertStage >= 2 ? 2.5 : 3.5);

    if (newTarget == -1) {
      _line(canvas, start, start + const Offset(30.0, 0.0) * arrowProgress, p);
      return;
    }
    if (newTarget >= 0 && newTarget < nodes.length) {
      final end = Offset(leftOf(newTarget), mainY);
      final corner = Offset(start.dx + 18.0, start.dy + 20.0);
      final t = arrowProgress.clamp(0.0, 1.0);
      if (t <= 0.5) {
        _line(canvas, start, Offset.lerp(start, corner, t * 2.0)!, p);
      } else {
        _line(canvas, start, corner, p);
        _line(canvas, corner, Offset.lerp(corner, end, (t - 0.5) * 2.0)!, p);
      }
    }
  }

  /// 分镜3：新节点移入时画两条完整连接线。
  ///  左：前驱(index-1)节点指针格 → 新节点左侧中间；
  ///  右：新节点指针格 → 后续节点左侧中间。
  void _drawInsertArrows(canvas) {
    if (insertionIndex < 0) return;
    final fp = floatingPos;
    // 左线：前驱 → 新节点
    final prevIdx = insertionIndex - 1;
    final start = prevIdx < 0
        ? Offset(26.0, mainY)
        : Offset(leftOf(prevIdx) + LinkedListScene.nodeW, mainY);
    final leftEnd = Offset(fp.left, fp.cy);
    // 右线：新节点 → 后续节点（左侧中间）
    final rightStart = Offset(fp.left + LinkedListScene.nodeW, fp.cy);
    final nextX = insertionIndex < nodes.length
        ? leftOf(insertionIndex)
        : fp.left + LinkedListScene.nodeW + 46.0;
    final rightEnd = Offset(nextX, mainY);
    final paint = Paint()..color = blueHi..strokeWidth = 2.5;
    // 头插（insertionIndex==0）时，head 高亮线本身就代表"前驱(head)→新节点"，
    // 再画左线会与 head 线重合形成"重影"。故头插只画右线。index≠1 不受影响。
    if (insertionIndex != 0) {
      _line(canvas, start, leftEnd, paint);
    }
    _line(canvas, rightStart, rightEnd, paint);
  }

  /// 对话气泡：白色语言框 + 文字 + 一根生硬的箭头指向说话对象。
  /// 第3步找位置时，指针说的话气泡放画布下部（链表下方），新节点说的话仍在顶部。
  void _drawBubbles(canvas) {
    final bubbles = lines.where((l) => l.speaker != '旁白').toList();
    if (bubbles.isEmpty) return;
    // walk（找位置）、point（指向谁）、update（改数据）、remove（删节点）阶段，
    // 指针说的气泡放链表下方。
    final belowMode = phase == InsertPhase.walk ||
        phase == InsertPhase.point ||
        phase == InsertPhase.update ||
        phase == InsertPhase.remove;
    var topIndex = 0;
    var bottomIndex = 0;

    for (final line in bubbles) {
      final isPointer = line.speaker != '新节点';
      // 新节点说的（"我要指向谁？""我要站到哪里？"）放链表上方；
      // 指针说的（"下一个节点在哪里？""在这里…""这个！"）放链表下方。
      // 一问一答已分帧，问句回上方也不会和答句重合。
      final placeBelow = belowMode && isPointer;
      final idx = placeBelow ? bottomIndex++ : topIndex++;
      // 顶部气泡在悬浮节点上方(≤72)；下方气泡在主链下方(主链底≈248)。
      final bubbleY = placeBelow ? 255.0 + idx * 34.0 : 6.0 + idx * 36.0;
      final anchor = _anchorPoint(line);
      // 不加说话人前缀，靠箭头指向判断是谁说的。
      final text = line.text;
      final tw = _measureText(text);
      // 上限放宽到 460：删除关"找到我啦！要删除我…"这类长句需要更宽的框
      final bw = (tw + 20.0).clamp(90.0, 460.0);
      const bh = 30.0;
      // 画布已放大，气泡恢复正常居中放在锚点上方，不再往右挪。
      final bx = (anchor.dx - bw / 2.0).clamp(4.0, canvasWidth - bw - 4.0);

      final rect = Rect.fromLTWH(bx, bubbleY, bw, bh);
      final rr = RRect.fromRectAndRadius(rect, const Radius.circular(8.0));
      canvas.drawRRect(rr, Paint()..color = Colors.white);
      canvas.drawRRect(rr, Paint()
        ..color = const Color(0xFFD6CBB6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5);
      _text(canvas, text, Offset(bx + 8.0, bubbleY + 7.0),
          color: const Color(0xFF3A2E1F), size: 12.0);

      // 生硬的箭头：下方气泡从框顶出发，顶部气泡从框底出发。
      // 每句都有箭头（一问一答已分帧，不会互相遮挡）。
      final from = placeBelow
          ? Offset(bx + bw / 2.0, bubbleY)
          : Offset(bx + bw / 2.0, bubbleY + bh);
      _line(canvas, from, anchor,
          Paint()..color = const Color(0xFFB4AB99)..strokeWidth = 1.5);
    }
  }

  /// bubble 尖角要指的精确坐标：说话者锚点。
  Offset _anchorPoint(Line line) {
    final fp = floatingPos;
    switch (line.anchor) {
      case SpeakerAnchor.head:
        return Offset(leftOf(0) - 26.0, mainY);
      case SpeakerAnchor.headStart:
        // head 线最左侧发源点（"head"文字/线起点）——头插分镜2气泡指这里
        return Offset(14.0, mainY);
      case SpeakerAnchor.newNode:
        return Offset(fp.left + LinkedListScene.nodeW / 2.0, fp.cy);
      case SpeakerAnchor.pointer:
        if (line.anchorIndex < 0) return Offset(leftOf(0) - 26.0, mainY);
        if (line.anchorIndex >= nodes.length) {
          return Offset(leftOf(nodes.length - 1) + LinkedListScene.nodeW, mainY);
        }
        // 指向该节点出边连接线的中点
        return Offset(
            leftOf(line.anchorIndex) + LinkedListScene.nodeW + LinkedListScene.gap / 2.0,
            mainY);
      case SpeakerAnchor.pointerStart:
        if (line.anchorIndex < 0) return Offset(leftOf(0) - 26.0, mainY);
        if (line.anchorIndex >= nodes.length) {
          return Offset(leftOf(nodes.length - 1) + LinkedListScene.nodeW, mainY);
        }
        // 指向连接线的左端（发出指针的节点指针格右边）——reroute 时这端不动，箭头不脱线
        return Offset(leftOf(line.anchorIndex) + LinkedListScene.nodeW, mainY);
      case SpeakerAnchor.node:
        if (line.anchorIndex < 0 || line.anchorIndex >= nodes.length) {
          return Offset(fp.left + LinkedListScene.nodeW / 2.0, fp.cy);
        }
        // 指向节点"数据部分和指针部分之间"的中缝：箭头落点不遮挡数据格里的数字
        return Offset(leftOf(line.anchorIndex) + LinkedListScene.nodeW / 2.0, mainY);
      default:
        return Offset(fp.left + LinkedListScene.nodeW / 2.0, fp.cy);
    }
  }

  double _measureText(String text) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: const TextStyle(fontSize: 12.0)),
      textDirection: TextDirection.ltr,
    )..layout();
    return tp.width;
  }

  void _line(Canvas canvas, Offset a, Offset b, Paint paint) {
    if ((b - a).distance < 1.0) return;
    canvas.drawLine(a, b, paint);
    final angle = (b - a).direction;
    const len = 8.0;
    canvas.drawLine(
      b + Offset(math.cos(angle + 2.6) * len, math.sin(angle + 2.6) * len), b, paint);
    canvas.drawLine(
      b + Offset(math.cos(angle - 2.6) * len, math.sin(angle - 2.6) * len), b, paint);
  }

  void _text(Canvas canvas, String text, Offset pos,
      {required Color color, required double size, bool bold = false}) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
            fontSize: size, color: color,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w400),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, pos);
  }

  /// 带透明度的文本（改关数据替换：旧值淡出/新值淡入）。
  void _textFaded(Canvas canvas, String text, Offset pos,
      {required Color color, required double size, required double opacity}) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
            fontSize: size, color: color.withOpacity(opacity.clamp(0.0, 1.0)),
            fontWeight: FontWeight.w700),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, pos);
  }

  @override
  bool shouldRepaint(covariant _ScenePainter old) =>
      old.nodes != nodes ||
      old.phase != phase ||
      old.lines != lines ||
      old.floating != floating ||
      old.highlightPointer != highlightPointer ||
      old.highlightNode != highlightNode ||
      old.newTarget != newTarget ||
      old.showHead != showHead ||
      old.arrowProgress != arrowProgress ||
      old.gapProgress != gapProgress ||
      old.insertStage != insertStage ||
      old.insertionIndex != insertionIndex ||
      old.moveProgress != moveProgress ||
      old.settleProgress != settleProgress ||
      old.rerouteProgress != rerouteProgress ||
      old.changeIndex != changeIndex ||
      old.changeProgress != changeProgress ||
      old.changeTo != changeTo ||
      old.removeIndex != removeIndex ||
      old.removeStage != removeStage ||
      old.removeProgress != removeProgress;
}
