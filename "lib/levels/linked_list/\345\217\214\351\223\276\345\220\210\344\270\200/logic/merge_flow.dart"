/// 链表主题关 1「双链合一」：逻辑模型 + 全部判定规则。
///
/// 场景：两条从小到大的链表（A：1→3→5→7，B：2→4→6→8），共 8 个节点
/// 摆在固定位置上、**永不移动**。玩家只改"指针"，把两条链合并成一条
/// 从小到大的链：从「结果」指南针出发，一个牵一个，停在结束牌上。
///
/// 指针分两类，目标统一编码（>=0 是节点下标，-1 表示结束牌）：
///  - 三个指南针：A头 / B头 / 结果（每条链的入口）；
///  - 每个节点自己的 next。
/// 同一个节点可以同时被多个指针指着；但任何节点都必须至少被一个
/// 指针指着（"悬空保护"在页面层做：会悬空的改指向直接弹窗撤销）。

/// 指南针是哪一条链的头。
enum Compass { a, b, result }

/// 一个"可点的指针"：指南针或某节点的 next。
class PointerRef {
  const PointerRef.compass(this.compass)
      : isNext = false,
        node = -1;
  const PointerRef.next(this.node)
      : compass = Compass.a,
        isNext = true;

  final bool isNext;
  final int node; // isNext 为 true 时：节点的画布下标
  final Compass compass;

  @override
  bool operator ==(Object other) =>
      other is PointerRef &&
      other.isNext == isNext &&
      other.node == node &&
      other.compass == compass;

  @override
  int get hashCode => Object.hash(isNext, node, compass);
}

/// 「完成」检查的三道关卡（按顺序检查，错哪条说哪条）。
enum MergeCheck { legal, complete, ordered }

/// 关卡状态。全部可变，页面层在 setState 里就地修改。
class MergeState {
  MergeState.initial()
      : headA = 0,
        headB = 4,
        headResult = endMarker,
        next = List<int>.from(initialNext);

  /// 结束牌的统一编码（它不是节点，用 -1 表示）。
  static const int endMarker = -1;
  static const int nodeCount = 8;

  /// 节点值：下标 0..3 是 A 链（从小到大），4..7 是 B 链（从小到大）。
  /// 两链合并正确答案就是 1..8，全部不同，有序检查不会歧义。
  static const List<int> values = [1, 3, 5, 7, 2, 4, 6, 8];

  /// 初始 next：两条链各自串好，都停在结束牌上。
  static const List<int> initialNext = [
    1, 2, 3, endMarker, // A 链：1→3→5→7→结束
    5, 6, 7, endMarker, // B 链：2→4→6→8→结束
  ];

  final List<int> next;
  int headA;
  int headB;
  int headResult;

  /// 读某个指针当前的目标。
  int targetOf(PointerRef p) => p.isNext
      ? next[p.node]
      : switch (p.compass) {
          Compass.a => headA,
          Compass.b => headB,
          Compass.result => headResult,
        };

  /// 改某个指针的目标（不做检查——检查在页面层做，这里只管改）。
  void setPointer(PointerRef p, int target) {
    if (p.isNext) {
      next[p.node] = target;
    } else {
      switch (p.compass) {
        case Compass.a:
          headA = target;
        case Compass.b:
          headB = target;
        case Compass.result:
          headResult = target;
      }
    }
  }

  /// 数一数现在有多少个指针指着 [nodeIdx]（悬空判定用）。
  int inDegree(int nodeIdx) {
    var count = 0;
    for (final n in next) {
      if (n == nodeIdx) count++;
    }
    if (headA == nodeIdx) count++;
    if (headB == nodeIdx) count++;
    if (headResult == nodeIdx) count++;
    return count;
  }

  /// 从「结果」指南针出发沿 next 走，返回走过的节点下标序列。
  /// 链不合法（越界或绕环——步数超过节点总数还没到结束牌）返回 null。
  List<int>? resultChain() {
    final path = <int>[];
    final seen = <int>{};
    var cur = headResult;
    while (cur != endMarker) {
      if (cur < 0 || cur >= nodeCount || !seen.add(cur)) return null;
      path.add(cur);
      cur = next[cur];
    }
    return path;
  }
}

/// 依次检查：合法 → 完整 → 有序。返回第一个没过的项目，全过返回 null。
MergeCheck? firstFailedCheck(MergeState s) {
  final path = s.resultChain();
  // 1. 合法性：从「结果」出发能一个牵一个走到结束牌，中途不绕环。
  if (path == null) return MergeCheck.legal;
  // 2. 完整性：8 个节点全部在链上（合法链无重复，数长度即可）。
  if (path.length < MergeState.nodeCount) return MergeCheck.complete;
  // 3. 有序性：从头到尾从小到大。
  for (var i = 1; i < path.length; i++) {
    if (MergeState.values[path[i - 1]] >= MergeState.values[path[i]]) {
      return MergeCheck.ordered;
    }
  }
  return null;
}

/// 开场任务旁白（也是"重置本题"后的旁白）。
const String kMergeTaskText =
    '两条从小到大的链表，请把它们合并成一条仍然从小到大的链：'
    '让「结果」指南针出发，一个牵一个走到结束牌，8 个节点全部上链。';

/// 操作说明（常驻在画布下方的小字）。
const String kMergeRuleText =
    '操作：先点一个「指针」选中它（每行最左边的指南针，或节点的右半格），'
    '再点一个「数字格」（或结束牌）让它改指过去。'
    '目标必须正被某个指针指着；改指向也不能让任何节点悬空。';
