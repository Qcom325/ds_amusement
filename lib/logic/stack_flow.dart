import 'insert_flow.dart';

/// 栈教学画布的阶段（与 QueuePhase 同构）：
///  init   静止状态（开场旁白 / 一次操作完成后的常规画面）
///  appear 新节点在「栈的左侧」浮现（入栈第 1 步）
///  enter  栈顶指针先上移一格，新节点再从左侧滑入栈顶（入栈第 2 步）
///  leave  栈顶指针先下移一格，栈顶元素再向上滑出淡出（出栈；其余元素不动）
enum StackPhase { init, appear, enter, leave }

/// 栈画布的界面快照：某一时刻该显示什么。
///
/// 与 QueueFrame 同思路：页面每一步 setState 换一帧，
/// 画布（StackScene）只负责把这一帧画出来，自己不存任何状态。
class StackFrame {
  const StackFrame({
    required this.phase,
    required this.lines,
    required this.nodes,
    this.floating,
    this.appearProgress = 1.0,
    this.enterProgress = 0.0,
    this.leaveProgress = 0.0,
    this.topPointer = 0.0,
    this.highlightNode = -1,
  });

  final StackPhase phase;

  /// 对话（复用链表的 Line / SpeakerAnchor：气泡画在画布内，
  /// speaker 为「旁白」的行由页面画在下方的旁白框里）。
  final List<Line> lines;

  /// 当前栈里的元素（下标 0 是栈底，下标 length-1 是栈顶）。
  final List<String> nodes;

  /// 正在入栈的新节点（appear/enter 阶段才有）。
  final String? floating;

  /// appear 阶段：新节点在栈左侧浮现的进度 0~1。
  final double appearProgress;

  /// enter 阶段：新节点从左侧滑入栈顶的进度 0~1。
  final double enterProgress;

  /// leave 阶段：栈顶元素向上滑出淡出的进度 0~1。
  final double leaveProgress;

  /// 栈顶指针（右侧「→ 栈顶」箭头）先行移动的进度 0~1。
  ///  - enter：从旧栈顶格上移到新的栈顶空位格（先让出位置）；
  ///  - leave：从栈顶格下移到下一格（先下移，再让节点消失）。
  /// 0 = 仍指向当前栈顶格，1 = 已到目标格。页面的 enter/leave 动画把
  /// 一次点击拆成前后两段，先推这个进度、再推节点进度，实现「先移指针、再动节点」。
  final double topPointer;

  /// 高亮的节点下标（-1 表示无）。
  final int highlightNode;
}

/// 栈教学的初始栈（每个操作页都从这 3 个元素开始）。
const List<String> kStackDemoList = <String>['8', '15', '42'];

/// 引导演示用的入栈数据。
const String kStackGuideData = '66';

/// 校验入栈数据，返回错误文案；合法返回 null。
String? validateStackData(String raw) {
  final data = raw.trim();
  if (data.isEmpty) {
    return '总得有点内容才能入栈呀。';
  }
  if (data.length > 6) {
    return '数据太长啦，节点框里放不下，6 个字符以内最好看。';
  }
  return null;
}
