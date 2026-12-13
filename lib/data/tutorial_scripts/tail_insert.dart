import '../../models/level_step.dart';

/// 链表尾插法的教学脚本：把一个新结点 3 插到链表 [1, 2] 的尾部。
///
/// 拆成 4 步，每步给出画面状态和解说。第一版只做静态步进，
/// 点"下一步"切换画面；动画以后再加，脚本不用改。
const List<LevelStep> kTailInsertSteps = [
  LevelStep(
    title: '第 1 步：准备新结点',
    narration: '先造一个新结点，值是 3。它现在还孤零零的，没有接进链表。',
    values: [1, 2],
    pendingNew: true,
  ),
  LevelStep(
    title: '第 2 步：找到尾结点',
    narration: '从头往后走，找到 next 指向 null 的结点——它就是尾结点 2。',
    values: [1, 2],
    highlightIndex: 1, // 高亮结点 2
    pendingNew: true,
  ),
  LevelStep(
    title: '第 3 步：接上新结点',
    narration: '把尾结点 2 的 next 指向新结点 3，这一步就完成插入了。',
    values: [1, 2],
    highlightIndex: 1,
    pendingNew: true,
  ),
  LevelStep(
    title: '第 4 步：完成',
    narration: '现在链表是 1 → 2 → 3，新结点 3 成了新的尾结点。',
    values: [1, 2, 3], // 新结点已接进链表
    highlightIndex: 2, // 高亮新尾结点
    pendingNew: false,
  ),
];

/// 按脚本标识取教学步骤。以后其他操作（头插、删除等）往这里加分支。
List<LevelStep> stepsForScript(String scriptKey) {
  switch (scriptKey) {
    case 'tail_insert':
      return kTailInsertSteps;
    default:
      return const <LevelStep>[];
  }
}
