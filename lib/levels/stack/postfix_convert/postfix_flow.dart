/// 栈主题关 1「后缀还原」——后缀算式 → 中缀算式（纯逻辑，无界面代码）。
///
/// 玩家逐张点队头的 token 牌出队：
///  - 数字 → 直接压进栈（半成品）；
///  - 运算符 → 弹出栈顶两块：先弹的当【右】边的数、后弹的当【左】边的数；
///    两块都是纯数字 → 不用决策，自动拼成一块压回栈；
///    有子表达式参与 → 弹出「拼装面板」：两个开关决定左右两块
///    要不要穿括号，确认后合成一块压回栈。
///
/// 括号规则（题目只用 + 和 *，一条就够）：
///  顶层是 + 的半成品要参加乘法（*）→ 穿括号；其余情况都不用。
///  形式化：孩子需要括号 ⟺ 孩子是子表达式 且 顶层优先级 < 运算符优先级。
///
/// 全部 token 出队、栈里只剩一块 → 还原成功。
class PostfixQuestion {
  const PostfixQuestion({required this.tokens, required this.answer});

  /// 后缀式 token 序列（一位数字，运算符只用 + *）。
  final List<String> tokens;

  /// 标准中缀答案（展示用；过程中的括号拦截已保证结果一致）。
  final String answer;
}

/// 三道题（由浅入深，与前缀关镜像）：
///  ① 3 4 + → 3+4：送分，学会出队/压栈/自动拼；
///  ② 3 4 * 2 + → 3*4+2：合并顺序（先弹=右）+ "乘法包不加括号"的决策；
///  ③ 1 5 + 3 4 + * → (1+5)*(3+4)：两边都要穿括号的决策。
const List<PostfixQuestion> kPostfixQuestions = [
  PostfixQuestion(tokens: ['3', '4', '+'], answer: '3+4'),
  PostfixQuestion(tokens: ['3', '4', '*', '2', '+'], answer: '3*4+2'),
  PostfixQuestion(
    tokens: ['1', '5', '+', '3', '4', '+', '*'],
    answer: '(1+5)*(3+4)',
  ),
];

/// 运算符优先级：数字越大越急。
int precedenceOf(String op) => op == '*' ? 2 : 1;

/// 半成品表达式：数字，或已经拼装完成的子式。
class PostfixPiece {
  const PostfixPiece(this.text, this.topPrecedence);

  /// 展示文本，如 "3"、"3*4"、"(1+5)*(3+4)"。
  final String text;

  /// 顶层运算符的优先级；纯数字为 null。
  final int? topPrecedence;

  bool get isNumber => topPrecedence == null;
}

/// 一次等待拼装的合并：运算符 + 已弹出栈的左右两块。
class PostfixPendingMerge {
  const PostfixPendingMerge(this.op, this.left, this.right);

  final String op;
  final PostfixPiece left; // 后弹的（栈里更靠下的）
  final PostfixPiece right; // 先弹的（栈顶）
}

/// 一次操作的结果种类（页面据此更新旁白 / 打开面板 / 判定结束）。
enum PostfixOutcome {
  numberPushed, // 数字压栈
  autoMerged, // 纯数字两块自动拼（无决策）
  panelPending, // 拼装面板打开（等待玩家决策）
  mergeWrong, // 括号选错，被拦下（面板保持打开）
  mergeOk, // 拼装成功，压回栈
  tapWrongCard, // 点的不是队头那张 / 牌已出完
  tapWhilePending, // 拼装面板还没做完就去点牌
}

/// 一次操作的返回：结果种类 + 该轮旁白。
class PostfixResult {
  const PostfixResult(this.outcome, this.narration);

  final PostfixOutcome outcome;
  final String narration;
}

/// 一局的状态。
class PostfixState {
  PostfixState(this.question)
      : tokenIndex = 0,
        stack = <PostfixPiece>[],
        wrongTries = 0,
        panelCount = 0;

  final PostfixQuestion question;

  int tokenIndex; // 下一个待出队的 token 下标
  final List<PostfixPiece> stack; // 半成品栈（末尾 = 栈顶）
  PostfixPendingMerge? pending; // 等待拼装面板确认的合并
  int wrongTries; // 当前面板里选错的次数（第 2 次起提示口诀）
  int panelCount; // 打开过几次拼装面板（第一次旁白教学"先弹=右"）

  bool get allTokensDone => tokenIndex >= question.tokens.length;
  bool get hasPendingPanel => pending != null;

  /// 全部出队、栈里只剩一块、没有面板挂着 → 还原成功。
  bool get finished =>
      allTokensDone && !hasPendingPanel && stack.length == 1;

  String? get currentToken =>
      allTokensDone ? null : question.tokens[tokenIndex];

  /// 点队头牌出队。
  PostfixResult dequeue() {
    if (hasPendingPanel) {
      return const PostfixResult(PostfixOutcome.tapWhilePending,
          '先把下面的拼装面板做完，再继续出队。');
    }
    if (allTokensDone) {
      return const PostfixResult(
          PostfixOutcome.tapWrongCard, '这题的牌都出完啦。');
    }
    final tok = question.tokens[tokenIndex];
    if (tok == '+' || tok == '*') {
      // 合法后缀式到这里时栈里必有它的两个操作数；留个防御分支。
      if (stack.length < 2) {
        return const PostfixResult(PostfixOutcome.tapWrongCard,
            '运算符需要两块半成品，栈里还不够。');
      }
      final right = stack.removeLast(); // 先弹 = 右边的数
      final left = stack.removeLast(); // 后弹 = 左边的数
      tokenIndex++;
      if (left.isNumber && right.isNumber) {
        // 纯数字对：不用括号，自动拼。
        final text = '${left.text}$tok${right.text}';
        stack.add(PostfixPiece(text, precedenceOf(tok)));
        final done = finished;
        return PostfixResult(
          PostfixOutcome.autoMerged,
          done
              ? '弹出「${right.text}」「${left.text}」（先弹=右边），'
                  '拼成「$text」——整条式子还原完成！'
              : '弹出「${right.text}」「${left.text}」（先弹=右边），'
                  '拼成「$text」压回栈。',
        );
      }
      pending = PostfixPendingMerge(tok, left, right);
      wrongTries = 0;
      panelCount++;
      final msg = panelCount == 1
          ? '$tok 弹走栈顶两块拼装——记住：先弹的「${right.text}」当右边，'
              '后弹的「${left.text}」当左边。在拼装面板里决定括号！'
          : '$tok 弹走栈顶两块（先弹=右边，后弹=左边）。'
              '在拼装面板里决定括号！';
      return PostfixResult(PostfixOutcome.panelPending, msg);
    }
    // 数字：直接压栈。
    stack.add(PostfixPiece(tok, null));
    tokenIndex++;
    return PostfixResult(
        PostfixOutcome.numberPushed, '数字 $tok 压进栈。');
  }

  /// 孩子是否需要括号：是子表达式且顶层优先级 < 运算符。
  bool _needsParen(PostfixPiece piece, String op) =>
      !piece.isNumber && piece.topPrecedence! < precedenceOf(op);

  String _compose(PostfixPendingMerge p, bool lp, bool rp) =>
      '${lp ? '(' : ''}${p.left.text}${lp ? ')' : ''}'
      '${p.op}'
      '${rp ? '(' : ''}${p.right.text}${rp ? ')' : ''}';

  /// 拼装面板的「确认」。
  PostfixResult confirmMerge(bool leftParen, bool rightParen) {
    final p = pending;
    if (p == null) {
      return const PostfixResult(PostfixOutcome.mergeOk, '没有等待拼装的面板。');
    }
    final wantLeft = _needsParen(p.left, p.op);
    final wantRight = _needsParen(p.right, p.op);
    if (leftParen != wantLeft || rightParen != wantRight) {
      wrongTries++;
      final wrongText = _compose(p, leftParen, rightParen);
      final rightText = _compose(p, wantLeft, wantRight);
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
      return PostfixResult(PostfixOutcome.mergeWrong, msg);
    }
    final text = _compose(p, leftParen, rightParen);
    stack.add(PostfixPiece(text, precedenceOf(p.op)));
    pending = null;
    wrongTries = 0;
    return PostfixResult(
      PostfixOutcome.mergeOk,
      finished ? '拼好了「$text」——整条式子还原完成！' : '拼好了「$text」，压回栈。',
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
