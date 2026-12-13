/// 指针编号约定：-1=head；0..n-1=第 i 个节点的 next；-2=新节点 next；-99=无。
const int kPointerNone = -99;
const int kPointerHead = -1;
const int kPointerNew = -2;

/// "增"操作的阶段。update 是"改"关的数据替换动画阶段；
/// remove 是"删"关的跳指/淡出/补齐动画阶段。
enum InsertPhase { init, appear, walk, point, insert, update, remove, done }

/// 教学关卡类型：查 / 改 / 增 / 删。
enum LessonType { search, update, insert, delete }

/// 说话者锚点：决定漫画气泡的尖角指向画布上的谁。
enum SpeakerAnchor { head, headStart, newNode, pointer, pointerStart, node, narrator }

/// 一条对话（谁说的 + 说什么 + 气泡指向谁 + 指向第几个节点）。
class Line {
  const Line(
    this.speaker,
    this.text, {
    this.anchor = SpeakerAnchor.narrator,
    this.anchorIndex = -1,
  });
  final String speaker;
  final String text;
  final SpeakerAnchor anchor;
  final int anchorIndex;
}

/// "增"这一步的界面快照：某一时刻该显示什么。
class InsertFrame {
  const InsertFrame({
    required this.phase,
    required this.lines,
    required this.nodes,
    this.floating,
    this.highlightPointer = kPointerNone,
    this.highlightNode = -1,
    this.newTarget = kPointerNone,
    this.arrowProgress = 1.0,
    this.gapProgress = 0.0,
    this.failed = false,
    // 插入分镜用
    this.insertStage = 0,
    this.insertionIndex = -1,
    this.moveProgress = 0.0,
    this.settleProgress = 0.0,
    this.rerouteProgress = 0.0,
    // "改"关数据替换动画用
    this.changeIndex = -1,
    this.changeProgress = 0.0,
    this.changeTo,
    // "删"关动画用
    this.removeIndex = -1,
    this.removeStage = 0,
    this.removeProgress = 0.0,
  });

  final InsertPhase phase;
  final List<Line> lines;
  final List<int?> nodes;
  final int? floating;
  final int highlightPointer;
  final int highlightNode;
  final int newTarget;
  final double arrowProgress;
  final double gapProgress;
  final bool failed;

  /// 插入分镜的步骤：0=无,1=后续节点后退,2=新节点移入,3=归位完成。
  final int insertStage;

  /// 新节点最终插入的下标（1-based 的 index-1）。
  final int insertionIndex;

  /// 新节点从上方移入空位的进度 0~1。
  final double moveProgress;

  /// 新结点样式归位（蓝色高亮→普通）进度 0~1。
  final double settleProgress;

  /// 高亮指针改指向新节点的过渡进度 0~1。
  final double rerouteProgress;

  /// "改"关：正在替换数据的节点下标（-1 表示无）。
  final int changeIndex;

  /// "改"关：旧数据淡出、新数据淡入的进度 0~1。
  final double changeProgress;

  /// "改"关：替换后的新数据。
  final int? changeTo;

  /// "删"关：正在删除的节点下标（-1 表示无）。
  final int removeIndex;

  /// "删"关动画步骤：0=无, 1=前驱指针拐弯跳过, 2=被删节点淡出, 3=后序节点左移补齐。
  final int removeStage;

  /// "删"关动画进度 0~1。
  final double removeProgress;
}

/// 初始链表（数据随意，用 10/20/30 方便看）。
const List<int> kDemoList = <int>[10, 20, 30];

/// 位置 i（1 开始）对应的指针编号：
/// i=1 → head；i=2 → 第 1 个节点的 next；…；i=n+1 → 第 n 个节点（尾）的 next。
int pointerForPosition(int i) => i == 1 ? kPointerHead : i - 2;

/// 位置 i 对应的"下一个节点下标"（新节点要指向它）：
/// i=1 → 指向原第 1 个节点（下标 0）；i=k → 指向原第 k 个节点（下标 k-1）；
/// i=n+1 → 指向空（-1）。
int targetNodeForPosition(int i, int length) => i > length ? -1 : i - 1;

/// 校验位置，返回错误文案；合法返回 null。
String? validatePosition(int index, int length) {
  if (index <= 0) {
    return '第$index个？这可不行，一个节点的位置怎么能不是正数呢。';
  }
  if (index > length + 1) {
    return '站在我后面的位置就是位置最大的，第${length + 1}个节点了，'
        '你要站在第$index个可没办法。';
  }
  return null;
}

/// 查找/修改/删除位置校验（1..length，比增少一个"末尾+1"的合法位）。
String? validateSearchPosition(int index, int length) {
  if (index <= 0) {
    return '第$index个？这可不行，一个节点的位置怎么能不是正数呢。';
  }
  if (index > length) {
    return '链表一共只有$length个节点，你要找第$index个可没有哦。';
  }
  return null;
}

/// 一个教学关卡的定义。
class LessonDef {
  const LessonDef(this.type, this.title, this.guideIndex, this.guideData,
      {this.needsData = false});
  final LessonType type;
  final String title;

  /// 引导演示用的 index。
  final int guideIndex;

  /// 引导演示用的 data（查关不用，置 0）。
  final int guideData;

  /// 是否需要 data 输入框（改增要，查不要）。
  final bool needsData;
}

/// 教学关卡表：查 → 改 → 增 → 删（顺序即学习顺序）。
const List<LessonDef> kLessons = <LessonDef>[
  LessonDef(LessonType.search, '查找', 2, 0),
  LessonDef(LessonType.update, '修改', 2, 99, needsData: true),
  LessonDef(LessonType.insert, '插入', 2, 12, needsData: true),
  LessonDef(LessonType.delete, '删除', 2, 0),
];
