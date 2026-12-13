import 'dart:async';

import 'package:flutter/material.dart';

import '../logic/insert_flow.dart';
import '../logic/stack_flow.dart';
import '../widgets/stack_scene.dart';

/// 栈教学关卡：第一页（认识栈）→ 第二页（入栈）→ 第三页（出栈）。
///
/// 页与页之间的节奏与链表/队列教学一致：
///   每个操作先看演示（点「下一步」逐步走动画），演示完弹一次提示框，
///   然后解锁输入让用户无限次自由尝试；完成一次后「下一页/完成」亮起。
///   出栈教学完成后点「完成」→ onFinish（落库通关并返回主题地图）。
class StackTutorialPage extends StatefulWidget {
  const StackTutorialPage({super.key, required this.onFinish});

  final VoidCallback onFinish;

  @override
  State<StackTutorialPage> createState() => _StackTutorialPageState();
}

class _StackTutorialPageState extends State<StackTutorialPage> {
  static const List<String> _pageTitles = ['认识栈', '入栈', '出栈'];
  static const Color _hiCol = Color(0xFF4A90D9);

  int _page = 0; // 0=认识栈 1=入栈 2=出栈

  // ── 交互页（1/2）共用状态 ──
  late List<String> _base; // 当前栈（下标 0 是栈底，last 是栈顶）
  StackFrame _frame = const StackFrame(
      phase: StackPhase.init, lines: [], nodes: []);
  bool _guidedDone = false; // 演示走完（走完解锁自由尝试）
  bool _freeTried = false; // 自由尝试完成过一次（亮"下一页/完成"）
  bool _busy = false; // 动画播放中，锁住按钮
  bool _hintHighlight = false; // 高亮主按钮（引导用户点下一步）
  bool _highlightInputs = false; // 开场旁白时高亮 data 输入框
  bool _awaitingEnter = false; // 入栈第 1 步（浮现）已播，等点下一步滑入栈顶
  String? _pendingData; // 正在入栈的数据（appear 捕获，enter 使用）
  final TextEditingController _dataCtrl =
      TextEditingController(text: kStackGuideData);

  // 动画 timer 管理与链表/队列页同一套：动画 timer 必须被持有，并绑定
  // "世代号"，分镜推进 / 页面切换时旧动画立刻失效，绝不拿已提交的数据重画旧帧。
  Timer? _timer;
  Timer? _animTimer;
  int _animEpoch = 0;

  @override
  void initState() {
    super.initState();
    _base = List<String>.from(kStackDemoList);
    _frame = StackFrame(
      phase: StackPhase.init,
      lines: const [
        Line('旁白', '这是一个有 3 个元素的栈：栈顶在最上面，栈底在最下面。'),
      ],
      nodes: _base,
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _animTimer?.cancel();
    _dataCtrl.dispose();
    super.dispose();
  }

  // ── 通用工具 ──────────────────────────────────────────────

  /// 数值动画：durationMs 内 0→1 progress；timer 存 _animTimer 并绑定
  /// _animEpoch，世代变了或页面销毁时自毁，绝不再 setState。
  void _animateValue(
    int durationMs,
    void Function(double t) onTick, {
    VoidCallback? onDone,
  }) {
    _animTimer?.cancel();
    _timer?.cancel();
    final epoch = ++_animEpoch;
    final start = DateTime.now();
    _animTimer = Timer.periodic(const Duration(milliseconds: 30), (timer) {
      if (epoch != _animEpoch || !mounted) {
        timer.cancel();
        return;
      }
      final t = (DateTime.now().difference(start).inMilliseconds / durationMs)
          .clamp(0.0, 1.0);
      onTick(t);
      if (t >= 1) {
        timer.cancel();
        _animTimer = null;
        onDone?.call();
      }
    });
  }

  /// 可点击消失的提示框（1 秒内点击无效），与链表/队列教学同一交互。
  Future<void> _showHint(String message) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _HintDialog(message: message),
    );
  }

  // ── 第一页：认识栈 ────────────────────────────────────────

  void _onIntroNext() async {
    await _showHint('掌握了栈的规则，我们先来试试入栈吧。');
    if (!mounted) return;
    setState(() {
      _page = 1;
      _hintHighlight = true;
      _highlightInputs = true;
    });
  }

  // ── 第二页：入栈 ─────────────────────────────────────────

  /// 点主按钮（演示期 = 下一步走浮现；自由期 = 入栈开始一次尝试）。
  void _onPushMain() {
    if (_awaitingEnter) {
      _enterTop();
      return;
    }
    if (!_guidedDone) {
      _startAppear(kStackGuideData); // 演示：固定数据
    } else {
      final error = validateStackData(_dataCtrl.text);
      if (error != null) {
        _animEpoch++;
        setState(() {
          _frame = StackFrame(
            phase: StackPhase.init,
            nodes: _base,
            lines: [Line('旁白', error)],
          );
        });
        return;
      }
      _startAppear(_dataCtrl.text.trim());
    }
  }

  /// 入栈第 1 步：新节点在「栈的左侧」浮现（画布据 phase 自动放左边），
  /// 说"hello，我是新节点。"。此时栈顶指针不动，仍指着原来的栈顶。
  void _startAppear(String data) {
    setState(() {
      _busy = true;
      _hintHighlight = false;
      _highlightInputs = false;
      _pendingData = data;
    });
    const lines = [
      Line('新节点', 'hello，我是新节点。', anchor: SpeakerAnchor.newNode),
    ];
    _animateValue(3000, (t) {
      setState(() {
        _frame = StackFrame(
          phase: StackPhase.appear,
          nodes: _base,
          floating: data,
          appearProgress: t,
          lines: lines,
        );
      });
    }, onDone: () {
      setState(() {
        _awaitingEnter = true;
        _busy = false;
        _hintHighlight = true;
      });
    });
  }

  /// 入栈第 2 步：一次「下一步」里连续做两件事——
  /// 前半段栈顶指针上移一格（让出新的栈顶位置），后半段新节点从左侧
  /// 水平滑进那个空位。台词气泡全程不变。
  void _enterTop() {
    setState(() {
      _busy = true;
      _hintHighlight = false;
    });
    final data = _pendingData!;
    final lines = [
      Line('新节点', '在栈中，新节点只能从栈顶进入。',
          anchor: SpeakerAnchor.newNode),
    ];
    _animateValue(3000, (t) {
      // 前 40%：只推栈顶指针上移（topPointer 0→1），节点仍留在左侧；
      // 后 60%：指针停在新位置，只推节点滑入（enterProgress 0→1）。
      final pointer = (t / 0.4).clamp(0.0, 1.0);
      final enter = ((t - 0.4) / 0.6).clamp(0.0, 1.0);
      setState(() {
        _frame = StackFrame(
          phase: StackPhase.enter,
          nodes: _base,
          floating: data,
          topPointer: pointer,
          enterProgress: enter,
          lines: lines,
        );
      });
    }, onDone: _submitPush);
  }

  /// 提交：新元素真正加入栈顶，回到常规画面。
  void _submitPush() {
    _animEpoch++;
    final wasGuided = !_guidedDone;
    setState(() {
      _base = [..._base, _pendingData!];
      _pendingData = null;
      _awaitingEnter = false;
      _frame = StackFrame(
        phase: StackPhase.init,
        nodes: _base,
        lines: [
          Line('旁白',
              '新元素「${_base.last}」已压到栈顶，现在栈有 ${_base.length} 个元素。'),
        ],
      );
      _guidedDone = true;
      _freeTried = true;
      _busy = false;
    });
    if (wasGuided) {
      _showHint('看明白了吗？下面你也来试试入栈吧：输入数据，点「入栈」。');
    }
  }

  // ── 第三页：出栈 ─────────────────────────────────────────

  /// 从第二页切过来：重置为一个全新的初始栈（每个操作独立练习）。
  void _goPopPage() {
    setState(() {
      _page = 2;
      _guidedDone = false;
      _freeTried = false;
      _busy = false;
      _awaitingEnter = false;
      _pendingData = null;
      _hintHighlight = true;
      _base = List<String>.from(kStackDemoList);
      _frame = StackFrame(
        phase: StackPhase.init,
        nodes: _base,
        lines: const [
          Line('旁白', '出栈练习开始：这还是一个有 3 个元素的栈，栈顶是最晚来的「42」。'),
        ],
      );
    });
  }

  /// 出栈（演示与自由尝试共用）：一次点击里连续做两件事——
  /// 前半段栈顶指针先下移一格，后半段栈顶元素再向上滑出淡出；
  /// 其余元素不动，台词气泡不变。栈空时旁白提示。
  void _popOnce({required bool guided}) {
    if (_base.isEmpty) {
      _animEpoch++;
      setState(() {
        _frame = StackFrame(
          phase: StackPhase.init,
          nodes: _base,
          lines: const [Line('旁白', '栈已经空啦，没有元素可以出栈。')],
        );
      });
      return;
    }
    setState(() {
      _busy = true;
      _hintHighlight = false;
    });
    final lines = [
      Line('栈顶元素', '栈删除节点只能从栈顶删除。',
          anchor: SpeakerAnchor.node, anchorIndex: _base.length - 1),
    ];
    _animateValue(3000, (t) {
      // 前 40%：只推栈顶指针下移（topPointer 0→1），节点还在原位；
      // 后 60%：指针停在下方，只推节点上滑淡出（leaveProgress 0→1）。
      final pointer = (t / 0.4).clamp(0.0, 1.0);
      final leave = ((t - 0.4) / 0.6).clamp(0.0, 1.0);
      setState(() {
        _frame = StackFrame(
          phase: StackPhase.leave,
          nodes: _base,
          topPointer: pointer,
          leaveProgress: leave,
          lines: lines,
        );
      });
    }, onDone: () {
      _animEpoch++;
      final wasGuided = !_guidedDone;
      final top = _base.removeLast();
      setState(() {
        _frame = StackFrame(
          phase: StackPhase.init,
          nodes: _base,
          lines: [
            Line('旁白',
                '「$top」已从栈顶离开。注意看：剩下的元素都留在原地，不用补位。'),
          ],
        );
        if (guided) {
          _guidedDone = true;
          _hintHighlight = true;
        }
        _freeTried = true;
        _busy = false;
      });
      if (wasGuided) {
        _showHint('看明白了吗？下面你也来试试出栈吧：点「出栈」按钮。');
      }
    });
  }

  // ── 界面 ────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    switch (_page) {
      case 0:
        return _buildIntro();
      case 1:
        return _buildPush();
      default:
        return _buildPop();
    }
  }

  /// 页码指示：认识栈 → 入栈 → 出栈（纯指示，不可点，与链表关卡 chip 一致）。
  Widget _pageChips() {
    return Row(
      children: [
        for (var i = 0; i < _pageTitles.length; i++)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(_pageTitles[i]),
              selected: i == _page,
              onSelected: (_) {},
              selectedColor: _hiCol,
              labelStyle: TextStyle(
                color:
                    i == _page ? Colors.white : const Color(0xFF8C8172),
              ),
            ),
          ),
      ],
    );
  }

  /// 动画画布（带边框容器，与队列页一致；栈纵向生长，套一层纵向滚动）。
  /// [reserveTop] 为 false 时用紧凑画布（不预留入栈空位与大气泡区），
  /// 专给「认识栈」静态展示页用，把高度让给下方的文字。
  Widget _canvas(StackFrame frame, {bool reserveTop = true}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFDF6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD6CBB6)),
      ),
      child: SingleChildScrollView(
        child: Center(
            child: StackScene(frame: frame, reserveTop: reserveTop)),
      ),
    );
  }

  /// 旁白框（角色气泡画在画布里，只有旁白放这里）。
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

  Widget _narrationColumn() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final line in _frame.lines)
          if (line.speaker == '旁白') _narrationBox(line.text),
      ],
    );
  }

  /// 参数输入框：highlight 为 true 时加醒目边框。
  Widget _paramField({required bool highlight}) {
    return SizedBox(
      width: 110,
      child: TextField(
        controller: _dataCtrl,
        enabled: _guidedDone,
        decoration: InputDecoration(
          isDense: true,
          border: OutlineInputBorder(
            borderSide: BorderSide(
              color: highlight ? _hiCol : const Color(0xFFB4AB99),
              width: highlight ? 2.5 : 1,
            ),
          ),
        ),
      ),
    );
  }

  Widget _mainButton({
    required String label,
    required VoidCallback onPressed,
  }) {
    return ElevatedButton(
      onPressed: _busy ? null : onPressed,
      style: _hintHighlight && !_busy
          ? ElevatedButton.styleFrom(
              backgroundColor: _hiCol, foregroundColor: Colors.white)
          : null,
      child: Text(label),
    );
  }

  /// 步骤文字（画面左下角）。
  String get _stepText {
    if (_page == 1) {
      switch (_frame.phase) {
        case StackPhase.appear:
          return '入栈：新节点出现';
        case StackPhase.enter:
          return '入栈：压入栈顶';
        default:
          return _awaitingEnter ? '入栈：等待压入栈顶' : '入栈：准备开始';
      }
    }
    if (_page == 2) {
      switch (_frame.phase) {
        case StackPhase.leave:
          return '出栈：栈顶离开';
        default:
          return '出栈：准备开始';
      }
    }
    return '认识栈';
  }

  // ── 第一页布局 ──

  Widget _buildIntro() {
    return Scaffold(
      appBar: AppBar(title: const Text('教学：栈')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _pageChips(),
            const SizedBox(height: 8),
            // 认识栈是静态展示：紧凑画布不预留入栈空位，上方不再空一大块，
            // 省下的高度由下面的 Expanded 文字区吃掉。
            _canvas(
              StackFrame(phase: StackPhase.init, lines: const [], nodes: _base),
              reserveTop: false,
            ),
            const SizedBox(height: 12),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sectionTitle('栈是什么？'),
                    _sectionBody(
                      '栈也是一种存放数据的结构，它的规则比队列还要"死心眼"：'
                      '所有数据叠成一摞，只允许从同一端进出——这一端叫栈顶（top），'
                      '另一端叫栈底（bottom）。最后放进去的，必须最先拿出来，'
                      '这叫后进先出（LIFO）。就像叠盘子：洗好的盘子只能摞在最上面，'
                      '拿的时候也只能先拿最上面的那个。',
                    ),
                    _sectionTitle('栈是一种规则，不是一种容器'),
                    _sectionBody(
                      '"叠成一摞、只从顶上进出"只是管理数据的一套规则；真正装数据的'
                      '容器可以有很多种——可以用数组实现，也可以用我们在链表世界'
                      '学过的链表来实现。和队列一样：同一个规则，多种实现。',
                    ),
                    _sectionTitle('两个基本操作'),
                    _sectionBody(
                      '入栈（push）：新元素放到栈顶，也叫"压栈"。'
                      '出栈（pop）：栈顶的元素离开，也叫"弹栈"。'
                      '接下来我们就来分别练习这两个操作。',
                    ),
                  ],
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _mainButton(label: '下一页', onPressed: _onIntroNext),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 4),
      child: Text(
        text,
        style: const TextStyle(
            fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF5F5E5A)),
      ),
    );
  }

  Widget _sectionBody(String text) {
    return Text(
      text,
      style: const TextStyle(
          fontSize: 13, height: 1.6, color: Color(0xFF5F5E5A)),
    );
  }

  // ── 第二页布局 ──

  Widget _buildPush() {
    return Scaffold(
      appBar: AppBar(title: const Text('教学：栈的入栈（push）')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _pageChips(),
            const SizedBox(height: 8),
            // 数据输入：演示进行中锁定；演示走完解锁给用户自由填。
            Opacity(
              opacity: !_guidedDone ? 0.55 : 1.0,
              child: Row(
                children: [
                  const Text('数据 data', style: TextStyle(fontSize: 14)),
                  const SizedBox(width: 8),
                  _paramField(highlight: _highlightInputs),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Expanded(child: _canvas(_frame)),
            _narrationColumn(),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(_stepText,
                    style: const TextStyle(
                        fontSize: 13, color: Color(0xFF8C8172))),
                Row(
                  children: [
                    // 下一页：演示走完显示，完成一次自由尝试后亮起。
                    if (_guidedDone)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: OutlinedButton(
                          onPressed: !_freeTried ? null : _goPopPage,
                          child: const Text('下一页'),
                        ),
                      ),
                    _mainButton(
                      label: _awaitingEnter
                          ? '下一步'
                          : (!_guidedDone ? '下一步' : '入栈'),
                      onPressed: _onPushMain,
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── 第三页布局 ──

  Widget _buildPop() {
    return Scaffold(
      appBar: AppBar(title: const Text('教学：栈的出栈（pop）')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _pageChips(),
            const SizedBox(height: 8),
            Expanded(child: _canvas(_frame)),
            _narrationColumn(),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(_stepText,
                    style: const TextStyle(
                        fontSize: 13, color: Color(0xFF8C8172))),
                Row(
                  children: [
                    // 完成：演示走完显示，完成一次自由尝试后亮起；
                    // 点击走 onFinish（落库通关并回主题地图）。
                    if (_guidedDone)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: OutlinedButton(
                          onPressed: !_freeTried ? null : widget.onFinish,
                          child: const Text('完成'),
                        ),
                      ),
                    _mainButton(
                      label: !_guidedDone ? '下一步' : '出栈',
                      onPressed: () => _popOnce(guided: !_guidedDone),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 可点击消失的提示框：1 秒内点击无效，1 秒后点任意处消失
/// （与链表/队列教学的提示框同一交互，独立实现一份避免跨文件暴露私有类）。
class _HintDialog extends StatefulWidget {
  const _HintDialog({required this.message});
  final String message;

  @override
  State<_HintDialog> createState() => _HintDialogState();
}

class _HintDialogState extends State<_HintDialog> {
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    Timer(const Duration(seconds: 1), () {
      if (mounted) setState(() => _ready = true);
    });
  }

  void _close() {
    if (_ready && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _close,
      child: Container(
        color: Colors.black26,
        alignment: Alignment.center,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lightbulb_outline,
                    size: 32, color: Colors.amber),
                const SizedBox(height: 12),
                SizedBox(
                  width: 280,
                  child: Text(
                    widget.message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 15, height: 1.6),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  _ready ? '点击任意处继续' : '请稍候…',
                  style: TextStyle(
                      fontSize: 12,
                      color:
                          _ready ? Colors.grey : Colors.grey.shade400),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
