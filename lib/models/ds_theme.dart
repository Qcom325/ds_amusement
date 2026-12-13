enum ThemeGroup { linear, nonlinear }

class DsTheme {
  const DsTheme({
    required this.id,
    required this.name,
    required this.group,
    required this.coreTrait,
    this.prerequisiteThemeId,
  });

  final int id;
  final String name;
  final ThemeGroup group;
  final String coreTrait;

  /// 为空表示课程树上可直接进入。
  final int? prerequisiteThemeId;
}
