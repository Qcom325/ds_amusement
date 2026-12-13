import 'dart:async';

import 'package:flutter/material.dart';

import '../logic/merge_flow.dart';
import '../models/level.dart';
import '../widgets/merge_scene.dart';

/// 链表主题关 1「双链合一」：合并两条有序链表。
///
/// 玩家唯一操作 = 两段式点击：
///  1. 点一个「指针」（指南针标签 / 节点右半格）选中它；
///  2. 点一个「目标」（数字格 / 结束牌）让它改指过去。
/// 三条限制规则在点击时即时判定：目标须正被指着（规则 A）、
/// 改指向不得让节点悬空（规则 B，弹窗+自动撤销）、不许指向自己（规则 C）。
/// 点「完成」依次检查：合法 → 完整 → 有序，错哪条说哪条。
class MergeChallengePage extends StatefulWidget {
  const MergeChallengePage({
    super.key,
    required this.level,
    required this.onFinish,
  });

  final Level level;
  final VoidCallback onFinish; // 通关：回地图 + 落库（theme_world_page 提供）

  @override
  State<MergeChallengePage> createState() => _MergeChallengePageState();
}

class _MergeChallengePageState extends State<MergeChallengePage> {
  MergeState _state = MergeState.initial();
  PointerRef? _armed;
  PointerRef? _flash;
  Timer? _flashTimer;
  String _narration = kMergeTaskText;

  /// 各类错误的累计次数（同类错误第 2 次起，旁白追加更明确的规则解释）。
  final Map<String, int> _mistakes = {};

  @override
  void dispose() {
    _flashTimer?.cancel();
    super.dispose();
  }

  // ── 交互 ─────────────────────────────────────────────

  void _onCanvasTap(Offset pos) {
    // 1. 点中指针 → 选中它（换选也允许）。
    final p = MergeScene.pointerAt(pos);
    if (p != null) {
      setState(() {
        _armed = p;
        _narration = '已选中${_pointerName(p)}，再点一个数字格（或结束牌）作为新目标。';
      });
      return;
    }
    // 2. 没选中指针时点空白 / 数字格：无事发生（数字格只在选中后才是目标）。
    if (_armed == null) return;
    // 3. 选中状态下点目标 → 尝试改指向。
    final target = MergeScene.targetAt(pos);
    if (target == null) {
      // 点到空白处：取消选择。
      setState(() {
        _armed = null;
        _narration = '取消选择。先点一个指针，再点目标。';
      });
      return;
    }
    _tryRetarget(target);
  }

  void _tryRetarget(int target) {
    final p = _armed!;
    final old = _state.targetOf(p);

    // 指回原处：视为无操作。
    if (target == old) {
      setState(() {
        _armed = null;
        _narration = '它本来就指着那里，没有变化。';
      });
      return;
    }
    // 规则 C：节点不许指向自己（会在原地打转）。
    if (p.isNext && target == p.node) {
      _bumpMistake('self', '不能指向自己哦——链会在原地打转。',
          '（每个节点的指针应该牵着「下一个」节点，而不是自己。）');
      return;
    }
    // 规则 A：目标必须正被至少一个指针指着（结束牌永远是合法目标）。
    if (target != MergeState.endMarker && _state.inDegree(target) == 0) {
      _bumpMistake('ruleA', '它还悬在半空呢，先让某个指针牵住它。',
          '（规则：只有正在被指针指着的节点，才能作为目标——悬空的节点是找不到的。）');
      return;
    }
    // 规则 B（悬空保护）：改指向后，原目标若失去所有指针 → 弹窗 + 自动撤销。
    // 先改、再查、不行就撤——这样 inDegree 用的是改完后的真实状态。
    _state.setPointer(p, target);
    if (old != MergeState.endMarker && _state.inDegree(old) == 0) {
      _state.setPointer(p, old); // 撤销
      _showDanglingDialog(old);
      return;
    }
    // 改成功：短暂高亮新箭头。
    setState(() {
      _armed = null;
      _flash = p;
      _narration = '${_pointerName(p)}改好了，现在指向${_targetName(target)}。';
    });
    _flashTimer?.cancel();
    _flashTimer = Timer(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _flash = null);
    });
  }

  /// 记一次同类错误；第 2 次起旁白追加更明确的解释。
  void _bumpMistake(String key, String msg, String detail) {
    final n = (_mistakes[key] ?? 0) + 1;
    _mistakes[key] = n;
    setState(() => _narration = n >= 2 ? '$msg$detail' : msg);
  }

  /// 悬空弹窗：节点居中放大 + 台词；点掉后继续玩（这一步已自动撤销）。
  void _showDanglingDialog(int nodeIdx) {
    final value = MergeState.values[nodeIdx];
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 被抛下的节点居中放大
            Container(
              width: 96,
              height: 60,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFFECF5E4),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF7FA35A), width: 2.5),
              ),
              child: Text(
                '$value',
                style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF7FA35A)),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              '没有『指南针』指向我，你永远找不到我啦！',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, height: 1.5),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('好吧，撤销这一步'),
          ),
        ],
      ),
    ).then((_) {
      if (mounted) {
        setState(() {
          _armed = null;
          _narration = '已撤销这一步：那样改会让节点 $value 悬空。'
              '可以先让接手的指针牵住它，再松开原来那条。';
        });
      }
    });
  }

  // ── 完成检查 ─────────────────────────────────────────

  void _onFinishCheck() {
    final failed = firstFailedCheck(_state);
    if (failed == null) {
      _showSuccess();
      return;
    }
    if (failed == MergeCheck.legal) {
      setState(() {
        _narration = '现在不是一个链表哦——一个链表应该从「结果」指南针出发，'
            '一个牵一个，最后停在结束牌上（中途不能绕圈）。';
      });
    } else if (failed == MergeCheck.complete) {
      final path = _state.resultChain() ?? const <int>[];
      final missing = MergeState.nodeCount - path.length;
      setState(() => _narration = '还有 $missing 个节点没上链哦。');
    } else {
      setState(() => _narration = '链表还不是从小到大排序的哦。');
    }
  }

  void _showSuccess() {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('成功啦！'),
        content: const Text('两条链合成了新的一条：从「结果」出发，'
            '从小到大，一个不少，最后停在结束牌上。'),
        actions: [
          TextButton(
            onPressed: () {
              // 先关掉这个弹窗（否则 onFinish 里的 pop 会把弹窗当页面关掉），
              // 再走通关回调：回主题地图 + 落库。
              Navigator.of(context).pop();
              widget.onFinish();
            },
            child: const Text('太好了'),
          ),
        ],
      ),
    );
  }

  void _reset() {
    setState(() {
      _state = MergeState.initial();
      _armed = null;
      _flash = null;
      _narration = kMergeTaskText;
    });
  }

  // ── 名字（旁白里用） ─────────────────────────────────

  String _pointerName(PointerRef p) {
    if (p.isNext) return '节点${MergeState.values[p.node]}的指针';
    return switch (p.compass) {
      Compass.a => '「A头」指南针',
      Compass.b => '「B头」指南针',
      Compass.result => '「结果」指南针',
    };
  }

  String _targetName(int target) => target == MergeState.endMarker
      ? '结束牌'
      : '节点${MergeState.values[target]}';

  // ── 界面 ─────────────────────────────────────────────

  Widget _narrationBox(String text) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF1EFE8),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: const TextStyle(
            fontSize: 13, height: 1.5, color: Color(0xFF5F5E5A)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.level.name)),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 动画/交互画布
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFDF6),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFD6CBB6)),
              ),
              child: MergeScene(
                state: _state,
                armed: _armed,
                flash: _flash,
                onTap: _onCanvasTap,
              ),
            ),
            const SizedBox(height: 8),
            // 操作说明（常驻小字）
            Text(
              kMergeRuleText,
              style: const TextStyle(
                  fontSize: 12, height: 1.4, color: Color(0xFF8C8172)),
            ),
            const SizedBox(height: 8),
            // 旁白
            _narrationBox(_narration),
            const Spacer(),
            // 底部：重置本题 + 完成检查
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                OutlinedButton(
                  onPressed: _reset,
                  child: const Text('重置本题'),
                ),
                ElevatedButton(
                  onPressed: _onFinishCheck,
                  child: const Text('完成'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
