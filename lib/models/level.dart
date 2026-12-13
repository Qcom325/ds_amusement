/// 关卡类型：教学关（演示数据结构操作）/ 主题关（应用题目）。
enum LevelType { tutorial, challenge }

/// 一关的数据模型。
///
/// 一条直线闯关：教学关 orderNo=0 排在最左，主题关 1..N 依次往右。
/// 第 k 关的前置就是第 k-1 关，所以不需要单独存"前置关卡 id"字段。
class Level {
  const Level({
    required this.id,
    required this.themeId,
    required this.orderNo,
    required this.type,
    required this.name,
    this.content = '',
  });

  /// 关卡唯一编号（对应以后数据库 levels 表的主键）。
  final int id;

  /// 属于哪个主题（1=链表）。
  final int themeId;

  /// 顺序号：0=教学关，1..N=主题关。既表示前置关系，又决定地图位置。
  final int orderNo;

  /// 教学关还是主题关，决定点进去开哪个页面。
  final LevelType type;

  /// 关卡名，显示在地图节点上。
  final String name;

  /// 关卡内容：教学关是步骤脚本标识，主题关是题干。第一版可先留空。
  final String content;

  /// 是不是教学关（写起来比每次比较 type 方便）。
  bool get isTutorial => type == LevelType.tutorial;

  /// 地图上的 x 坐标：一条直线，由 orderNo 推算，不存字段。
  /// 起点 120，每关间隔 200。第 0 关在 x=120，第 1 关 x=320，以此类推。
  double get mapX => 120 + orderNo * 200.0;
}
