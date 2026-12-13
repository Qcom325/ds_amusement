import 'dart:math';

/// 链表主题关 2「龟兔判环」——关卡数据与规则（纯逻辑，不含任何界面代码）。
///
/// 链表用数组表示：
///  - 节点下标 0..x-1，玩家看到的编号 = 下标 + 1（1 号、2 号……）；
///  - next[i] = i 号节点指向的下一个节点下标；-1 表示指向「结束牌」。
///
/// 随机生成规则（方案 A：链表长度对玩家保密）：
///  - x ∈ [6, 19]；
///  - 有环 / 无环各一半概率；
///  - 有环时环入口 ≥ 2 号节点（下标 ≥ 1）、环长 ≥ 2，
///    避免"开局两个指针都站在 1 号节点"被误算成相遇。
class CyclePuzzle {
  CyclePuzzle({
    required this.next,
    required this.hasCycle,
    required this.entryIndex,
  });

  /// next[i]：i 号节点（下标）指向的下一个节点下标；-1 = 结束牌。
  final List<int> next;

  final bool hasCycle;

  /// 有环时，环入口节点的下标（≥1）；无环时为 -1，无意义。
  final int entryIndex;

  int get nodeCount => next.length;

  /// 随机生成一道题。
  static CyclePuzzle generate(Random rng) {
    final x = 6 + rng.nextInt(14); // 6..19
    final next = List<int>.filled(x, 0);
    // 先按"无环"串好：0→1→…→x-1→结束牌。
    for (var i = 0; i < x - 1; i++) {
      next[i] = i + 1;
    }
    next[x - 1] = -1;

    if (!hasCycleFlag(rng)) {
      return CyclePuzzle(next: next, hasCycle: false, entryIndex: -1);
    }

    // 有环：把最后一根箭头从"结束牌"改指回环入口。
    // 入口下标 ∈ [1, x-2]（即 2 号..x-1 号），保证环长 = x-入口 ≥ 2。
    final entry = 1 + rng.nextInt(x - 2);
    next[x - 1] = entry;
    return CyclePuzzle(next: next, hasCycle: true, entryIndex: entry);
  }

  static bool hasCycleFlag(Random rng) => rng.nextBool();
}

/// 停止事件：无 = 还在走；metEnd = 兔子走到结束牌；metEach = 两针相遇。
enum CycleStop { none, metEnd, metEach }

/// 一局的状态：两个指针的位置与步数。
///
/// 坐标约定：位置用节点下标表示，-1 表示"在结束牌上"。
/// 步数 = 跨过几根箭头（走过几个节点）。
class CycleState {
  CycleState(this.puzzle)
      : harePos = 0,
        tortPos = 0,
        hareSteps = 0,
        tortSteps = 0,
        maxSeen = 0,
        stop = CycleStop.none;

  final CyclePuzzle puzzle;

  int harePos; // 兔子所在节点下标，-1 = 结束牌
  int tortPos; // 乌龟所在节点下标（本关乌龟永远到不了结束牌）
  int hareSteps; // 兔子已走的格数
  int tortSteps; // 乌龟已走的格数
  int maxSeen; // 兔子到过的最大下标（总览条"发现式"显示用）

  CycleStop stop;

  bool get isStopped => stop != CycleStop.none;

  /// 点「下一步」：兔子先一格一格跳 2 格，乌龟再走 1 格。
  ///
  /// 停止判定（按发生顺序）：
  ///  1. 兔子任一小步落到结束牌 → metEnd（游戏立刻停，乌龟本回合不走）；
  ///  2. 兔子任一小步正好踩到乌龟 → metEach（中途踩到也算相遇）；
  ///  3. 乌龟走完落到兔子所在节点 → metEach。
  /// 每次只把距离挪动 1 格，所以相遇一定是"正好踩上"，不会跳过对方。
  void step() {
    if (isStopped) return;

    for (var i = 0; i < 2 && !isStopped; i++) {
      if (harePos < 0) break;
      harePos = puzzle.next[harePos];
      hareSteps++;
      if (harePos < 0) {
        // 兔子撞到结束牌。
        stop = CycleStop.metEnd;
        return;
      }
      if (harePos > maxSeen) maxSeen = harePos;
      if (harePos == tortPos) {
        stop = CycleStop.metEach;
        return;
      }
    }

    if (tortPos >= 0) {
      tortPos = puzzle.next[tortPos];
      tortSteps++;
      if (tortPos >= 0 && tortPos == harePos) {
        stop = CycleStop.metEach;
      }
    }
  }
}
