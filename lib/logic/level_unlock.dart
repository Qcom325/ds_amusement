import '../data/level_data.dart';
import '../models/level.dart';

/// 关卡三态：已完成（绿）/ 可玩（蓝）/ 锁定（灰）。
enum LevelState { completed, unlocked, locked }

/// 判断一关当前处于什么状态。纯函数，不碰数据库，方便测试。
///
/// 一条直线闯关规则：
/// - 已通关 → completed
/// - 教学关（orderNo=0）→ unlocked（进了地图就能玩）
/// - 主题关 → 前一关（orderNo-1）通关才 unlocked，否则 locked
LevelState levelStateOf(Level level, Set<int> completedLevelIds) {
  if (completedLevelIds.contains(level.id)) {
    return LevelState.completed;
  }
  if (level.orderNo == 0) {
    return LevelState.unlocked;
  }
  final previousId = previousLevelIdOf(level);
  if (previousId != null && completedLevelIds.contains(previousId)) {
    return LevelState.unlocked;
  }
  return LevelState.locked;
}

/// 找同一主题里 orderNo 比当前小 1 的那一关（即直线上的前一关）。
int? previousLevelIdOf(Level level) {
  for (final candidate in kLevels) {
    if (candidate.themeId == level.themeId &&
        candidate.orderNo == level.orderNo - 1) {
      return candidate.id;
    }
  }
  return null;
}
