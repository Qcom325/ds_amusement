import 'package:flutter/material.dart';

import '../../../models/level.dart';
import 'pipeline_flow.dart';
import 'pipeline_scene.dart';

/// 文案：通关后的收尾讲解（前缀配队列，对照栈配后缀）。
const String kPipelineLessonText =
    '前缀式天生配队列：按顺序出队，永远填最左边的空位——'
    '这正是前缀记法的定义，空位自己会长出整棵算式，'
    '你只负责决定括号加在哪。\n\n'
    '对照一下栈主题的「后缀还原」：后缀式配栈——数字攒着，'
    '运算符一来就合并栈顶两块。两种记法，各配一种结构。';

/// 队列主题关 1「转换流水线」：把前缀算式还原成中缀算式。
///
/// 玩家操作 = 点队头牌出队 + 在拼装面板里决定括号。
/// 全部出队且根拼装完成 → 过题；三题全过 → 通关回地图。
class PipelineChallengePage extends StatefulWidget {
  const PipelineChallengePage({
    super.key,
    required this.level,
    required this.onFinish,
  });

  final Level level;
  final VoidCallback onFinish; // 通关：回地图 + 落库（theme_world_page 提供）

  @override
  State<PipelineChallengePage> createState() => _PipelineChallengePageState();
}

class _PipelineChallengePageState extends State<PipelineChallengePage> {
  int _questionIndex = 0;
  late PipelineState _state;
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
    _state = PipelineState(kPipelineQuestions[index]);
    _leftParen = false;
    _rightParen = false;
    _panelOpen = false;
    _narration = _introText(index);
  }

  void _resetQuestion() {
    setState(() => _loadQuestion(_questionIndex));
  }

  String _introText(int index) {
    final q = kPipelineQuestions[index];
    if (index == 0) {
      return '前缀式：运算符写在两个数的前面。「${q.tokens.join(' ')}」'
          '就是 ${q.answer} ——先说要做什么运算，再说数。\n'
          '玩法：点发光的队头牌出队。数字填进构造区发蓝光的空位；'
          '运算符占住空位、把它裂成左右两半（图上标了「左」「右」）。'
          '前缀式的秘密：下一张牌永远填最左边的空位，'
          '画布上的蓝色箭头会指给你看。';
    }
    return '第 ${index + 1} 题：把前缀式「${q.tokens.join(' ')}」还原成中缀。'
        '规则不变：数字填最左空位，运算符裂槽，凑齐两块就拼装。';
  }

  /// L1 读法条：把前缀式逐张翻译成"先说运算、再说数"的读法，
  /// 每读一张高亮当前 token，让玩家把符号位置和读音对上。
  Widget _readingStrip() {
    final tokens = kPipelineQuestions[_questionIndex].tokens;
    final done = _state.tokenIndex;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF7F3),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          const Text('读法：',
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F766E))),
          Expanded(
            child: Wrap(
              spacing: 6,
              children: [
                for (var i = 0; i < tokens.length; i++)
                  _readChip(tokens[i], i < done, i == done),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _readChip(String tok, bool read, bool current) {
    final isOp = tok == '+' || tok == '*';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: current
            ? const Color(0xFF4A90D9)
            : read
                ? const Color(0xFFE8E4DA)
                : Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: current
              ? const Color(0xFF4A90D9)
              : const Color(0xFFB5D4F4),
        ),
      ),
      child: Text(
        isOp ? (tok == '+' ? '＋ 加' : '× 乘') : tok,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: current
              ? Colors.white
              : read
                  ? const Color(0xFF9A948A)
                  : const Color(0xFF0C447C),
        ),
      ),
    );
  }

  // ── 交互 ─────────────────────────────────────────────

  /// 点队列牌（画布 onTapUp 调用；pos 是画布坐标系里的位置）。
  void _onCanvasTap(Offset pos) {
    final idx =
        PipelineScene.tokenIndexAt(pos, _state.question.tokens.length);
    if (idx == null) return;
    final PipelineResult result;
    if (_state.allTokensDone) {
      result = _state.dequeue(); // 返回"这题的牌都出完啦"
    } else if (idx != _state.tokenIndex) {
      result = PipelineResult(
        PipelineOutcome.tapWrongCard,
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
  void _applyResult(PipelineResult result) {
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
    if (_questionIndex == kPipelineQuestions.length - 1) {
      _showSuccessDialog();
    } else {
      _showQuestionPassedDialog();
    }
  }

  // ── 弹窗 ─────────────────────────────────────────────

  /// 单题过关（还有下一题）。
  void _showQuestionPassedDialog() {
    final q = kPipelineQuestions[_questionIndex];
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
          kPipelineLessonText,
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
    final node = _state.pendingNode!;
    final l = node.left!.piece!;
    final r = node.right!.piece!;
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
            '拼装面板：用 ${node.op} 拼左右两块 —— 要穿括号吗？',
            style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Color(0xFF2F6FBB)),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _parenToggle(
                    '左边', l, _leftParen,
                    () => setState(() => _leftParen = !_leftParen)),
              ),
              const SizedBox(width: 8),
              Text(
                node.op!,
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _parenToggle(
                    '右边', r, _rightParen,
                    () => setState(() => _rightParen = !_rightParen)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // L4 教学：实时预览"当前括号选择"拼出的式子和它的值，
          // 让玩家在确认前就看到括号对结果的影响。
          _mergePreview(node.op!, l.text, r.text),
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
      String side, PrefixPiece piece, bool value, VoidCallback onToggle) {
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

  /// L4 教学：把当前开关拼出的式子求值展示（口诀常驻）。
  /// 玩家不用等到答错才知道括号错了——选的时候就能看到值变没变。
  Widget _mergePreview(String op, String left, String right) {
    final text = '${_leftParen ? '(' : ''}$left${_leftParen ? ')' : ''}'
        '$op'
        '${_rightParen ? '(' : ''}$right${_rightParen ? ')' : ''}';
    final value = evalInfix(text);
    return Column(
      children: [
        Text('口诀：顶层是「＋」的半成品要参加「×」才穿括号；纯数字永远不穿。',
            style: const TextStyle(fontSize: 11, color: Color(0xFF8C8172))),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: const Color(0xFFF1EFE8),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            '现在拼出：$text = $value',
            style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Color(0xFF3B3A36)),
          ),
        ),
      ],
    );
  }


  String _bottomHint() {
    if (_state.hasPendingPanel) return '在拼装面板里做决定';
    if (_state.finished) return '还原完成！';
    return '还剩 ${_state.question.tokens.length - _state.tokenIndex} 张牌';
  }

  @override
  Widget build(BuildContext context) {
    final q = kPipelineQuestions[_questionIndex];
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
              '第 ${_questionIndex + 1}/${kPipelineQuestions.length} 题 · '
              '前缀式：${q.tokens.join(' ')}',
              style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF444441)),
            ),
            const SizedBox(height: 6),
            // L1 读法条：逐张翻译前缀式，随出队推进高亮。
            _readingStrip(),
            const SizedBox(height: 6),
            // 画布：固定 800×260，FittedBox 等比缩进剩余空间；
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
                    child: PipelineScene(state: _state),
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
