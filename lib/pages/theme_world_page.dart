import 'package:flutter/material.dart';

import '../data/catalog_data.dart';
import '../data/level_data.dart';
import '../logic/level_unlock.dart';
import '../models/level.dart';
import '../state/learner_progress.dart';
import '../levels/linked_list/双链合一/pages/merge_challenge_page.dart';
import 'placeholder_level_page.dart';
import '../levels/queue/入队出队教学/pages/queue_tutorial_page.dart';
import '../levels/stack/进栈出栈教学/pages/stack_tutorial_page.dart';
import '../levels/linked_list/尾插法教学/pages/tutorial_page.dart';
import '../levels/linked_list/龟兔判环/pages/cycle_challenge_page.dart';
import '../levels/queue/迷宫探路/pages/maze_challenge_page.dart';
import '../levels/queue/轮转出队/pages/rotate_challenge_page.dart';
import '../levels/stack/后缀还原/pages/postfix_challenge_page.dart';
import '../levels/stack/出栈顺序/pages/pop_order_challenge_page.dart';
import '../levels/tree/树的遍历/pages/tree_tutorial_page.dart';
import '../levels/tree/遍历打卡/pages/traversal_challenge_page.dart';
import '../levels/tree/BST寻宝/pages/bst_challenge_page.dart';
import '../theme.dart';

/// 主题地图页（原文件丢失，按幸存代码的约定重建）。
///
/// 幸存代码给出的硬约束：
/// - 目录页点主题后跳这里，构造参数是 [themeId] + [progress]；
/// - 所有关卡页的注释都写着「通关回地图 + 落库由 theme_world_page 提供」，
///   且成功弹窗 pop 掉自己后才调 onFinish —— 所以 [onFinish] 只需落库 + pop 本页；
/// - 关卡三态走纯函数 levelStateOf，节点横坐标走 Level.mapX。
///
/// 这是唯一一处把 level.content 字符串映射到具体页面的「路由表」。
class ThemeWorldPage extends StatelessWidget {
  const ThemeWorldPage({
    super.key,
    required this.themeId,
    required this.progress,
  });

  final int themeId;
  final LearnerProgress progress;

  static const Color _cCompleted = Color(0xFF7FA35A);
  static const Color _cUnlocked = Color(0xFF4A90D9);
  static const Color _cLocked = Color(0xFFA79E8D);
  static const Color _cTrack = Color(0xFFD6CBB6);
  static const double _nodeW = 150;
  static const double _nodeH = 96;
  static const double _nodeY = 130;
  static const double _canvasW = 760;
  static const double _canvasH = 340;

  @override
  Widget build(BuildContext context) {
    final theme = themeById(themeId);
    final levels = levelsOfTheme(themeId);

    return Scaffold(
      appBar: AppBar(
        title: Text('${theme.name}世界'),
        backgroundColor: const Color(0xFFFFFDF6),
        foregroundColor: const Color(0xFF3A2E1F),
      ),
      backgroundColor: const Color(0xFFFFFDF6),
      body: ListenableBuilder(
        listenable: progress,
        builder: (context, _) {
          final completed = levels
              .where((l) => progress.completedLevelIds.contains(l.id))
              .length;
          return Column(
            children: [
              const SizedBox(height: 12),
              Text(
                '${theme.name} · 已通关 $completed / ${levels.length} 关',
                style: const TextStyle(
                  fontFamily: kFontFamily,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF3A2E1F)),
              ),
              const SizedBox(height: 4),
              const Text(
                '通关一关，解锁下一关',
                style: TextStyle(fontFamily: kFontFamily, fontWeight: FontWeight.w500, fontSize: 12, color: Color(0xFF8C8172)),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: _canvasW,
                      height: _canvasH,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: CustomPaint(
                              painter: _TrackPainter(count: levels.length),
                            ),
                          ),
                          for (final level in levels)
                            Positioned(
                              left: level.mapX,
                              top: _nodeY,
                              child: _LevelNode(
                                level: level,
                                state: levelStateOf(
                                    level, progress.completedLevelIds),
                                onTap: () => _openLevel(context, level),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              _legend(),
            ],
          );
        },
      ),
    );
  }

  Widget _legend() {
    Widget item(Color c, String label) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 12,
              height: 12,
              decoration:
                  BoxDecoration(color: c, borderRadius: BorderRadius.circular(3)),
            ),
            const SizedBox(width: 5),
            Text(label,
                style: const TextStyle(fontFamily: kFontFamily, fontWeight: FontWeight.w500, fontSize: 12, color: Color(0xFF8C8172))),
          ],
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          item(_cCompleted, '已完成'),
          const SizedBox(width: 20),
          item(_cUnlocked, '可玩'),
          const SizedBox(width: 20),
          item(_cLocked, '未解锁'),
        ],
      ),
    );
  }

  void _openLevel(BuildContext context, Level level) {
    final state = levelStateOf(level, progress.completedLevelIds);
    if (state == LevelState.locked) {
      final prevId = previousLevelIdOf(level);
      final prevName = prevId == null ? '上一关' : levelById(prevId)?.name ?? '上一关';
      showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('尚未解锁'),
          content: Text('请先完成「$prevName」。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('知道了'),
            ),
          ],
        ),
      );
      return;
    }
    // 先取导航器引用再 push：关卡页通关回调在异步落库后还要 pop 关卡页，
    // 用稳定的 NavigatorState 而不是跨异步持有 BuildContext。
    final navigator = Navigator.of(context);
    final page = _pageFor(level, () => _finishLevel(navigator, level));
    if (page == null) return;
    navigator.push<void>(
      MaterialPageRoute<void>(builder: (_) => page),
    );
  }

  /// 关卡内容字符串 → 具体页面。这张表是原项目里被丢失的关键路由。
  Widget? _pageFor(Level level, VoidCallback finish) {
    switch (level.content) {
      case 'tail_insert':
        return TutorialPage(level: level, onFinish: finish);
      case 'merge_sorted':
        return MergeChallengePage(level: level, onFinish: finish);
      case 'cycle_detect':
        return CycleChallengePage(level: level, onFinish: finish);
      case 'queue_tutorial':
        return QueueTutorialPage(onFinish: finish);
      case 'maze_bfs':
        return MazeChallengePage(level: level, onFinish: finish);
      case 'rotate_dequeue':
        return RotateChallengePage(level: level, onFinish: finish);
      case 'stack_tutorial':
        return StackTutorialPage(onFinish: finish);
      case 'pop_order':
        return PopOrderChallengePage(level: level, onFinish: finish);
      case 'postfix_restore':
        return PostfixChallengePage(level: level, onFinish: finish);
      case 'tree_traversal_tutorial':
        return TreeTutorialPage(onFinish: finish);
      case 'traversal_check':
        return TraversalChallengePage(level: level, onFinish: finish);
      case 'bst_search':
        return BstChallengePage(level: level, onFinish: finish);
      default:
        // 'wip' 与 '（题干待填）' 都进占位页，明确告诉玩家还没做好。
        return PlaceholderLevelPage(level: level);
    }
  }

  /// 关卡页成功弹窗已自行 pop，所以这里的 pop 关的是关卡页本身，回到地图。
  /// [navigator] 在 push 关卡页之前就取好（稳定的 NavigatorState），
  /// 避免跨 await 持有 BuildContext。
  Future<void> _finishLevel(NavigatorState navigator, Level level) async {
    await progress.markLevelPassed(level.id);
    if (navigator.canPop()) navigator.pop();
  }
}

/// 关卡节点：卡面显示序号 + 关卡名，三态配色，锁定态叠一个小锁。
class _LevelNode extends StatelessWidget {
  const _LevelNode({
    required this.level,
    required this.state,
    required this.onTap,
  });

  final Level level;
  final LevelState state;
  final VoidCallback onTap;

  Color get _color {
    switch (state) {
      case LevelState.completed:
        return ThemeWorldPage._cCompleted;
      case LevelState.unlocked:
        return ThemeWorldPage._cUnlocked;
      case LevelState.locked:
        return ThemeWorldPage._cLocked;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLocked = state == LevelState.locked;
    return SizedBox(
      width: ThemeWorldPage._nodeW,
      height: ThemeWorldPage._nodeH,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _color, width: 2.5),
              boxShadow: [
                BoxShadow(
                    color: _color.withOpacity(0.35),
                    offset: const Offset(0, 4),
                    blurRadius: 10),
              ],
            ),
            padding: const EdgeInsets.all(10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      state == LevelState.completed
                          ? Icons.check_circle
                          : isLocked
                              ? Icons.lock
                              : Icons.play_circle_fill,
                      size: 20,
                      color: _color,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      level.isTutorial ? '教学关' : '主题关 ${level.orderNo}',
                      style: TextStyle(
                        fontFamily: kFontFamily,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: _color),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  level.name,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: TextStyle(
                    fontFamily: kFontFamily,
                    fontWeight: FontWeight.w500,
                    fontSize: 13,
                    height: 1.35,
                    color: isLocked
                        ? ThemeWorldPage._cLocked
                        : const Color(0xFF3A2E1F),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 关卡之间的连线轨道。
class _TrackPainter extends CustomPainter {
  const _TrackPainter({required this.count});

  final int count;

  @override
  void paint(Canvas canvas, Size size) {
    final y = ThemeWorldPage._nodeY + ThemeWorldPage._nodeH / 2;
    final paint = Paint()
      ..color = ThemeWorldPage._cTrack
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    if (count < 2) return;
    final firstX = 120 + ThemeWorldPage._nodeW / 2;
    final lastX = 120 + (count - 1) * 200.0 + ThemeWorldPage._nodeW / 2;
    canvas.drawLine(Offset(firstX, y), Offset(lastX, y), paint);
  }

  @override
  bool shouldRepaint(covariant _TrackPainter old) => old.count != count;
}
