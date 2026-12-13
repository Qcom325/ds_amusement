import 'package:flutter/material.dart';

import '../../../models/level.dart';
import 'postfix_flow.dart';
import 'postfix_scene.dart';

/// 文案：通关后的收尾讲解（后缀配栈，对照队列配前缀）。
const String kPostfixLessonText =
    '后缀式天生配栈：数字一个个压栈，运算符一来就把栈顶两块'
    '合成一块——栈顶永远正好是它要的两个操作数。'
    '栈替你记住了"谁是谁的操作数"，所以后缀式不需要括号。\n\n'
    '对照一下队列主题的「转换流水线」：前缀式配队列——'
    '按顺序读牌，永远填最左边的空位。两种记法，各配一种结构。';

/// 栈主题关 1「后缀还原」：把后缀算式还原成中缀算式。
///
/// 玩家操作 = 点队头牌出队 + 在拼装面板里决定括号。
/// 全部出队且栈里只剩一块 → 过题；三题全过 → 通关回地图。
class PostfixChallengePage extends StatefulWidget {
  const PostfixChallengePage({
    super.key,
    required this.level,
    required this.onFinish,
  });

  final Level level;
  final VoidCallback onFinish; // 通关：回地图 + 落库（theme_world_page 提供）

  @override
  State<PostfixChallengePage> createState() => _PostfixChallengePageState();
}

class _PostfixChallengePageState extends State<PostfixChallengePage> {
  int _questionIndex = 0;
  late PostfixState _state;
  String _narration = '';
  bool _leftParen = false; // 拼装面板：左开关
  bool _rightParen = false; // 拼装面板：右开关
  bool _panelOpen = false; // 用于检测"面板刚打开"（开关归零）

  @override
  void initState() {
    super.initState();
    _loadQuestion(0);
  }

  // ── 题目装载 / 重置 ─────────────────────────────────

  void _loadQuestion(int index) {
    _questionIndex = index;
    _state = PostfixState(kPostfixQuestions[index]);
    _leftParen = false;
    _rightParen = false;
    _panelOpen = false;
    _narration = _introText(index);
  }

  void _resetQuestion() {
    setState(() => _loadQuestion(_questionIndex));
  }

  String _introText(int index) {
    final q = kPostfixQuestions[index];
    if (index == 0) {
      return '后缀式：运算符写在两个数的后面。「${q.tokens.join(' ')}」'
          '就是 ${q.answer} ——先说数，再说要做什么运算。\n'
          '玩法：点发光的队头牌出队。数字直接压进右边的栈；'
          '遇到运算符，它弹走栈顶两块半成品——先弹的当右边的数，'
          '后弹的当左边。穿不穿括号由你在拼装面板里决定。';
    }
    return '第 ${index + 1} 题：把后缀式「${q.tokens.join(' ')}」还原成中缀。'
        '规则不变：数字压栈，运算符弹两块拼装。';
  }

  // ── 交互 ─────────────────────────────────────────────

  /// 点队列牌（画布 onTapUp 调用；pos 是画布坐标系里的位置）。
  void _onCanvasTap(Offset pos) {
    final idx =
        PostfixScene.tokenIndexAt(pos, _state.question.tokens.length);
    if (idx == null) return;
    final PostfixResult result;
    if (_state.allTokensDone) {
      result = _state.dequeue(); // 返回"这题的牌都出完啦"
    } else if (idx != _state.tokenIndex) {
      result = PostfixResult(
        PostfixOutcome.tapWrongCard,
        '要按顺序来——先点发光的队头那张「${_state.currentToken}」。',
      );
    } else {
      result = _state.dequeue();
    }
    _applyResult(result);
  }

  /// 拼装面板的「确认拼装」。
  void _onConfirmMerge() {
    final result = _state.confirmMerge(_leftParen, _rightParen);
    _applyResult(result);
  }

  /// 每次操作的公共收尾：更新旁白；面板刚打开时开关归零；
  /// 本题还原完成 → 走过题/通关弹窗。
  void _applyResult(PostfixResult result) {
    setState(() => _narration = result.narration);
    final open = _state.hasPendingPanel;
    if (open && !_panelOpen) {
      _leftParen = false;
      _rightParen = false;
    }
    _panelOpen = open;
    if (_state.finished) {
      _onQuestionComplete();
    }
  }

  void _onQuestionComplete() {
    if (_questionIndex == kPostfixQuestions.length - 1) {
      _showSuccessDialog();
    } else {
      _showQuestionPassedDialog();
    }
  }

  // ── 弹窗 ─────────────────────────────────────────────

  /// 单题过关（还有下一题）。
  void _showQuestionPassedDialog() {
    final q = kPostfixQuestions[_questionIndex];
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('这题还原对了！'),
        content: Text(
          '「${q.tokens.join(' ')}」还原成「${q.answer}」。继续下一题！',
          style: const TextStyle(fontSize: 15, height: 1.6),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              setState(() => _loadQuestion(_questionIndex + 1));
            },
            child: const Text('下一题 →'),
          ),
        ],
      ),
    );
  }

  /// 三题全对：收尾讲解 → 通关回地图（先 pop 弹窗再 onFinish 的老规矩）。
  void _showSuccessDialog() {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('成功啦！'),
        content: const Text(
          kPostfixLessonText,
          style: TextStyle(fontSize: 14, height: 1.6),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              widget.onFinish();
            },
            child: const Text('返回地图'),
          ),
        ],
      ),
    );
  }

  // ── 界面 ─────────────────────────────────────────────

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

  /// 拼装面板：左右两个括号开关 + 确认按钮。
  /// 开关只对"子表达式"启用；纯数字的那一边固定显示"不用括号"。
  Widget _mergePanel() {
    final p = _state.pending!;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF4A90D9), width: 2),
      ),
      child: Column(
        children: [
          Text(
            '拼装面板：用 ${p.op} 拼左右两块 —— 要穿括号吗？'
            '（先弹的当右边）',
            style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Color(0xFF2F6FBB)),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _parenToggle('左边', p.left, _leftParen,
                    () => setState(() => _leftParen = !_leftParen)),
              ),
              const SizedBox(width: 8),
              Text(
                p.op,
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _parenToggle('右边', p.right, _rightParen,
                    () => setState(() => _rightParen = !_rightParen)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _onConfirmMerge,
              child: const Text('确认拼装 →'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _parenToggle(
      String side, PostfixPiece piece, bool value, VoidCallback onToggle) {
    if (piece.isNumber) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFFF1F1EE),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFC9C4B8)),
        ),
        child: Text(
          '$side「${piece.text}」：数字不用括号',
          style: const TextStyle(
              fontSize: 12, color: Color(0xFF8C8172)),
        ),
      );
    }
    return InkWell(
      onTap: onToggle,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: value ? const Color(0xFFFFF3D6) : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: value ? const Color(0xFFF59E0B) : const Color(0xFFC9C4B8),
            width: value ? 2 : 1.5,
          ),
        ),
        child: Text(
          '$side「${piece.text}」加括号 ${value ? '✓' : '—'}',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color:
                value ? const Color(0xFF92400E) : const Color(0xFF5F5E5A),
          ),
        ),
      ),
    );
  }

  String _bottomHint() {
    if (_state.hasPendingPanel) return '在拼装面板里做决定';
    if (_state.finished) return '还原完成！';
    return '还剩 ${_state.question.tokens.length - _state.tokenIndex} 张牌';
  }

  @override
  Widget build(BuildContext context) {
    final q = kPostfixQuestions[_questionIndex];
    return Scaffold(
      appBar: AppBar(title: Text(widget.level.name)),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 旁白：讲解 / 操作反馈 / 拦截解释，全在这一个框里轮换。
            _narrationBox(_narration),
            const SizedBox(height: 6),
            // 题目进度。
            Text(
              '第 ${_questionIndex + 1}/${kPostfixQuestions.length} 题 · '
              '后缀式：${q.tokens.join(' ')}',
              style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF444441)),
            ),
            const SizedBox(height: 6),
            // 画布：固定 800×270，FittedBox 等比缩进剩余空间；
            // GestureDetector 放在 SizedBox 内层，点击坐标才是画布坐标。
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFD6CBB6)),
                ),
                clipBehavior: Clip.antiAlias,
                child: FittedBox(
                  fit: BoxFit.contain,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (details) => _onCanvasTap(details.localPosition),
                    child: PostfixScene(state: _state),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            // 拼装面板：只在等待决策时出现。
            if (_state.hasPendingPanel) ...[
              _mergePanel(),
              const SizedBox(height: 6),
            ],
            // 底部：进度提示 + 重置。
            Row(
              children: [
                Expanded(
                  child: Text(
                    _bottomHint(),
                    style: const TextStyle(
                        fontSize: 12, color: Color(0xFF8C8172)),
                  ),
                ),
                OutlinedButton(
                  onPressed: _resetQuestion,
                  child: const Text('重置本题'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
