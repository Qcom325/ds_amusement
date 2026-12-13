import '../data/catalog_data.dart';
import '../models/ds_theme.dart';

class UnlockDecision {
  const UnlockDecision.allow() : allowed = true, message = '';

  const UnlockDecision.deny(this.message) : allowed = false;

  final bool allowed;
  final String message;
}

/// 点课程树叶子（主题）时调用：先校验，再决定是否跳转。
UnlockDecision decideThemeUnlock({
  required DsTheme theme,
  required Set<int> completedThemeIds,
}) {
  final prerequisiteId = theme.prerequisiteThemeId;
  if (prerequisiteId == null) {
    return const UnlockDecision.allow();
  }
  if (completedThemeIds.contains(prerequisiteId)) {
    return const UnlockDecision.allow();
  }
  final prerequisiteName = themeById(prerequisiteId).name;
  return UnlockDecision.deny('请先完成「$prerequisiteName」的教学关卡');
}
