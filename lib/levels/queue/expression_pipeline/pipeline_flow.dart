/// 队列主题关 1「转换流水线」——前缀算式 → 中缀算式（纯逻辑，无界面代码）。
///
/// 玩家逐张点队头的 token 牌出队：
///  - 数字 → 填进构造区"最左边的空位"（前缀记法的天生性质：不管套多深，
///    下一个读到的牌永远填最左边的空位）；
///  - 运算符 → 占住空位，并把这个空位裂成左右两个子空位（接着先填左边）；
///  - 某个运算符的左右两块半成品都凑齐时 → 弹出「拼装面板」：
///    两个开关决定左右两块要不要穿括号，确认后合成一块。
///    两块都是纯数字时不用决策，自动拼（数字永远不需要括号）。
///
/// 括号规则（题目只用 + 和 *，一条就够）：
///  顶层是 + 的半成品要参加乘法（*）→ 穿括号；其余情况都不用。
///  形式化：孩子需要括号 ⟺ 孩子是子表达式 且 顶层优先级 < 父运算符优先级。
///
/// 全部 token 出队、根空位拼装完成 → 还原成功。
class PipelineQuestion {
  const PipelineQuestion({required this.tokens, required this.answer});

  /// 前缀式 token 序列（一位数字，运算符只用 + *）。
  final List<String> tokens;

  /// 标准中缀答案（展示用；过程中的括号拦截已保证结果一致）。
  final String answer;
}

/// 三道题（由浅入深）：
///  ① + 3 4 → 3+4：送分，学会出队/填槽（纯数字自动拼，全程无决策）；
///  ② + * 3 4 2 → 3*4+2：嵌套槽 + "乘法包不加括号"的一次决策；
///  ③ * + 1 5 + 3 4 → (1+5)*(3+4)：两边都要穿括号的决策。
const List<PipelineQuestion> kPipelineQuestions = [
  PipelineQuestion(tokens: ['+', '3', '4'], answer: '3+4'),
  PipelineQuestion(tokens: ['+', '*', '3', '4', '2'], answer: '3*4+2'),
  PipelineQuestion(
    tokens: ['*', '+', '1', '5', '+', '3', '4'],
    answer: '(1+5)*(3+4)',
  ),
];

/// 运算符优先级：数字越大越急。
int precedenceOf(String op) => op == '*' ? 2 : 1;

/// 半成品表达式：数字，或已经拼装完成的子式。
class PrefixPiece {
  const PrefixPiece(this.text, this.topPrecedence);

  /// 展示文本，如 "3"、"1+5"、"(1+5)*(3+4)"。
  final String text;

  /// 顶层运算符的优先级；纯数字为 null。
  final int? topPrecedence;

  bool get isNumber => topPrecedence == null;
}

/// 构造区的一个空位/节点。三种状态：空位 / 已放运算符（带左右子槽）/
/// 已填好半成品（数字或拼装完成）。
class PrefixNode {
  PrefixNode.empty();
  PrefixNode.operatorSlot(this.op)
      : left = PrefixNode.empty(),
        right = PrefixNode.empty();
  PrefixNode.pieceSlot(this.piece);

  String? op; // 运算符节点：占位的运算符
  PrefixNode? left; // 左子槽
  PrefixNode? right; // 右子槽
  PrefixPiece? piece; // 数字或拼装完成的半成品

  bool get isOperator => op != null;
  bool get isFilled => isOperator || piece != null;
}

/// 一次操作的结果种类（页面据此更新旁白 / 打开面板 / 判定结束）。
enum PipelineOutcome {
  filled, // 数字或运算符填入空位，且没有要拼装的
  panelPending, // 拼装面板打开（等待玩家决策）
  mergeWrong, // 括号选错，被拦下（面板保持打开）
  mergeOk, // 拼装成功
  tapWrongCard, // 点的不是队头那张
  tapWhilePending, // 拼装面板还没做完就去点牌
}

/// 一次操作的返回：结果种类 + 该轮旁白。
class PipelineResult {
  const PipelineResult(this.outcome, this.narration);

  final PipelineOutcome outcome;
  final String narration;
}

/// 一局的状态。
class PipelineState {
  PipelineState(this.question)
      : tokenIndex = 0,
        root = PrefixNode.empty(),
        wrongTries = 0;

  final PipelineQuestion question;

  int tokenIndex; // 下一个待出队的 token 下标
  PrefixNode root; // 构造区的根（一开始是一个空位）
  PrefixNode? pendingNode; // 等待拼装面板确认的运算符节点
  int wrongTries; // 当前面板里选错的次数（第 2 次起提示口诀）

  bool get allTokensDone => tokenIndex >= question.tokens.length;
  bool get hasPendingPanel => pendingNode != null;

  /// 全部出队、根拼装完成、没有面板挂着 → 还原成功。
  bool get finished =>
      allTokensDone && root.piece != null && !hasPendingPanel;

  String? get currentToken =>
      allTokensDone ? null : question.tokens[tokenIndex];

  /// 最左空位：先序遍历找第一个未填的节点。
  /// 这正是前缀记法的定义——下一个读到的牌永远填这里。
  PrefixNode? findActiveSlot() => _findEmpty(root);

  PrefixNode? _findEmpty(PrefixNode node) {
    if (!node.isFilled) return node;
    if (node.isOperator) {
      return _findEmpty(node.left!) ?? _findEmpty(node.right!);
    }
    return null;
  }

  /// 找一个"左右两块都是半成品、自己还没拼"的运算符节点。
  /// 由于拼装是即时的，这样的节点同一时刻最多一个。
  PrefixNode? _findCompletable(PrefixNode node) {
    if (node.isOperator) {
      final l = _findCompletable(node.left!);
      if (l != null) return l;
      final r = _findCompletable(node.right!);
      if (r != null) return r;
      if (node.piece == null &&
          node.left!.piece != null &&
          node.right!.piece != null) {
        return node;
      }
    }
    return null;
  }

  /// 拼装循环：找到凑齐的节点——纯数字对自动拼并继续向上找；
  /// 有子表达式参与 → 停下来等玩家在面板里决策。
  void _processCompletions() {
    while (true) {
      final node = _findCompletable(root);
      if (node == null) return;
      final l = node.left!.piece!;
      final r = node.right!.piece!;
      if (l.isNumber && r.isNumber) {
        node.piece = PrefixPiece(
          '${l.text}${node.op}${r.text}',
          precedenceOf(node.op!),
        );
        continue; // 自动拼完，父级可能也凑齐了
      }
      pendingNode = node;
      wrongTries = 0;
      return;
    }
  }

  /// 点队头牌出队。
  PipelineResult dequeue() {
    if (hasPendingPanel) {
      return const PipelineResult(PipelineOutcome.tapWhilePending,
          '先把下面的拼装面板做完，再继续出队。');
    }
    if (allTokensDone) {
      return const PipelineResult(PipelineOutcome.tapWrongCard, '这题的牌都出完啦。');
    }
    final active = findActiveSlot();
    if (active == null) {
      // 合法前缀式到不了这里（牌数和槽位严格匹配），纯防御。
      return const PipelineResult(PipelineOutcome.tapWrongCard, '构造区已经满了。');
    }
    final tok = question.tokens[tokenIndex];
    tokenIndex++;
    final String fillMsg;
    if (tok == '+' || tok == '*') {
      active.op = tok;
      active.left = PrefixNode.empty();
      active.right = PrefixNode.empty();
      fillMsg = '$tok 是运算符：占住这个空位，并把它裂成左右两个子空位'
          '（接下来先填左边）。';
    } else {
      active.piece = PrefixPiece(tok, null);
      fillMsg = '数字 $tok 填进亮着的空位。';
    }
    _processCompletions();
    if (pendingNode != null) {
      return PipelineResult(PipelineOutcome.panelPending,
          '${pendingNode!.op} 的两块凑齐了！'
          '在下面的拼装面板里决定要不要给它们穿括号。');
    }
    if (finished) {
      return const PipelineResult(PipelineOutcome.filled, '整个式子还原完成！');
    }
    return PipelineResult(PipelineOutcome.filled, fillMsg);
  }

  /// 孩子是否需要括号：是子表达式且顶层优先级 < 父运算符。
  bool _needsParen(PrefixPiece piece, String op) =>
      !piece.isNumber && piece.topPrecedence! < precedenceOf(op);

  String _compose(String op, PrefixPiece l, PrefixPiece r, bool lp, bool rp) =>
      '${lp ? '(' : ''}${l.text}${lp ? ')' : ''}'
      '$op'
      '${rp ? '(' : ''}${r.text}${rp ? ')' : ''}';

  /// 拼装面板的「确认」。
  PipelineResult confirmMerge(bool leftParen, bool rightParen) {
    final node = pendingNode;
    if (node == null) {
      return const PipelineResult(PipelineOutcome.mergeOk, '没有等待拼装的面板。');
    }
    final l = node.left!.piece!;
    final r = node.right!.piece!;
    final wantLeft = _needsParen(l, node.op!);
    final wantRight = _needsParen(r, node.op!);
    if (leftParen != wantLeft || rightParen != wantRight) {
      wrongTries++;
      final wrongText = _compose(node.op!, l, r, leftParen, rightParen);
      final rightText = _compose(node.op!, l, r, wantLeft, wantRight);
      final wrongVal = evalInfix(wrongText);
      final rightVal = evalInfix(rightText);
      var msg = wrongVal == rightVal
          ? '「$wrongText」的括号是多余的——正确写法是「$rightText」。'
              '再想想括号加在哪。'
          : '「$wrongText」会算成 $wrongVal，'
              '但原式的意思是「$rightText」= $rightVal。再想想括号加在哪。';
      if (wrongTries >= 2) {
        msg += '\n口诀：顶层是 + 的半成品要参加乘法（*）就得穿括号；'
            '纯数字永远不用。';
      }
      return PipelineResult(PipelineOutcome.mergeWrong, msg);
    }
    node.piece = PrefixPiece(
      _compose(node.op!, l, r, leftParen, rightParen),
      precedenceOf(node.op!),
    );
    pendingNode = null;
    wrongTries = 0;
    final text = node.piece!.text;
    _processCompletions();
    if (pendingNode != null) {
      return PipelineResult(PipelineOutcome.panelPending,
          '拼好了「$text」！父级 ${pendingNode!.op} 的两块也凑齐了，继续拼装。');
    }
    return PipelineResult(
      PipelineOutcome.mergeOk,
      finished ? '拼好了「$text」——整个式子还原完成！' : '拼好了「$text」。',
    );
  }
}

/// 计算一个中缀式的值（只有一位数字和 + * ( )），用于解释错误示范：
/// 让玩家亲眼看到"不加括号会算成另一个数"。
/// 递归下降：式 = 项（+ 项）*，项 = 因子（* 因子）*，因子 = 数字 | ( 式 )。
///
/// 注意：expr/term/factor 互相递归（括号里又回到 expr），而 Dart 的局部函数
/// 必须"先声明后使用"，排不出一个满足环的顺序；所以包成类，类方法不受
/// 声明顺序限制。
class _InfixEval {
  _InfixEval(this.s);

  final String s;
  int pos = 0;

  int eval() => expr();

  int expr() {
    var v = term();
    while (pos < s.length && s[pos] == '+') {
      pos++;
      v += term();
    }
    return v;
  }

  int term() {
    var v = factor();
    while (pos < s.length && s[pos] == '*') {
      pos++;
      v *= factor();
    }
    return v;
  }

  int factor() {
    if (s[pos] == '(') {
      pos++;
      final v = expr();
      pos++; // 跳过 ')'
      return v;
    }
    final v = int.parse(s[pos]);
    pos++;
    return v;
  }
}

int evalInfix(String s) => _InfixEval(s).eval();
