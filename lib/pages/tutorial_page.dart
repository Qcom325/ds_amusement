import 'dart:async';

import 'package:flutter/material.dart';

import '../logic/insert_flow.dart';
import '../models/level.dart';
import '../widgets/linked_list_scene.dart';
import 'definition_page.dart';

/// 教学关卡总入口：第一页（认识链表）→ 提示框 → 第二页（增操作）。
class TutorialPage extends StatefulWidget {
  const TutorialPage({
    super.key,
    required this.level,
    required this.onFinish,
  });

  final Level level;
  final VoidCallback onFinish;

  @override
  State<TutorialPage> createState() => _TutorialPageState();
}

class _TutorialPageState extends State<TutorialPage> {
  int _page = 0; // 0=定义页, 1=增操作页

  @override
  Widget build(BuildContext context) {
    if (_page == 0) {
      return DefinitionPage(onNext: _onDefinitionDone);
    }
    return _InsertLesson(
      guided: true,
      onGuidedFinished: widget.onFinish,
    );
  }

  /// 第一页看完 → 弹提示框（1 秒后可点任意处消失）→ 进第二页。
  Future<void> _onDefinitionDone() async {
    await _showHint(
      context,
      '现在，你知道了链表由节点构成，节点由数据部分和指针部分构成。'
      '下面我们来看看一个节点想要加入一个链表该怎么办吧。',
    );
    if (!mounted) return;
    setState(() => _page = 1);
  }
}

/// 可点击消失的提示框：1 秒内点击无效，1 秒后点任意处消失。
Future<void> _showHint(BuildContext context, String message) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => _HintDialog(message: message),
  );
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
    // 铺满屏幕的透明层，点击任意处尝试关闭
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
                const Icon(Icons.lightbulb_outline, size: 32, color: Colors.amber),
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
                  style: TextStyle(fontSize: 12, color: _ready ? Colors.grey : Colors.grey.shade400),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 第二页：增操作的交互与动画。
class _InsertLesson extends StatefulWidget {
  const _InsertLesson({required this.guided, required this.onGuidedFinished});

  /// 引导模式：锁定输入、固定 index=2/data=12、高亮下一步，走完弹提示。
  final bool guided;
  final VoidCallback onGuidedFinished;

  @override
  State<_InsertLesson> createState() => _InsertLessonState();
}

class _InsertLessonState extends State<_InsertLesson> {
  final TextEditingController _indexCtrl = TextEditingController(text: '2');
  final TextEditingController _dataCtrl = TextEditingController(text: '12');

  late List<int> _base; // 当前主链值
  InsertFrame _frame = InsertFrame(
    phase: InsertPhase.init,
    lines: const [Line('旁白', '这是一个有 3 个节点的链表，head 指向第一个节点。')],
    nodes: const [10, 20, 30],
  );

  int _lesson = 0; // 当前关卡：0查 1改 2增（对应 kLessons）
  bool _freeTried = false; // 自由模式是否已完成一次尝试（亮起"下一关"）
  bool _busy = false; // 动画播放中：锁住"下一步"
  bool _hintHighlight = false; // 引导模式：高亮"下一步"
  bool _highlightInputs = false; // 开场旁白时高亮 index/data 输入框
  bool _guidedDone = false; // 引导演示是否已走完（走完解锁输入让用户自由试）
  Timer? _timer;
  // 数值动画（淡出 / 左移 / 箭头生长）用的周期 timer，必须与分镜切换用的
  // _timer 分开管理：以前它创建后无人持有，帧序列进入"提交帧"时取消不掉，
  // 迟到的最后一个 tick 会拿"已经提交（删过节点）的链表"重画动画帧，
  // 于是旧下标 removeIndex 指向了不该删的节点 → 画面凭空少一个节点。
  Timer? _animTimer;
  // 动画世代号：每进入一个分镜 +1。tick 发现世代已变就自毁且绝不 setState。
  int _animEpoch = 0;

  @override
  void initState() {
    super.initState();
    _base = List<int>.from(kDemoList);
    _applyLessonStart();
  }

  /// 进入某关（含初始）：设定演示参数、开场旁白、高亮下一步与输入框。
  void _applyLessonStart() {
    final def = _lessonDef;
    _indexCtrl.text = '${def.guideIndex}';
    _dataCtrl.text = '${def.guideData}';
    _guidedDone = false;
    _freeTried = false;
    _busy = false;
    _hintHighlight = true;
    _highlightInputs = true;
    final String opening;
    switch (def.type) {
      case LessonType.search:
        opening = '试试看，找找第${def.guideIndex}个节点的数据是什么？';
        break;
      case LessonType.update:
        opening = '试试看，把第${def.guideIndex}个节点的数据改成${def.guideData}，'
            '要先找到第${def.guideIndex}个节点。';
        break;
      case LessonType.insert:
        opening = '我们试着在第二个位置，插入一个数据是 ${def.guideData} 的节点。';
        break;
      case LessonType.delete:
        opening = '试试看，把第${def.guideIndex}个节点删掉，要先找到它。';
        break;
    }
    _frame = InsertFrame(
      phase: InsertPhase.init,
      lines: [Line('旁白', opening)],
      nodes: _base,
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _animTimer?.cancel();
    _indexCtrl.dispose();
    _dataCtrl.dispose();
    super.dispose();
  }

  bool get _isDone => _frame.phase == InsertPhase.done;

  /// 用户点"下一步"：根据当前关卡和阶段推进。
  void _onNext() {
    if (_busy) return; // 动画中不可点
    switch (_type) {
      case LessonType.search:
        _onNextSearch();
        break;
      case LessonType.update:
        _onNextUpdate();
        break;
      case LessonType.insert:
        _onNextInsert();
        break;
      case LessonType.delete:
        _onNextDelete();
        break;
    }
  }

  void _onNextDelete() {
    switch (_frame.phase) {
      case InsertPhase.init:
        _stepDeleteWalk();
        break;
      case InsertPhase.walk:
        // 数完位置后点下一步：删最后一个节点走简化流程（指针不再指向它 →
        // 它自己消失即结束），其余节点走"跳指 → 我走啦 → 左移补齐"。
        if (_readParams().index == _base.length) {
          _stepDeleteFadeLast();
        } else {
          _stepDeleteSkip();
        }
        break;
      case InsertPhase.remove:
        // 跳指(stage1)播完 -> "我走啦"淡出(stage2) -> 左移补齐(stage3)，
        // 每步结束都要点"下一步"再继续。
        if (_frame.removeStage <= 1) {
          _stepDeleteFade();
        } else if (_frame.removeStage == 2) {
          _stepDeleteSlide();
        }
        break;
      default:
        break; // remove 播完已回 init，形成闭环
    }
  }

  void _onNextSearch() {
    switch (_frame.phase) {
      case InsertPhase.init:
        _stepSearchWalk();
        break;
      case InsertPhase.walk:
        _stepSearchFound();
        break;
      default:
        break; // found/update 播完已回 init，形成闭环
    }
  }

  void _onNextUpdate() {
    switch (_frame.phase) {
      case InsertPhase.init:
        _stepUpdateWalk();
        break;
      case InsertPhase.walk:
        _stepUpdateFound();
        break;
      case InsertPhase.update:
        _stepUpdateChange();
        break;
      default:
        break;
    }
  }

  void _onNextInsert() {
    switch (_frame.phase) {
      case InsertPhase.init:
        _stepAppear();
        break;
      case InsertPhase.appear:
        _stepWalk();
        break;
      case InsertPhase.walk:
        _stepPoint();
        break;
      case InsertPhase.point:
        _stepInsert();
        break;
      default:
        break; // insert 播完已回 init，形成闭环
    }
  }

  /// 读输入框的参数（引导演示中用当前关的演示值）。
  ({int index, int data}) _readParams() {
    final def = _lessonDef;
    if (widget.guided && !_guidedDone) {
      return (index: def.guideIndex, data: def.guideData);
    }
    final index = int.tryParse(_indexCtrl.text.trim()) ?? def.guideIndex;
    final data = int.tryParse(_dataCtrl.text.trim()) ?? def.guideData;
    return (index: index, data: data);
  }

  /// 参数非法时回到本关初始态，提示重新输入。
  void _backToInit(String msg) {
    // 回到初始态时也让任何残留动画失效，防止迟到的 tick 覆盖初始帧。
    _animEpoch++;
    _animTimer?.cancel();
    setState(() {
      _frame = InsertFrame(
        phase: InsertPhase.init,
        lines: [Line('旁白', msg)],
        nodes: _base,
      );
    });
  }

  /// 点"下一关"：切到下一关并重新开始演示。
  void _goNextLesson() {
    if (_lesson >= kLessons.length - 1) {
      // 最后一关（增）完成：回调结束（可接删除，暂未做）。
      widget.onGuidedFinished();
      return;
    }
    setState(() => _lesson++);
    _applyLessonStart();
  }

  /// 阶段 2：新节点出现，说 Hello。
  void _stepAppear() {
    // 不再复位：在当前链表基础上继续增（累积）。
    final data = _readParams().data;
    // 开场旁白说完、开始演示时取消输入框高亮
    if (_highlightInputs) {
      setState(() => _highlightInputs = false);
    }
    _lockAndRun([
      () => setState(() {
        _frame = InsertFrame(
          phase: InsertPhase.appear,
          lines: const [
            Line('新节点', 'Hello！我是新来的节点。', anchor: SpeakerAnchor.newNode),
          ],
          nodes: _base,
          floating: data,
        );
      }),
    ]);
  }

  /// 阶段 3：从头指针逐个高亮数位置（含非法分支）。
  void _stepWalk() {
    final index = _readParams().index;
    final data = _readParams().data;
    final error = validatePosition(index, _base.length);

    // 收集要逐帧播放的闭包
    final frames = <VoidCallback>[];
    final maxPosition = error != null && index > _base.length + 1
        ? _base.length + 1
        : (index > 0 ? index : 1);

    final seconds = <int>[];

    // 先问一次：新节点"我要站到哪里？"（单独一帧，3 秒）
    frames.add(() => setState(() {
      _frame = InsertFrame(
        phase: InsertPhase.walk,
        lines: const [Line('新节点', '我要站到哪里？', anchor: SpeakerAnchor.newNode)],
        nodes: _base,
        floating: data,
        highlightPointer: kPointerHead,
        highlightNode: -1,
      );
    }));
    seconds.add(3);

    // 再逐个位置：先"下一个节点在哪里？"（问），再"在这里，这是第i个。"（答），
    // 一问一答各占一帧，每帧 3 秒，一次只出现一句。
    for (var i = 1; i <= maxPosition; i++) {
      final pos = i;
      final anchor = pos == 1 ? SpeakerAnchor.head : SpeakerAnchor.pointer;
      final anchorIdx = pos == 1 ? -1 : pos - 2;
      final hp = pointerForPosition(pos);

      // 问
      frames.add(() => setState(() {
        _frame = InsertFrame(
          phase: InsertPhase.walk,
          lines: [Line(_speakerFor(pos), '下一个节点在哪里？',
              anchor: anchor, anchorIndex: anchorIdx)],
          nodes: _base,
          floating: data,
          highlightPointer: hp,
          highlightNode: -1,
        );
      }));
      seconds.add(3);

      // 答：箭头指向"高亮指针所指的那个节点"（下标 pos-1 的节点），更符合逻辑
      frames.add(() => setState(() {
        _frame = InsertFrame(
          phase: InsertPhase.walk,
          lines: [Line(_speakerFor(pos), '在这里，这是第$pos个。',
              anchor: SpeakerAnchor.node, anchorIndex: pos - 1)],
          nodes: _base,
          floating: data,
          highlightPointer: hp,
          highlightNode: -1,
        );
      }));
      seconds.add(3);
    }

    if (error != null) {
      // 非法：末尾补上错误台词，然后回到第一步
      frames.add(() => setState(() {
        _frame = InsertFrame(
          phase: InsertPhase.walk,
          lines: [
            Line(_speakerFor(maxPosition), error,
                anchor: maxPosition == 1 ? SpeakerAnchor.head : SpeakerAnchor.pointer,
                anchorIndex: maxPosition == 1 ? -1 : maxPosition - 2),
          ],
          nodes: _base,
          floating: data,
          highlightPointer: pointerForPosition(maxPosition),
          failed: true,
        );
      }));
      frames.add(() => setState(() {
        // 回到初始状态（用户可以重新执行插入）
        _frame = InsertFrame(
          phase: InsertPhase.init,
          lines: const [Line('旁白', '位置不合法，我们重新来一次。')],
          nodes: _base,
        );
        _hintHighlight = false;
      }));
    } else {
      // 找到位置的确认帧：指针的"在这里，这是第i个"不消失，和新节点的确认
      // 同时停留一帧（3 秒），然后一起消失进入下一步。
      frames.add(() => setState(() {
        _frame = InsertFrame(
          phase: InsertPhase.walk,
          lines: [
            Line(_speakerFor(index), '在这里，这是第$index个。',
                anchor: SpeakerAnchor.node, anchorIndex: index - 1),
            const Line('新节点', '这里就是我应该站的位置！', anchor: SpeakerAnchor.newNode),
          ],
          nodes: _base,
          floating: data,
          highlightPointer: pointerForPosition(index),
          highlightNode: -1,
        );
      }));
      seconds.add(3);
      // 合法：数位置播完后进入"指向谁"阶段
      _lockAndRun(frames, secondsList: seconds);
      return;
    }
    // 非法：回到初始状态（用户可重新输入），不触发完成。
    _lockAndRun(frames, secondsList: seconds);
  }

  /// 阶段 4：新节点问"指向谁"，连接到目标。
  void _stepPoint() {
    final index = _readParams().index;
    final data = _readParams().data;
    final target = targetNodeForPosition(index, _base.length);
    // 新节点指向的目标节点下标（高亮它）
    final highlightNode = target >= 0 ? target : -1;
    // 高亮当前指针保持（第 index 个位置的指针）
    final hp = pointerForPosition(index);

    _lockAndRun([
      // 先问（单独一帧 3 秒）：新节点"我要指向谁？"，箭头还没长出来
      () {
        setState(() {
          _frame = InsertFrame(
            phase: InsertPhase.point,
            lines: const [Line('新节点', '我要指向谁？', anchor: SpeakerAnchor.newNode)],
            nodes: _base,
            floating: data,
            highlightPointer: hp,
            highlightNode: highlightNode,
            newTarget: target,
            arrowProgress: 0,
          );
        });
      },
      // 再答（单独一帧 3 秒）：指针"这个！"，同时箭头生长
      () {
        setState(() {
          _frame = InsertFrame(
            phase: InsertPhase.point,
            lines: [
              Line('指针', '这个！',
                  anchor: target >= 0 ? SpeakerAnchor.node : SpeakerAnchor.pointer,
                  anchorIndex: target >= 0 ? target : hp == kPointerHead ? 0 : hp),
            ],
            nodes: _base,
            floating: data,
            highlightPointer: hp,
            highlightNode: highlightNode,
            newTarget: target,
            arrowProgress: 0,
          );
        });
        // 让箭头生长（用动画）
        _animateArrow(target);
      },
    ], secondsList: const [3, 3]);
  }

  /// 阶段 5：插入过程分镜——后续节点后退 → 前驱指向新节点 → 新节点移入 → 归位。
  void _stepInsert() {
    final index = _readParams().index;
    final data = _readParams().data;
    final insertAt = index - 1;
    final hp = pointerForPosition(index); // 前驱指针（高亮的那根）

    // 不用蓝色空位框：分镜1/2/3 直接用原链表，让后续节点真实右移腾位置。
    final baseNodes = List<int?>.from(_base);
    final inserted = List<int?>.from(_base);
    inserted.insert(insertAt, data);

    // 新节点原本指向的目标（上一步高亮的那个节点）
    final target = targetNodeForPosition(index, _base.length);
    _lockAndRun([
      // 分镜1：后续节点真实右移后退（3 秒动画，不说话）
      () => _animateValue(3000, (t) {
            setState(() {
              _frame = InsertFrame(
                phase: InsertPhase.insert,
                lines: const [Line('旁白', '后面的节点依次后退，腾出一个位置。')],
                nodes: baseNodes,
                floating: data,
                highlightPointer: hp,
                newTarget: target, // 新节点指针仍指向原目标（不动画、不高亮）
                gapProgress: t,
                insertStage: 1,
                insertionIndex: insertAt,
              );
            });
          }),

      // 分镜2：高亮指针的指向慢慢从原目标改指向新节点（3 秒 reroute 动画）
      () => _animateValue(3000, (t) {
            setState(() {
              _frame = InsertFrame(
                phase: InsertPhase.insert,
                lines: [
                  // 头插时箭头指向 head 线最左发源点；其余指向指针固定左端，
                  // reroute 时都不会脱线。
                  Line('前驱指针', '你来指向它，我来指向你。',
                      anchor: hp == kPointerHead
                          ? SpeakerAnchor.headStart
                          : SpeakerAnchor.pointerStart,
                      anchorIndex: hp == kPointerHead ? -1 : hp),
                ],
                nodes: baseNodes,
                floating: data,
                highlightPointer: hp,
                newTarget: target, // 新节点的指针保留指向原目标，慢慢形变
                gapProgress: 1,
                insertStage: 2,
                insertionIndex: insertAt,
                rerouteProgress: t, // 高亮指针慢慢改指向新节点
              );
            });
          }),

      // 分镜3：新节点慢慢移入空位（3 秒动画）
      () => _animateValue(3000, (t) {
            setState(() {
              _frame = InsertFrame(
                phase: InsertPhase.insert,
                lines: const [
                  Line('新节点', '我进来了，我现在是队伍里的一员。'),
                ],
                nodes: baseNodes,
                floating: data,
                highlightPointer: hp,
                gapProgress: 1,
                insertStage: 3,
                insertionIndex: insertAt,
                rerouteProgress: 1,
                moveProgress: t,
              );
            });
          }),

      // 分镜4：归位——新节点左右两条指针慢慢变成普通颜色（3 秒动画）
      () => _animateValue(3000, (t) {
            setState(() {
              _frame = InsertFrame(
                phase: InsertPhase.insert,
                lines: const [
                  Line('旁白', '新节点成为了链表正式的一员。'),
                ],
                nodes: inserted,
                gapProgress: 1,
                insertStage: 4,
                insertionIndex: insertAt,
                rerouteProgress: 1,
                moveProgress: 1,
                settleProgress: t,
              );
            });
          }),

      // 提交：把插入结果写回 _base，下一轮在此基础上继续增（累积）
      () => setState(() {
            _base = List<int>.from(inserted.cast<int>());
          }),
    ], secondsList: const [3, 3, 3, 3, 0], onComplete: _lessonComplete);
  }

  // ===== 查关（查找）=====

  /// 查/改共用的"数位置"帧：从 head 逐个数到 index，问→答各占一帧。
  void _addCountFrames(List<VoidCallback> frames, List<int> seconds, int toIndex) {
    for (var i = 1; i <= toIndex; i++) {
      final pos = i;
      final anchor = pos == 1 ? SpeakerAnchor.head : SpeakerAnchor.pointer;
      final anchorIdx = pos == 1 ? -1 : pos - 2;
      final hp = pointerForPosition(pos);
      frames.add(() => setState(() {
            _frame = InsertFrame(
              phase: InsertPhase.walk,
              lines: [Line(_speakerFor(pos), '下一个节点在哪里？',
                  anchor: anchor, anchorIndex: anchorIdx)],
              nodes: _base,
              highlightPointer: hp,
              highlightNode: -1,
            );
          }));
      seconds.add(3);
      frames.add(() => setState(() {
            _frame = InsertFrame(
              phase: InsertPhase.walk,
              lines: [Line(_speakerFor(pos), '在这里，这是第$pos个。',
                  anchor: SpeakerAnchor.node, anchorIndex: pos - 1)],
              nodes: _base,
              highlightPointer: hp,
              highlightNode: -1,
            );
          }));
      seconds.add(3);
    }
  }

  /// 查关第1步：数位置（复用增的查找动作，无新节点）。播完等点下一步。
  void _stepSearchWalk() {
    final index = _readParams().index;
    final error = validateSearchPosition(index, _base.length);
    final frames = <VoidCallback>[];
    final seconds = <int>[];
    final maxPosition = error != null && index > _base.length
        ? _base.length
        : (index > 0 ? index : 1);
    _addCountFrames(frames, seconds, maxPosition);
    if (error != null) {
      frames.add(() => setState(() {
            _frame = InsertFrame(
              phase: InsertPhase.walk,
              lines: [Line(_speakerFor(maxPosition), error,
                  anchor: maxPosition == 1 ? SpeakerAnchor.head : SpeakerAnchor.pointer,
                  anchorIndex: maxPosition == 1 ? -1 : maxPosition - 2)],
              nodes: _base,
              highlightPointer: pointerForPosition(maxPosition),
              failed: true,
            );
          }));
      frames.add(() => setState(() {
            _frame = InsertFrame(
              phase: InsertPhase.init,
              lines: const [Line('旁白', '位置不合法，我们重新来一次。')],
              nodes: _base,
            );
          }));
    }
    _lockAndRun(frames, secondsList: seconds);
  }

  /// 查关第2步：找到节点，节点报出自己的数据。播完标记完成。
  void _stepSearchFound() {
    final index = _readParams().index;
    if (validateSearchPosition(index, _base.length) != null) {
      _backToInit('位置不合法，我们重新来一次。');
      return;
    }
    final value = _base[index - 1];
    _lockAndRun([
      () => setState(() {
            _frame = InsertFrame(
              phase: InsertPhase.walk,
              lines: [Line('第$index个节点', '找到我啦！我的数据是$value。',
                  anchor: SpeakerAnchor.node, anchorIndex: index - 1)],
              nodes: _base,
              highlightNode: index - 1,
            );
          }),
    ], onComplete: _lessonComplete);
  }

  // ===== 改关（修改）=====

  /// 改关第1步：数位置（同查关）。播完等点下一步。
  void _stepUpdateWalk() {
    final index = _readParams().index;
    final error = validateSearchPosition(index, _base.length);
    final frames = <VoidCallback>[];
    final seconds = <int>[];
    final maxPosition = error != null && index > _base.length
        ? _base.length
        : (index > 0 ? index : 1);
    _addCountFrames(frames, seconds, maxPosition);
    if (error != null) {
      frames.add(() => setState(() {
            _frame = InsertFrame(
              phase: InsertPhase.walk,
              lines: [Line(_speakerFor(maxPosition), error,
                  anchor: maxPosition == 1 ? SpeakerAnchor.head : SpeakerAnchor.pointer,
                  anchorIndex: maxPosition == 1 ? -1 : maxPosition - 2)],
              nodes: _base,
              highlightPointer: pointerForPosition(maxPosition),
              failed: true,
            );
          }));
      frames.add(() => setState(() {
            _frame = InsertFrame(
              phase: InsertPhase.init,
              lines: const [Line('旁白', '位置不合法，我们重新来一次。')],
              nodes: _base,
            );
          }));
    }
    _lockAndRun(frames, secondsList: seconds);
  }

  /// 改关第2步：找到节点（"找到我啦！"，高亮停留）。播完把阶段推进到 update，
  /// 这样再点"下一步"才会走改数据（否则会重复触发本步）。
  void _stepUpdateFound() {
    final index = _readParams().index;
    if (validateSearchPosition(index, _base.length) != null) {
      _backToInit('位置不合法，我们重新来一次。');
      return;
    }
    final at = index - 1;
    _lockAndRun([
      () => setState(() {
            _frame = InsertFrame(
              phase: InsertPhase.walk,
              lines: [Line('第$index个节点', '找到我啦！',
                  anchor: SpeakerAnchor.node, anchorIndex: at)],
              nodes: _base,
              highlightNode: at,
            );
          }),
    ], onComplete: () => setState(() {
          _frame = InsertFrame(
            phase: InsertPhase.update,
            lines: _frame.lines,
            nodes: _base,
            highlightNode: at,
          );
        }));
  }

  /// 改关第3步：气泡"把它的数据改成data" + 旧数据淡出/新数据淡入 + 提交。
  void _stepUpdateChange() {
    final index = _readParams().index;
    final data = _readParams().data;
    if (validateSearchPosition(index, _base.length) != null) {
      _backToInit('位置不合法，我们重新来一次。');
      return;
    }
    final at = index - 1;
    final frames = <VoidCallback>[
      // 气泡指向该节点数据部分
      () => setState(() {
            _frame = InsertFrame(
              phase: InsertPhase.update,
              lines: [Line('操作', '把它的数据改成$data。',
                  anchor: SpeakerAnchor.node, anchorIndex: at)],
              nodes: _base,
              highlightNode: at,
              changeIndex: at,
              changeProgress: 0.0,
              changeTo: data,
            );
          }),
      // 数据替换动画：旧淡出、新淡入（3 秒）
      () => _animateValue(3000, (t) {
            setState(() {
              _frame = InsertFrame(
                phase: InsertPhase.update,
                lines: const [],
                nodes: _base,
                highlightNode: at,
                changeIndex: at,
                changeProgress: t,
                changeTo: data,
              );
            });
          }),
      // 提交：写回 _base
      () => setState(() {
            _base[at] = data;
            _frame = InsertFrame(
              phase: InsertPhase.update,
              lines: const [],
              nodes: _base,
              highlightNode: at,
            );
          }),
    ];
    _lockAndRun(frames, secondsList: const [3, 3, 0], onComplete: _lessonComplete);
  }

  // ===== 删关（删除）=====

  /// 删关第1步：复用查的数位置逻辑，数到第 index 个节点后，
  /// 由它说明"要删除我，就得把指向我的节点跳过我"。播完等点下一步。
  void _stepDeleteWalk() {
    final index = _readParams().index;
    final error = validateSearchPosition(index, _base.length);
    final frames = <VoidCallback>[];
    final seconds = <int>[];
    final maxPosition = error != null && index > _base.length
        ? _base.length
        : (index > 0 ? index : 1);
    _addCountFrames(frames, seconds, maxPosition);
    if (error != null) {
      frames.add(() => setState(() {
            _frame = InsertFrame(
              phase: InsertPhase.walk,
              lines: [Line(_speakerFor(maxPosition), error,
                  anchor: maxPosition == 1 ? SpeakerAnchor.head : SpeakerAnchor.pointer,
                  anchorIndex: maxPosition == 1 ? -1 : maxPosition - 2)],
              nodes: _base,
              highlightPointer: pointerForPosition(maxPosition),
              failed: true,
            );
          }));
      frames.add(() => setState(() {
            _frame = InsertFrame(
              phase: InsertPhase.init,
              lines: const [Line('旁白', '位置不合法，我们重新来一次。')],
              nodes: _base,
            );
          }));
    } else {
      // 数到位了：由被删节点说明删除思路（与查关"找到我啦"同一拍）。
      // 删最后一个节点是特例：它后面没有下一个节点，指针不再指向它、
      // 它自己消失就完成了。
      final isLast = index == _base.length;
      frames.add(() => setState(() {
            _frame = InsertFrame(
              phase: InsertPhase.walk,
              lines: [Line('第$index个节点',
                  isLast
                      ? '找到我啦，我是最后一个，让指向我的指针不要再指向我就好啦。'
                      : '找到我啦！要删除我，就得把指向我的节点跳过我，指向下一个节点。',
                  anchor: SpeakerAnchor.node, anchorIndex: index - 1)],
              nodes: _base,
              highlightNode: index - 1,
            );
          }));
      seconds.add(3);
    }
    _lockAndRun(frames, secondsList: seconds);
  }

  /// 删关第2步：前驱指针（或头指针）拐弯跳过被删节点，指向后一个。
  /// 播完停住，等点"下一步"再走"我走啦"。
  void _stepDeleteSkip() {
    final index = _readParams().index;
    if (validateSearchPosition(index, _base.length) != null) {
      _backToInit('位置不合法，我们重新来一次。');
      return;
    }
    final at = index - 1;
    final skipSpeaker = at == 0 ? '头指针' : '前驱指针';
    final skipAnchor = at == 0 ? SpeakerAnchor.headStart : SpeakerAnchor.pointerStart;
    final skipAnchorIdx = at == 0 ? -1 : at - 1;
    _lockAndRun([
      // stage1：跳指弯线端点从被删节点移到后一个节点（3 秒，全程拐弯不遮挡）
      () => _animateValue(3000, (t) {
            setState(() {
              _frame = InsertFrame(
                phase: InsertPhase.remove,
                lines: [Line(skipSpeaker, '我来跳过你，指向下一个。',
                    anchor: skipAnchor, anchorIndex: skipAnchorIdx)],
                nodes: _base,
                highlightNode: at,
                removeIndex: at,
                removeStage: 1,
                removeProgress: t,
              );
            });
          }),
    ]);
  }

  /// 删关第3步：被删节点说"我走啦"，整个节点（含它的出边指针）淡出。
  /// 播完停住，等点"下一步"再左移补齐。
  void _stepDeleteFade() {
    final index = _readParams().index;
    if (validateSearchPosition(index, _base.length) != null) {
      _backToInit('位置不合法，我们重新来一次。');
      return;
    }
    final at = index - 1;
    _lockAndRun([
      () => _animateValue(3000, (t) {
            setState(() {
              _frame = InsertFrame(
                phase: InsertPhase.remove,
                lines: [Line('第$index个节点', '我走啦。',
                    anchor: SpeakerAnchor.node, anchorIndex: at)],
                nodes: _base,
                removeIndex: at,
                removeStage: 2,
                removeProgress: t,
              );
            });
          }),
    ]);
  }

  /// 删关（最后一个节点）第 2 步：指向它的线随它一起渐隐（"不要再指向我"），
  /// 节点淡出后提交，整个删除流程即结束——没有跳指弯线，也没有左移补齐。
  ///
  /// 绘制侧的约定：removeStage==2 且删的正好是末尾节点（removeIndex ==
  /// nodes.length - 1）就认作本流程，LinkedListScene 据此不画弯线、
  /// 让前驱的连线跟着一起淡出。
  void _stepDeleteFadeLast() {
    final index = _readParams().index;
    if (validateSearchPosition(index, _base.length) != null) {
      _backToInit('位置不合法，我们重新来一次。');
      return;
    }
    final at = index - 1;
    _lockAndRun([
      // 淡出（3 秒）：最后一个节点说"我走啦。"，指向它的线一起变淡
      () => _animateValue(3000, (t) {
            setState(() {
              _frame = InsertFrame(
                phase: InsertPhase.remove,
                lines: [Line('第$index个节点', '我走啦。',
                    anchor: SpeakerAnchor.node, anchorIndex: at)],
                nodes: _base,
                removeIndex: at,
                removeStage: 2,
                removeProgress: t,
              );
            });
          }),
      // 提交：真正把节点从链表里去掉
      () => setState(() {
            _base.removeAt(at);
            _frame = InsertFrame(
              phase: InsertPhase.remove,
              lines: const [],
              nodes: _base,
            );
          }),
    ], secondsList: const [3, 0], onComplete: _lessonComplete);
  }

  /// 删关第4步：后一个节点左移补齐空位，弯指针渐变回水平，提交删除结果。
  void _stepDeleteSlide() {
    final index = _readParams().index;
    if (validateSearchPosition(index, _base.length) != null) {
      _backToInit('位置不合法，我们重新来一次。');
      return;
    }
    final at = index - 1;
    _lockAndRun([
      // stage3：左移 + 弯指针压平（3 秒）
      () => _animateValue(3000, (t) {
            setState(() {
              _frame = InsertFrame(
                phase: InsertPhase.remove,
                lines: const [Line('旁白', '空位补上了，指针也恢复了正常。')],
                nodes: _base,
                removeIndex: at,
                removeStage: 3,
                removeProgress: t,
              );
            });
          }),
      // 提交：真正把节点从链表里去掉
      () => setState(() {
            _base.removeAt(at);
            _frame = InsertFrame(
              phase: InsertPhase.remove,
              lines: const [],
              nodes: _base,
            );
          }),
    ], secondsList: const [3, 0], onComplete: _lessonComplete);
  }

  /// 通用的数值动画：在 [durationMs] 内把 0→1  progress 回调出去。
  /// 动画 timer 存在 _animTimer 里，并用 _animEpoch 绑定"所属分镜"：
  /// 一旦帧序列推进到下一分镜（epoch 改变），迟到的 tick 直接自毁，
  /// 不会覆盖提交帧。
  void _animateValue(int durationMs, void Function(double t) onTick) {
    _animTimer?.cancel();
    _timer?.cancel();
    final epoch = ++_animEpoch;
    final start = DateTime.now();
    _animTimer = Timer.periodic(const Duration(milliseconds: 30), (timer) {
      if (epoch != _animEpoch || !mounted) {
        timer.cancel();
        return;
      }
      final elapsed = DateTime.now().difference(start).inMilliseconds;
      final t = (elapsed / durationMs).clamp(0.0, 1.0);
      onTick(t);
      if (t >= 1) {
        timer.cancel();
        _animTimer = null;
        // 不在这里解锁，由外层 _lockAndRun 在全部分镜播完后统一解锁。
      }
    });
  }

  /// 一关的一次操作走完：标记"已完成一次尝试"（亮起"下一关"）；
  /// 演示模式且本关还没弹过 → 弹一次"你也来试试"提示框（只此一次），
  /// 弹框关闭后回到 init 解锁输入，可无限自由重试。自由模式直接回 init。
  void _lessonComplete() {
    final isDemo = widget.guided && !_guidedDone;
    final def = _lessonDef;
    String freeText;
    String hintText;
    switch (def.type) {
      case LessonType.search:
        freeText = '现在换你来试：输入一个位置，找找那个节点的数据。';
        hintText = '下面你也来试试查找节点吧。';
        break;
      case LessonType.update:
        freeText = '现在换你来试：输入位置和新的数据，改一改节点的数据。';
        hintText = '下面你也来试试修改节点吧。';
        break;
      case LessonType.insert:
        freeText = '现在换你来试：在刚才的链表基础上继续增。';
        hintText = '下面你也来试试添加节点吧。';
        break;
      case LessonType.delete:
        freeText = '现在换你来试：输入一个位置，把那个节点删掉。';
        hintText = '下面你也来试试删除节点吧。';
        break;
    }
    setState(() {
      _freeTried = true;
      if (isDemo) _guidedDone = true;
    });
    if (isDemo) {
      // 弹框只在演示→自由的这一次出现；之后自由重试不再弹。
      _showHint(context, hintText).then((_) {
        if (!mounted) return;
        setState(() => _frame = InsertFrame(
            phase: InsertPhase.init,
            lines: [Line('旁白', freeText)],
            nodes: _base));
      });
    } else {
      setState(() => _frame = InsertFrame(
          phase: InsertPhase.init,
          lines: const [Line('旁白', '可以再试一次，或者点"下一关"继续。')],
          nodes: _base));
    }
  }

  /// 锁定按钮、按顺序播放若干帧（每帧间隔 3 秒）。
  /// 支持给某帧指定更长的时长；[onComplete] 在全部分镜播完后调用。
  void _lockAndRun(List<VoidCallback> frames,
      {List<int>? secondsList, VoidCallback? onComplete}) {
    setState(() => _busy = true);
    var i = 0;
    void next() {
      if (i >= frames.length) {
        setState(() => _busy = false);
        onComplete?.call();
        return;
      }
      final secs = (secondsList != null && i < secondsList.length)
          ? secondsList[i]
          : 3;
      // 进入下一分镜前先让上一分镜的数值动画失效：否则它的最后一个 tick
      // 可能与本帧（尤其是"提交帧"）抢顺序，用已提交的链表重画旧动画帧。
      _animEpoch++;
      frames[i++]();
      _timer = Timer(Duration(seconds: secs), next);
    }
    next();
  }

  /// 让新节点的箭头从 0 生长到 1（3 秒，能看清指向哪里）。
  /// 与 _animateValue 一样受 _animEpoch 保护，避免迟到 tick 覆盖下一分镜。
  void _animateArrow(int target) {
    _animTimer?.cancel();
    _timer?.cancel();
    final epoch = ++_animEpoch;
    final start = DateTime.now();
    const totalMs = 3000;
    _animTimer = Timer.periodic(const Duration(milliseconds: 30), (timer) {
      if (epoch != _animEpoch || !mounted) {
        timer.cancel();
        return;
      }
      final elapsed = DateTime.now().difference(start).inMilliseconds;
      final t = (elapsed / totalMs).clamp(0.0, 1.0);
      setState(() {
        _frame = InsertFrame(
          phase: InsertPhase.point,
          lines: _frame.lines,
          nodes: _frame.nodes,
          floating: _frame.floating,
          highlightPointer: _frame.highlightPointer,
          highlightNode: _frame.highlightNode,
          newTarget: target,
          arrowProgress: t,
        );
      });
      if (t >= 1) {
        timer.cancel();
        _animTimer = null;
        // 由外层 _lockAndRun 统一解锁
      }
    });
  }

  String _speakerFor(int pos) {
    if (pos == 1) return '头指针';
    if (pos == _base.length + 1) return '尾节点指针';
    return '第${pos - 1}个节点的指针';
  }

  /// 参数输入框：highlight 为 true 时加醒目边框（开场旁白提示用户看这里）。
  Widget _paramField({
    required TextEditingController controller,
    required bool highlight,
  }) {
    return SizedBox(
      width: 56,
      child: TextField(
        controller: controller,
        enabled: !widget.guided || _guidedDone,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(
          isDense: true,
          border: OutlineInputBorder(
            borderSide: BorderSide(
              color: highlight ? const Color(0xFF4A90D9) : const Color(0xFFB4AB99),
              width: highlight ? 2.5 : 1,
            ),
          ),
        ),
      ),
    );
  }

  /// 旁白：底部一个普通长方形，没有尖角。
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
        style: const TextStyle(fontSize: 13, height: 1.5, color: Color(0xFF5F5E5A)),
      ),
    );
  }

  LessonType get _type => kLessons[_lesson].type;
  LessonDef get _lessonDef => kLessons[_lesson];
  bool get _isSearch => _type == LessonType.search;

  @override
  Widget build(BuildContext context) {
    final stepText = _stepText(_frame.phase);
    return Scaffold(
      appBar: AppBar(title: Text('教学：链表的${_lessonDef.title}操作')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 关卡指示：查 → 改 → 增 → 删。当前关高亮，其余灰。
            Row(
              children: [
                for (var i = 0; i < kLessons.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(kLessons[i].title),
                      selected: i == _lesson,
                      onSelected: (_) {},
                      selectedColor: const Color(0xFF4A90D9),
                      labelStyle: TextStyle(
                          color: i == _lesson ? Colors.white : const Color(0xFF8C8172)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            // 参数输入：引导演示进行中锁定；演示走完解锁给用户自由填。
            Opacity(
              opacity: widget.guided && !_guidedDone ? 0.55 : 1.0,
              child: Row(
                children: [
                  const Text('位置 index', style: TextStyle(fontSize: 14)),
                  const SizedBox(width: 8),
                  _paramField(controller: _indexCtrl, highlight: _highlightInputs),
                  if (_lessonDef.needsData) ...[
                    const SizedBox(width: 16),
                    const Text('数据 data', style: TextStyle(fontSize: 14)),
                    const SizedBox(width: 8),
                    _paramField(controller: _dataCtrl, highlight: _highlightInputs),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            // 动画画布
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFDF6),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFD6CBB6)),
              ),
              child: LinkedListScene(
                nodes: _frame.nodes,
                phase: _frame.phase,
                lines: _frame.lines,
                floating: _frame.floating,
                highlightPointer: _frame.highlightPointer,
                highlightNode: _frame.highlightNode,
                newTarget: _frame.newTarget,
                arrowProgress: _frame.arrowProgress,
                gapProgress: _frame.gapProgress,
                insertStage: _frame.insertStage,
                insertionIndex: _frame.insertionIndex,
                moveProgress: _frame.moveProgress,
                settleProgress: _frame.settleProgress,
                rerouteProgress: _frame.rerouteProgress,
                changeIndex: _frame.changeIndex,
                changeProgress: _frame.changeProgress,
                changeTo: _frame.changeTo,
                removeIndex: _frame.removeIndex,
                removeStage: _frame.removeStage,
                removeProgress: _frame.removeProgress,
              ),
            ),
            const SizedBox(height: 10),
            // 对话区只留旁白：角色气泡已画在画布里（带箭头指向说话对象），
            // 只有旁白用下方的普通框。
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final line in _frame.lines)
                  if (line.speaker == '旁白') _narrationBox(line.text),
              ],
            ),
            const Spacer(),
            // 底部：步骤文字 + 下一步 + 下一关（自由模式完成一次后可点）
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(stepText, style: const TextStyle(fontSize: 13, color: Color(0xFF8C8172))),
                Row(
                  children: [
                    // 下一关：自由模式且完成一次尝试后亮起；最后一关禁用。
                    if (widget.guided && _guidedDone)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: OutlinedButton(
                        // 完成一次尝试后即可点；最后一关显示"完成"，
                        // 点击走 _goNextLesson → onFinish（落库通关并回地图）。
                        onPressed: !_freeTried ? null : _goNextLesson,
                          child: Text(_lesson >= kLessons.length - 1 ? '完成' : '下一关'),
                        ),
                      ),
                    ElevatedButton(
                      onPressed: _busy || _isDone ? null : _onNext,
                      style: _hintHighlight && !_busy
                          ? ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF4A90D9),
                              foregroundColor: Colors.white,
                            )
                          : null,
                      child: Text(_isDone ? '完成' : '下一步'),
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

  String _stepText(InsertPhase phase) {
    final String name;
    switch (_type) {
      case LessonType.search:
        name = '查找';
        break;
      case LessonType.update:
        name = '修改';
        break;
      case LessonType.insert:
        name = '插入';
        break;
      case LessonType.delete:
        name = '删除';
        break;
    }
    switch (phase) {
      case InsertPhase.init:
        return '$name：准备开始';
      case InsertPhase.appear:
        return '$name：新节点出现';
      case InsertPhase.walk:
        return _isSearch ? '$name：数一数位置' : '$name：找位置';
      case InsertPhase.point:
        return '$name：指向谁';
      case InsertPhase.insert:
        return '$name：插入';
      case InsertPhase.update:
        return '$name：改数据';
      case InsertPhase.remove:
        return '$name：跳指并移除';
      case InsertPhase.done:
        return '$name：完成';
    }
  }
}
