import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'pages/catalog_page.dart';
import 'state/learner_progress.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Windows/Linux 桌面端：sqflite 原生插件不支持桌面，需切换到 FFI 实现。
  // 安卓/iOS/网页不执行这段，仍用各自原生实现。
  if (defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.linux) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  // 游戏锁定横屏：地图结点、教学关卡都需要宽视野。
  // 桌面端/网页此设置无效（窗口尺寸由用户控制），但安卓真机生效。
  await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  // 启动时先从数据库加载已完成的主题，再进界面（重开 App 进度还在）。
  final progress = LearnerProgress();
  await progress.loadFromDatabase();
  runApp(DsAmusementApp(progress: progress));
}

class DsAmusementApp extends StatelessWidget {
  const DsAmusementApp({super.key, required this.progress});

  final LearnerProgress progress;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '数据结构游乐园',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      home: CatalogPage(progress: progress),
    );
  }
}
