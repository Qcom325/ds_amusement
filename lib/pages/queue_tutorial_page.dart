import 'dart:async';

import 'package:flutter/material.dart';

import '../logic/insert_flow.dart';
import '../logic/queue_flow.dart';
import '../widgets/queue_scene.dart';

/// 队列教学关卡（原文件丢失，按幸存代码重建）：
/// 第一页（认识队列）→ 第二页（入队）→ 第三页（出队）。
///
/// 节奏与栈教学完全对齐：每个操作先看演示（点「下一步」逐步走动画），
/// 演示完弹一次提示框，再解锁输入让用户自由尝试；完成一次后
/// 「下一页/完成」亮起。出队完成后点「完成」→ onFinish（落库通关并回地图）。
///
/// 只依赖幸存的三样东西：QueuePhase/QueueFrame/QueueScene、
/// kQueueDemoList/kQueueGuideData/validateQueueData、以及复用的 Line/SpeakerAnchor。
/// 画布动画的字段语义严格按 queue_scene.dart 的 paint() 构造：
///  - appear：新节点在队尾空位上方淡入（appearProgress 0→1）；
///  - enter：新节点从上方滑入队尾空位（enterProgress 0→1）；
///  - leave：队头元素左移淡出、其余整体左移补位（leaveProgress 0→1）。
class QueueTutorialPage extends StatefulWidget {
  const QueueTutorialPage({super.key, required this.onFinish});

  final VoidCallback onFinish;

  @override
  State<QueueTutorialPage> createState() => _QueueTutorialPageState();
}

class _QueueTutorialPageState extends State<QueueTutorialPage> {
  static const List<String> _pageTitles = ['认识队列', '入队', '出队'];
  static const Color _hiCol = Color(0xFF4A90D9);

  int _page = 0; // 0=认识队列 1=入队 2=出队

  late List<String> _base; // 当前队列（下标 0 是队头，last 是队尾）
  QueueFrame _frame = const QueueFrame(
      phase: QueuePhase.init, lines: [], nodes: []);
  bool _guidedDone = false;
  bool _freeTried = false;
  bool _busy = false;
  bool _hintHighlight = false;
  bool _highlightInputs = false;
  bool _awaitingEnter = false; // 入队第 1 步（浮现）已播，等下一步滑入队尾
  String? _pendingData;
  final TextEditingController _dataCtrl =
      TextEditingController(text: kQueueGuideData);

  Timer? _timer;
  Timer? _animTimer;
  int _animEpoch = 0;

  @override
  void initState() {
    super.initState();
    _base = List<String>.from(kQueueDemoList);
    _frame = QueueFrame(
      phase: QueuePhase.init,
      lines: const [
        Line('旁白', '这是一个有 3 个元素的队列：队头在最左边，队尾在最右边。'),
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

  Future<void> _showHint(String message) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _HintDialog(message: message),
    );
  }

  // ── 第一页：认识队列 ────────────────────────────────────────

  void _onIntroNext() async {
    await _showHint('掌握了队列的规则，我们先来试试入队吧。');
    if (!mounted) return;
    setState(() {
      _page = 1;
      _hintHighlight = true;
      _highlightInputs = true;
    });
  }

  // ── 第二页：入队 ───────────────────────────────────────────

  void _onEnqueueMain() {
    if (_awaitingEnter) {
      _enterTail();
      return;
    }
    if (!_guidedDone) {
      _startAppear(kQueueGuideData);
      return;
    }
    final error = validateQueueData(_dataCtrl.text);
    if (error != null) {
      _animEpoch++;
      setState(() {
        _frame = QueueFrame(
          phase: QueuePhase.init,
          nodes: _base,
          lines: [Line('旁白', error)],
        );
      });
      return;
    }
    _startAppear(_dataCtrl.text.trim());
  }

  void _startAppear(String data) {
    setState(() {
      _busy = true;
      _hintHighlight = false;
      _highlightInputs = false;
      _pendingData = data;
    });
    const lines = [
      Line('新元素', '你好，我是新元素，想从队尾排队进来。',
          anchor: SpeakerAnchor.newNode),
    ];
    _animateValue(2400, (t) {
      setState(() {
        _frame = QueueFrame(
          phase: QueuePhase.appear,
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

  void _enterTail() {
    setState(() {
      _busy = true;
      _hintHighlight = false;
    });
    final data = _pendingData!;
    const lines = [
      Line('新元素', '队列只能从队尾进，慢慢地滑到队尾去。',
          anchor: SpeakerAnchor.newNode),
    ];
    _animateValue(2400, (t) {
      setState(() {
        _frame = QueueFrame(
          phase: QueuePhase.enter,
          nodes: _base,
          floating: data,
          enterProgress: t,
          lines: lines,
        );
      });
    }, onDone: _submitEnqueue);
  }

  void _submitEnqueue() {
    _animEpoch++;
    final wasGuided = !_guidedDone;
    setState(() {
      _base = [..._base, _pendingData!];
      _pendingData = null;
      _awaitingEnter = false;
      _frame = QueueFrame(
        phase: QueuePhase.init,
        nodes: _base,
        lines: [
          Line('旁白',
              '新元素「${_base.last}」已经排到队尾，现在队列有 ${_base.length} 个元素。'),
        ],
      );
      _guidedDone = true;
      _freeTried = true;
      _busy = false;
    });
    if (wasGuided) {
      _showHint('看明白了吗？下面你也来试试入队：输入数据，点「入队」。');
    }
  }

  // ── 第三页：出队 ───────────────────────────────────────────

  void _goDequeuePage() {
    setState(() {
      _page = 2;
      _guidedDone = false;
      _freeTried = false;
      _busy = false;
      _awaitingEnter = false;
      _pendingData = null;
      _hintHighlight = true;
      _base = List<String>.from(kQueueDemoList);
      _frame = QueueFrame(
        phase: QueuePhase.init,
        nodes: _base,
        lines: const [
          Line('旁白', '出队练习开始：队头是排在最前面的「8」，它要第一个离开。'),
        ],
      );
    });
  }

  void _dequeueOnce({required bool guided}) {
    if (_base.isEmpty) {
      _animEpoch++;
      setState(() {
        _frame = QueueFrame(
          phase: QueuePhase.init,
          nodes: _base,
          lines: const [Line('旁白', '队列已经空啦，没有元素可以出队。')],
        );
      });
      return;
    }
    setState(() {
      _busy = true;
      _hintHighlight = false;
    });
    const lines = [
      Line('队头元素', '队列删除只能从队头删，我先走啦。',
          anchor: SpeakerAnchor.node, anchorIndex: 0),
    ];
    _animateValue(2400, (t) {
      setState(() {
        _frame = QueueFrame(
          phase: QueuePhase.leave,
          nodes: _base,
          leaveProgress: t,
          highlightNode: 0,
          lines: lines,
        );
      });
    }, onDone: () {
      _animEpoch++;
      final wasGuided = !_guidedDone;
      final head = _base.removeAt(0);
      setState(() {
        _frame = QueueFrame(
          phase: QueuePhase.init,
          nodes: _base,
          lines: [
            Line('旁白',
                '「$head」已从队头离开，后面的元素整体向前补了一位，队尾不变。'),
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
        _showHint('看明白了吗？下面你也来试试出队：点「出队」按钮。');
      }
    });
  }

  // ── 界面 ────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    switch (_page) {
      case 0:
        return _buildIntro();
      case 1:
        return _buildEnqueue();
      default:
        return _buildDequeue();
    }
  }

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
                color: i == _page ? Colors.white : const Color(0xFF8C8172),
              ),
            ),
          ),
      ],
    );
  }

  Widget _canvas(QueueFrame frame) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFDF6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD6CBB6)),
      ),
      child: Center(child: QueueScene(frame: frame)),
    );
  }

  Widget _narrationBox(String text) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF1EFE8),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text,
          style: const TextStyle(
              fontSize: 13, height: 1.5, color: Color(0xFF5F5E5A))),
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

  String get _stepText {
    if (_page == 1) {
      switch (_frame.phase) {
        case QueuePhase.appear:
          return '入队：新元素浮现';
        case QueuePhase.enter:
          return '入队：滑入队尾';
        default:
          return _awaitingEnter ? '入队：等待滑入队尾' : '入队：准备开始';
      }
    }
    if (_page == 2) {
      return _frame.phase == QueuePhase.leave ? '出队：队头离开' : '出队：准备开始';
    }
    return '认识队列';
  }

  Widget _buildIntro() {
    return Scaffold(
      appBar: AppBar(title: const Text('教学：队列')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _pageChips(),
            const SizedBox(height: 8),
            _canvas(QueueFrame(
                phase: QueuePhase.init, lines: const [], nodes: _base)),
            const SizedBox(height: 12),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sectionTitle('队列是什么？'),
                    _sectionBody(
                      '队列也是一种存放数据的结构，它的规则是：所有数据排成一队，'
                      '只允许从一端进（叫队尾 rear），从另一端出（叫队头 front）。'
                      '先进去的先出来，这叫先进先出（FIFO）。'
                      '就像排队买票：先来的人先买到票离开，后来的人只能排在队尾。',
                    ),
                    _sectionTitle('队列是一种规则，不是一种容器'),
                    _sectionBody(
                      '"从队尾进、从队头出"只是管理数据的一套规则；真正装数据的'
                      '容器可以有很多种——可以用数组实现，也可以用链表实现。'
                      '同一个规则，多种实现。',
                    ),
                    _sectionTitle('两个基本操作'),
                    _sectionBody(
                      '入队（enqueue）：新元素排到队尾。'
                      '出队（dequeue）：队头元素离开。'
                      '接下来我们就来分别练习这两个操作。',
                    ),
                  ],
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [_mainButton(label: '下一页', onPressed: _onIntroNext)],
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 4),
      child: Text(text,
          style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: Color(0xFF5F5E5A))),
    );
  }

  Widget _sectionBody(String text) {
    return Text(text,
        style: const TextStyle(
            fontSize: 13, height: 1.6, color: Color(0xFF5F5E5A)));
  }

  Widget _buildEnqueue() {
    return Scaffold(
      appBar: AppBar(title: const Text('教学：队列的入队（enqueue）')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _pageChips(),
            const SizedBox(height: 8),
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
                    if (_guidedDone)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: OutlinedButton(
                          onPressed: !_freeTried ? null : _goDequeuePage,
                          child: const Text('下一页'),
                        ),
                      ),
                    _mainButton(
                      label: _awaitingEnter
                          ? '下一步'
                          : (!_guidedDone ? '下一步' : '入队'),
                      onPressed: _onEnqueueMain,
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

  Widget _buildDequeue() {
    return Scaffold(
      appBar: AppBar(title: const Text('教学：队列的出队（dequeue）')),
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
                    if (_guidedDone)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: OutlinedButton(
                          onPressed: !_freeTried ? null : widget.onFinish,
                          child: const Text('完成'),
                        ),
                      ),
                    _mainButton(
                      label: !_guidedDone ? '下一步' : '出队',
                      onPressed: () => _dequeueOnce(guided: !_guidedDone),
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
                      color: _ready ? Colors.grey : Colors.grey.shade400),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
