import 'insert_flow.dart';

/// 队列教学画布的阶段：
///  init   静止状态（开场旁白 / 一次操作完成后的常规画面）
///  appear 新节点在队列上方浮现（入队第 1 步）
///  enter  新节点从上方滑入队尾（入队第 2 步）
///  leave  队头元素淡出、其余元素左移补位（出队）
enum QueuePhase { init, appear, enter, leave }

/// 队列画布的界面快照：某一时刻该显示什么。
///
/// 与链表的 InsertFrame 同思路：页面每一步 setState 换一帧，
/// 画布（QueueScene）只负责把这一帧画出来，自己不存任何状态。
class QueueFrame {
  const QueueFrame({
    required this.phase,
    required this.lines,
    required this.nodes,
    this.floating,
    this.appearProgress = 1.0,
    this.enterProgress = 0.0,
    this.leaveProgress = 0.0,
    this.highlightNode = -1,
  });

  final QueuePhase phase;

  /// 对话（复用链表的 Line / SpeakerAnchor：气泡画在画布内，
  /// speaker 为「旁白」的行由页面画在下方的旁白框里）。
  final List<Line> lines;

  /// 当前队列里的元素（队头在下标 0，队尾在下标 length-1）。
  final List<String> nodes;

  /// 正在入队的新节点（appear/enter 阶段才有）。
  final String? floating;

  /// appear 阶段：新节点浮现进度 0~1。
  final double appearProgress;

  /// enter 阶段：新节点滑入队尾的进度 0~1。
  final double enterProgress;

  /// leave 阶段：队头淡出 + 其余左移的进度 0~1。
  final double leaveProgress;

  /// 高亮的节点下标（-1 表示无）。
  final int highlightNode;
}

/// 队列教学的初始队列（每个操作页都从这 3 个元素开始）。
const List<String> kQueueDemoList = <String>['8', '15', '42'];

/// 引导演示用的入队数据。
const String kQueueGuideData = '66';

/// 校验入队数据，返回错误文案；合法返回 null。
String? validateQueueData(String raw) {
  final data = raw.trim();
  if (data.isEmpty) {
    return '总得有点内容才能入队呀。';
  }
  if (data.length > 6) {
    return '数据太长啦，节点框里放不下，6 个字符以内最好看。';
  }
  return null;
}
