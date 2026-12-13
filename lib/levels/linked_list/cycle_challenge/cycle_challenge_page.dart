import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../../models/level.dart';
import 'cycle_flow.dart';
import 'cycle_scene.dart';

/// 文案：旁白（进关时的讲解 + 停下来时的播报）。
const String kCycleIntroText =
    '环形链表：末尾的节点不指向结束牌，而是指回链表中间的某个节点——'
    '这样的链会永远走不到头。\n'
    '点「下一步」：兔子每次跳 2 格、乌龟每次走 1 格，镜头跟着兔子。'
    '这条链有多长、有没有环都不告诉你——等游戏自己停下来时，由你来判断！';

const String kCycleRuleText = '总览条只显示兔子到过的编号（… 表示后面还有多少格，未知）。'
    '乌龟若走出镜头，看底部计数。';

/// 文案：答对后的快慢指针优点讲解。
const String kCycleLessonText =
    '快慢指针（Floyd 判环）有三个本领：\n\n'
    '① 不用知道链表有多长——它不需要"走多远就该停"的预设；\n'
    '② 不用纸笔、不用额外空间去记走过的节点；\n'
    '③ 一定会自己出结果：没环时兔子必撞到结束牌，有环时两针必相遇'
    '——绝不会"一直找下去"。\n\n'
    '彩蛋：相遇之后，把一个指针放回 1 号节点，两个都改成每次走 1 格'
    '再走一遍——再相遇的地方，就是环的入口！';

/// 文案：答错时讲的原理（两种停止事件通用）。
const String kCyclePrincipleText =
    '快慢指针的原理：每按一次「下一步」，兔子比乌龟多走 1 格，'
    '两针的距离就缩短 1。圈的长度有限，距离迟早缩到 0——'
    '所以有环时，相遇是必然的，游戏一定会自己停下来。';

/// 链表主题关 2「龟兔判环」：玩家操作快慢指针，游戏自己停下来，
/// 玩家按看到的现象判断有没有环（方案 A：不告诉玩家链表长度）。
///
/// 玩家唯一操作 = 点「下一步」（兔 +2、龟 +1）。
/// 停止事件只有两种：兔子撞到结束牌（无环的铁证）/
/// 两针相遇（有环的铁证）。停止后只问一个问题：这个链表有环吗？
/// 答对 → 讲快慢指针的优点 → 通关；答错 → 讲原理 → 换一题再试。
class CycleChallengePage extends StatefulWidget {
  const CycleChallengePage({
    super.key,
    required this.level,
    required this.onFinish,
  });

  final Level level;
  final VoidCallback onFinish; // 通关：回地图 + 落库（theme_world_page 提供）

  @override
  State<CycleChallengePage> createState() => _CycleChallengePageState();
}

class _CycleChallengePageState extends State<CycleChallengePage> {
  final Random _rng = Random();

  late CyclePuzzle _puzzle;
  late CycleState _state;
  String _narration = kCycleIntroText;

  @override
  void initState() {
    super.initState();
    _newRound();
  }

  // ── 交互 ─────────────────────────────────────────────

  /// 点「下一步」：推进两针；停下则播报事件，稍后弹提问。
  void _onStep() {
    if (_state.isStopped) return;
    setState(() => _state.step());
    if (_state.isStopped) {
      setState(() => _narration = _eventText);
      // 停留一小会儿，让玩家先看清画面上的相遇金圈/结束牌，再弹提问。
      Timer(const Duration(milliseconds: 700), () {
        if (mounted) _showQuestionDialog();
      });
    }
  }

  /// 回答"有环吗"。
  void _answer(bool saidCycle) {
    // 先关掉提问弹窗（onFinish 里的 pop 关的是栈顶路由，
    // 弹窗不关就会把弹窗当页面关掉——见合并关的同款处理）。
    Navigator.of(context).pop();
    if (saidCycle == _puzzle.hasCycle) {
      _showCorrectDialog();
    } else {
      _showWrongDialog();
    }
  }

  /// 换一题：重新随机生成链表，全部状态归零。
  void _regenerate() {
    setState(_newRound);
  }

  void _newRound() {
    _puzzle = CyclePuzzle.generate(_rng);
    _state = CycleState(_puzzle);
    _narration = kCycleIntroText;
  }

  // ── 文案辅助 ─────────────────────────────────────────

  /// 停止事件的播报语。
  String get _eventText => _state.stop == CycleStop.metEnd
      ? '兔子指针走到了结束牌！'
      : '兔子指针和乌龟指针撞在了一起！';

  String _posName(int pos) => pos < 0 ? '结束牌' : '${pos + 1}号';

  String get _countersText =>
      '乌龟：已走 ${_state.tortSteps} 格 · 在 ${_posName(_state.tortPos)}　　'
      '兔子：已走 ${_state.hareSteps} 格 · 在 ${_posName(_state.harePos)}';

  // ── 弹窗 ─────────────────────────────────────────────

  /// 停止后唯一的提问：这个链表有环吗？
  void _showQuestionDialog() {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('停下来啦！'),
        content: Text(
          '$_eventText\n\n这个链表有环吗？',
          style: const TextStyle(fontSize: 15, height: 1.6),
        ),
        actions: [
          TextButton(
            onPressed: () => _answer(true),
            child: const Text('有环'),
          ),
          TextButton(
            onPressed: () => _answer(false),
            child: const Text('没有环'),
          ),
        ],
      ),
    );
  }

  /// 答对：讲快慢指针的优点，然后通关回地图。
  void _showCorrectDialog() {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('答对啦！'),
        content: const Text(
          kCycleLessonText,
          style: TextStyle(fontSize: 14, height: 1.6),
        ),
        actions: [
          TextButton(
            onPressed: () {
              // 先关弹窗再走通关回调（回主题地图 + 落库）。
              Navigator.of(context).pop();
              widget.onFinish();
            },
            child: const Text('返回地图'),
          ),
        ],
      ),
    );
  }

  /// 答错：针对刚才的停止事件解释"为什么"，然后换一题。
  void _showWrongDialog() {
    final why = _state.stop == CycleStop.metEach
        ? '两针能撞在一起，说明兔子从后面追上并套过了乌龟'
            '——只有绕着圈跑才追得上，所以这条链表有环。'
        : '兔子能一路走到结束牌，说明链表有尽头，走到底就结束了'
            '——所以这条链表没有环。';
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('差一点点！'),
        content: Text(
          '$why\n\n$kCyclePrincipleText',
          style: const TextStyle(fontSize: 14, height: 1.6),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _regenerate();
            },
            child: const Text('换一题再试'),
          ),
        ],
      ),
    );
  }

  // ── 界面零件 ─────────────────────────────────────────

  Widget _narrationBox(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF1EFE8),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: const TextStyle(
            fontSize: 12, height: 1.5, color: Color(0xFF5F5E5A)),
      ),
    );
  }

  /// 发现式总览条：只显示兔子到过的编号，结尾永远是"…"（长度未知）。
  Widget _overviewStrip() {
    final children = <Widget>[];
    for (var i = 0; i <= _state.maxSeen; i++) {
      if (i > 0) {
        children.add(const Text('→',
            style: TextStyle(fontSize: 12, color: Color(0xFF888780))));
      }
      children.add(_chip('${i + 1}号'));
    }
    if (_state.stop == CycleStop.metEnd) {
      children.add(const Text('→',
          style: TextStyle(fontSize: 12, color: Color(0xFF888780))));
      children.add(_chip('结束牌'));
    } else {
      children.add(const SizedBox(width: 4));
      children.add(const Text('…',
          style: TextStyle(fontSize: 14, color: Color(0xFF888780))));
    }
    return SizedBox(
      height: 30,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: children),
      ),
    );
  }

  Widget _chip(String label) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFE6F1FB),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFB5D4F4)),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 12, color: Color(0xFF0C447C)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.level.name)),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 旁白：进关讲解 → 停下时变成事件播报。
            _narrationBox(_narration),
            const SizedBox(height: 6),
            // 操作说明（常驻小字）。
            Text(
              kCycleRuleText,
              style: const TextStyle(
                  fontSize: 11, height: 1.4, color: Color(0xFF8C8172)),
            ),
            const SizedBox(height: 6),
            // 发现式总览条。
            _overviewStrip(),
            const SizedBox(height: 6),
            // 镜头窗口（占满剩余空间，painter 以兔子为中心画）。
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFD6CBB6)),
                ),
                clipBehavior: Clip.antiAlias,
                child: CycleScene(state: _state),
              ),
            ),
            const SizedBox(height: 6),
            // 底部：双计数 + 下一步。
            Row(
              children: [
                Expanded(
                  child: Text(
                    _countersText,
                    style: const TextStyle(
                        fontSize: 12, color: Color(0xFF444441)),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: _state.isStopped ? null : _onStep,
                  child: Text(_state.isStopped ? '已停下' : '下一步 →'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
