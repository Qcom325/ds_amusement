/// 教学关卡里的一步。
///
/// 关键设计：画面用"纯数据"描述（结点值列表 + 高亮位置 + 插入位置），
/// 不用 Widget 描述。这样步骤既能喂给画布显示，也能被测试检查。
class LevelStep {
  const LevelStep({
    required this.title,
    required this.narration,
    required this.values,
    this.highlightIndex,
    this.pendingNew = false,
    this.insertAtIndex,
    this.pendingData,
    this.headPointsToNew = false,
  });

  /// 这一步在做什么（小节标题）。
  final String title;

  /// 给玩家看的一句解说。
  final String narration;

  /// 此刻链表里有哪些结点（存值）。
  final List<int> values;

  /// 当前高亮哪个下标的结点（null 表示不高亮）。
  final int? highlightIndex;

  /// 旧版字段：是否显示待插入新结点（tail_insert 脚本用）。
  final bool pendingNew;

  /// 虚线框（待插入新结点）显示在第几个下标位置。
  final int? insertAtIndex;

  /// 虚线框里显示的数据值。
  final int? pendingData;

  /// head 头指针是否指向新结点（头插完成时强调头指针变化）。
  final bool headPointsToNew;
}
