import '../models/ds_theme.dart';

/// 课程树主题定义（原文件丢失，按幸存代码的约束重建）。
///
/// 可确定的约束：
/// - 目录页徽章显示「已通关 N / 5」，且卡片按 cardX(0..4) 排 5 张 → 共 5 个主题；
/// - level_data.dart 的 themeId：1=链表、2=栈、3=队列、4=树、5=图；
/// - 目录页卡片图标 case 1..5 依次为 link/layers/menu/account_tree/device_hub，
///   与上面的 id 一一对应；
/// - 线性结构组（线性三卡：链表、栈、队列）在前，非线性组（树、图）在后，
///   顺序与 DsTheme.group 的 linear/nonlinear 划分一致；
/// - 解锁链（用户确认）：链表 → 栈 → 队列 → 树 → 图，逐级前置。
///
/// 唯一无法从代码反推的是卡片上的两行描述文案 [DsTheme.coreTrait]，
/// 这里先按各结构的经典特征填写，若要对齐 Pixso 原稿可直接改文案，
/// 不影响任何逻辑。
const List<DsTheme> kThemes = [
  DsTheme(
    id: 1,
    name: '链表',
    group: ThemeGroup.linear,
    coreTrait: '结点手拉手，靠指针串成一条线',
    // 课程树的根主题，可直接进入。
    prerequisiteThemeId: null,
  ),
  DsTheme(
    id: 2,
    name: '栈',
    group: ThemeGroup.linear,
    coreTrait: '后进先出，像一摞叠起来的盘子',
    prerequisiteThemeId: 1,
  ),
  DsTheme(
    id: 3,
    name: '队列',
    group: ThemeGroup.linear,
    coreTrait: '先进先出，像排队买票的窗口',
    prerequisiteThemeId: 2,
  ),
  DsTheme(
    id: 4,
    name: '树',
    group: ThemeGroup.nonlinear,
    coreTrait: '一对多，从根往下层层分叉',
    prerequisiteThemeId: 3,
  ),
  DsTheme(
    id: 5,
    name: '图',
    group: ThemeGroup.nonlinear,
    coreTrait: '多对多，任意结点之间都能相连',
    prerequisiteThemeId: 4,
  ),
];

/// 按主题 id 找主题；前置链里的 id 一定存在，故找不到时直接抛错。
DsTheme themeById(int id) => kThemes.firstWhere((theme) => theme.id == id);
