import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'level_data.dart';

/// 数据库辅助类：负责建库、建表、灌关卡数据，以及通关记录的读写。
///
/// 单用户游戏，所以 progress 表不需要 learner_id。
/// 用单例保证全 App 只有一个数据库实例。
class DatabaseHelper {
  DatabaseHelper._(); // 私有构造函数，禁止外部 new
  static final DatabaseHelper instance = DatabaseHelper._();

  static const String _dbName = 'ds_amusement.db';
  // v2：关卡结构改为"每主题 = 教学关 + 2 主题关"，并新增队列/栈/树/图主题的
  // 关卡。v3：链表主题关 1 落地（id=2 的 content 从占位改为 merge_sorted）。
  // v4：链表主题关 2 落地（id=3 的 content 从占位改为 cycle_detect）。
  // v5：队列主题关 1 落地（id=6 的 content 改为 convert_pipeline）。
  // v6：转换关双落地——队列主题关 1 改玩法为前缀→中缀（id=6 content 改为
  //     prefix_restore）；栈主题关 1 落地（id=9 content 改为 postfix_restore）。
  // 注：队列主题关 2 后来改为「迷宫探路」，id=6 content 在代码 kLevels 里
  //     已是 maze_bfs；关卡内容一律以代码为准，此处仅留历史版本轨迹。
  // 老库必须重建 levels 表，否则关卡表里还是旧占位数据。
  static const int _dbVersion = 6;

  // 表名常量，避免到处写字符串拼错
  static const String tableLevels = 'levels';
  static const String tableProgress = 'progress';

  Database? _database;

  // 测试用：指向内存数据库路径；正式运行为 null（用默认磁盘路径）。
  String? _overridePath;

  /// 仅用于测试：改用内存数据库。
  /// 这样每个测试文件各有一份独立数据库，不会因共用磁盘文件而互相锁死。
  Future<void> useInMemoryDatabaseForTest() async {
    await _database?.close();
    _database = null;
    _overridePath = inMemoryDatabasePath;
  }

  /// 获取数据库实例：第一次调用时打开并建表，之后复用。
  Future<Database> get database async {
    final db = _database;
    if (db != null) return db;
    final opened = await _open();
    _database = opened;
    return opened;
  }

  Future<Database> _open() async {
    // 测试时用内存库路径；正式运行时 getDatabasesPath 返回各平台合法目录：
    // 安卓是 App 私有目录，Windows/Linux 是工作目录下的 .dart_tool。
    final path = _overridePath ?? p.join(await getDatabasesPath(), _dbName);
    return openDatabase(
      path,
      version: _dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  /// 建.levels 表的 SQL（onCreate 与 onUpgrade 共用，避免两处写重）。
  Future<void> _createLevelsTable(Database db) async {
    await db.execute('''
      CREATE TABLE $tableLevels (
        id INTEGER PRIMARY KEY,
        theme_id INTEGER NOT NULL,
        order_no INTEGER NOT NULL,
        type TEXT NOT NULL,
        name TEXT NOT NULL,
        content TEXT NOT NULL
      )
    ''');
    // 把写死的关卡灌进 levels 表。
    // enum 存成字符串（tutorial / challenge），因为 SQLite 没有 enum 类型。
    for (final level in kLevels) {
      await db.insert(tableLevels, {
        'id': level.id,
        'theme_id': level.themeId,
        'order_no': level.orderNo,
        'type': level.type.name,
        'name': level.name,
        'content': level.content,
      });
    }
  }

  /// 数据库第一次创建时执行：建两张表 + 灌入关卡数据。
  Future<void> _onCreate(Database db, int version) async {
    // levels：关卡定义（对应写死的 kLevels）
    await _createLevelsTable(db);

    // progress：通关记录。单用户，一关一条记录。attempts 先预留。
    await db.execute('''
      CREATE TABLE $tableProgress (
        level_id INTEGER PRIMARY KEY,
        passed INTEGER NOT NULL DEFAULT 0,
        attempts INTEGER NOT NULL DEFAULT 0
      )
    ''');
  }

  /// 老库升级：v1 只有链表 4 关（含已废弃的 id=4）；v2 换成
  /// "每主题 = 教学关 + 2 主题关"的全主题关卡；v3 链表主题关 1 的
  /// content 从占位改为 merge_sorted；v4 链表主题关 2 的 content
  /// 从占位改为 cycle_detect；v5 队列主题关 1 的 content 改为
  /// convert_pipeline；v6 转换关双落地（id=6 改 prefix_restore、
  /// id=9 落地 postfix_restore）。此后 id=6 在代码中改为 maze_bfs
  /// （迷宫探路），以 kLevels 为准。升级都直接重建 levels 表
  /// （关卡数据全部来自代码里的 kLevels，重建即与代码一致）。
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 3) {
      await db.execute('DROP TABLE IF EXISTS $tableLevels');
      await _createLevelsTable(db);
      // 旧 id=4 的通关记录对应的关卡已不存在，清掉孤儿进度，
      // 免得它躺在表里干扰主题完成判定。
      final validIds = kLevels.map((l) => l.id).toList();
      final placeholders = List.filled(validIds.length, '?').join(',');
      await db.delete(
        tableProgress,
        where: 'level_id NOT IN ($placeholders)',
        whereArgs: validIds,
      );
    } else if (oldVersion < 6) {
      // v3 以后：id 没有增减，只需重建 levels 表，进度记录不用动。
      await db.execute('DROP TABLE IF EXISTS $tableLevels');
      await _createLevelsTable(db);
    }
  }

  /// 查某关是否已通关。
  Future<bool> isLevelPassed(int levelId) async {
    final db = await database;
    final rows = await db.query(
      tableProgress,
      columns: ['level_id'],
      where: 'level_id = ? AND passed = 1',
      whereArgs: [levelId],
    );
    return rows.isNotEmpty;
  }

  /// 取出所有已通关的关卡 id（启动时一次性加载进内存镜像）。
  Future<Set<int>> loadCompletedLevelIds() async {
    final db = await database;
    final rows = await db.query(
      tableProgress,
      columns: ['level_id'],
      where: 'passed = 1',
    );
    return rows.map((row) => row['level_id'] as int).toSet();
  }

  /// 把某关标记为通关。已存在则更新（conflictAlgorithm）。
  Future<void> markLevelPassed(int levelId) async {
    final db = await database;
    await db.insert(
      tableProgress,
      {
        'level_id': levelId,
        'passed': 1,
        'attempts': 1,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// 统计某主题已通关的关卡数（用于地图进度和主题完成判定）。
  Future<int> passedCountForTheme(int themeId) async {
    final db = await database;
    // 两张表联查：levels 提供主题归属，progress 提供是否通关。
    final rows = await db.rawQuery(
      '''
      SELECT COUNT(*) AS count
      FROM $tableLevels AS l
      INNER JOIN $tableProgress AS p ON l.id = p.level_id
      WHERE l.theme_id = ? AND p.passed = 1
      ''',
      [themeId],
    );
    // COUNT 返回的是整数，Sqflite.firstIntValue 帮我们从结果里取出来。
    return Sqflite.firstIntValue(rows) ?? 0;
  }

  /// 判断某主题是否全部通关（完成教学关 + 所有主题关）。
  /// 逻辑：关卡总数 == 已通关数。
  Future<bool> isThemeComplete(int themeId) async {
    final db = await database;
    final totalRows = await db.rawQuery(
      'SELECT COUNT(*) AS count FROM $tableLevels WHERE theme_id = ?',
      [themeId],
    );
    final total = Sqflite.firstIntValue(totalRows) ?? 0;
    if (total == 0) return false; // 没有关卡的主题不算完成
    final passed = await passedCountForTheme(themeId);
    return passed >= total;
  }

  /// 清库（仅用于测试：让每个测试从干净状态开始）。
  Future<void> clearAll() async {
    final db = await database;
    await db.delete(tableProgress);
  }
}
