import '../models/level.dart';

/// 关卡数据：先写死在代码里验证结构，跑通后再迁到数据库 levels 表。
///
/// 每个主题固定 3 关：1 个教学关（orderNo=0）+ 2 个主题关（orderNo=1..2）。
/// 关卡 id 规划（跳过 4：旧版里 id=4 是链表主题关 3，老库 progress 里可能
/// 有它的通关记录，复用会让新关卡"出生即通关"，所以从 5 起分配新 id）：
///   链表 1..3、队列 5..7、栈 8..10、树 11..13、图 14..16。
const List<Level> kLevels = [
  // ── 链表（themeId=1）─────────────────────────────
  Level(
    id: 1,
    themeId: 1,
    orderNo: 0,
    type: LevelType.tutorial,
    name: '教学：尾插法',
    content: 'tail_insert', // 教学脚本标识，指向 tutorial_page 的链表教学
  ),
  Level(
    id: 2,
    themeId: 1,
    orderNo: 1,
    type: LevelType.challenge,
    name: '主题关：双链合一',
    content: 'merge_sorted', // 指向 merge_challenge_page 的合并有序链表题
  ),
  Level(
    id: 3,
    themeId: 1,
    orderNo: 2,
    type: LevelType.challenge,
    name: '主题关：龟兔判环',
    content: 'cycle_detect', // 指向 cycle_challenge_page 的龟兔判环题
  ),

  // ── 队列（themeId=3）─────────────────────────────
  Level(
    id: 5,
    themeId: 3,
    orderNo: 0,
    type: LevelType.tutorial,
    name: '教学：入队与出队',
    content: 'queue_tutorial', // 指向 queue_tutorial_page 的队列教学
  ),
  Level(
    id: 7,
    themeId: 3,
    orderNo: 1,
    type: LevelType.challenge,
    name: '主题关：轮转出队',
    content: 'rotate_dequeue', // 指向 rotate_challenge_page 的轮转出队题
  ),
  Level(
    id: 6,
    themeId: 3,
    orderNo: 2,
    type: LevelType.challenge,
    name: '主题关：迷宫探路',
    content: 'maze_bfs', // 指向 maze_challenge_page 的 BFS 迷宫探路题
  ),

  // ── 栈（themeId=2）────────────────────────────────
  Level(
    id: 8,
    themeId: 2,
    orderNo: 0,
    type: LevelType.tutorial,
    name: '教学：进栈与出栈',
    content: 'stack_tutorial', // 指向 stack_tutorial_page 的栈教学
  ),
  Level(
    id: 10,
    themeId: 2,
    orderNo: 1,
    type: LevelType.challenge,
    name: '主题关：出栈顺序',
    content: 'pop_order', // 指向 pop_order_challenge_page 的出栈顺序题
  ),
  Level(
    id: 9,
    themeId: 2,
    orderNo: 2,
    type: LevelType.challenge,
    name: '主题关：后缀还原',
    content: 'postfix_restore', // 指向 postfix_challenge_page 的后缀→中缀题
  ),

  // ── 树（themeId=4）───────────────────────────────
  Level(
    id: 11,
    themeId: 4,
    orderNo: 0,
    type: LevelType.tutorial,
    name: '教学：树的遍历',
    content: 'tree_traversal_tutorial', // 指向 tree_tutorial_page 的三页教学
  ),
  Level(
    id: 12,
    themeId: 4,
    orderNo: 1,
    type: LevelType.challenge,
    name: '主题关：遍历打卡',
    content: 'traversal_check', // 指向 traversal_challenge_page 的遍历序列题
  ),
  Level(
    id: 13,
    themeId: 4,
    orderNo: 2,
    type: LevelType.challenge,
    name: '主题关：BST 寻宝',
    content: 'bst_search', // 指向 bst_challenge_page 的二叉搜索树查找题
  ),

  // ── 图（themeId=5）───────────────────────────────
  Level(
    id: 14,
    themeId: 5,
    orderNo: 0,
    type: LevelType.tutorial,
    name: '教学：图的行走',
    content: 'wip',
  ),
  Level(
    id: 15,
    themeId: 5,
    orderNo: 1,
    type: LevelType.challenge,
    name: '主题关 1',
    content: '（题干待填）',
  ),
  Level(
    id: 16,
    themeId: 5,
    orderNo: 2,
    type: LevelType.challenge,
    name: '主题关 2',
    content: '（题干待填）',
  ),
];

/// 按主题 id 取出它的所有关卡，按 orderNo 从小到大排（地图从左到右的顺序）。
List<Level> levelsOfTheme(int themeId) {
  return kLevels.where((level) => level.themeId == themeId).toList()
    ..sort((a, b) => a.orderNo.compareTo(b.orderNo));
}

/// 按关卡 id 找关卡，找不到返回 null。
Level? levelById(int id) {
  for (final level in kLevels) {
    if (level.id == id) return level;
  }
  return null;
}
