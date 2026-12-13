import 'package:flutter/foundation.dart';

import '../data/catalog_data.dart';
import '../data/database_helper.dart';
import '../data/level_data.dart';

/// 学习者进度：内存缓存 + 数据库持久化。
///
/// 界面同步读 [completedThemeIds]（内存缓存），保证 build() 不阻塞；
/// 启动时 [loadFromDatabase] 把数据库里已完成的主题填进缓存；
/// 标记完成时 [markThemeCompleted] 先落库、再更新缓存。
/// 这样"两套进度"合并成一套：数据库是唯一真相源，内存只是它的镜像。
class LearnerProgress extends ChangeNotifier {
  LearnerProgress({
    this.learnerId = 1,
    this.nickname = '游客',
    Set<int>? initialCompletedThemeIds,
    Set<int>? initialCompletedLevelIds,
  })  : _completedThemeIds = initialCompletedThemeIds != null
            ? Set<int>.from(initialCompletedThemeIds)
            : <int>{},
        _completedLevelIds = initialCompletedLevelIds != null
            ? Set<int>.from(initialCompletedLevelIds)
            : <int>{};

  final int learnerId;
  final String nickname;

  final Set<int> _completedThemeIds;
  final Set<int> _completedLevelIds;

  /// 界面读这个（只读视图）。同步返回，不碰数据库。
  Set<int> get completedThemeIds => Set<int>.unmodifiable(_completedThemeIds);

  /// 已完成关卡 id 的只读视图，地图页用它判断每关三态。
  Set<int> get completedLevelIds => Set<int>.unmodifiable(_completedLevelIds);

  /// App 启动时调用：从数据库加载已完成的主题到内存缓存。
  ///
  /// 主题是否完成由数据库判定（该主题所有关卡都通关才算完成，方案 B）。
  Future<void> loadFromDatabase() async {
    final helper = DatabaseHelper.instance;
    // 主题完成情况和关卡完成情况一次性都加载进内存镜像。
    for (final theme in kThemes) {
      if (await helper.isThemeComplete(theme.id)) {
        _completedThemeIds.add(theme.id);
      }
    }
    _completedLevelIds.addAll(await helper.loadCompletedLevelIds());
    notifyListeners();
  }

  /// 标记某关通关：落库 + 更新内存镜像。
  ///
  /// 落库后立刻重算该关所属主题是否全部通关：打完主题的最后一关时，
  /// 目录页不用重启就能看到下一个主题解锁（队列依赖链表完成）。
  Future<void> markLevelPassed(int levelId) async {
    await DatabaseHelper.instance.markLevelPassed(levelId);
    _completedLevelIds.add(levelId);
    final level = levelById(levelId);
    if (level != null &&
        await DatabaseHelper.instance.isThemeComplete(level.themeId)) {
      _completedThemeIds.add(level.themeId);
    }
    notifyListeners();
  }

  /// 标记某主题完成：把该主题所有关卡落库，再更新内存缓存。
  ///
  /// 目前给目录页的调试按钮用；正式版应由"教学关 + 所有主题关通关"触发。
  Future<void> markThemeCompleted(int themeId) async {
    final helper = DatabaseHelper.instance;
    // 主题完成 = 该主题所有关卡通关，所以把每一关都写进 progress 表。
    for (final level in levelsOfTheme(themeId)) {
      await helper.markLevelPassed(level.id);
    }
    if (_completedThemeIds.add(themeId)) {
      notifyListeners();
    }
  }
}
