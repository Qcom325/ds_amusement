import 'package:flutter/material.dart';

import '../models/level.dart';
import '../theme.dart';

/// 占位关卡页：主题关（题干待填）与尚未实现教学脚本的主题教学关
/// 点进去都到这里，明确告诉玩家"还没做好"，而不是错误地进入别的教学。
class PlaceholderLevelPage extends StatelessWidget {
  const PlaceholderLevelPage({super.key, required this.level});

  final Level level;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(level.name)),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.construction, size: 48, color: Color(0xFFD8923F)),
            const SizedBox(height: 16),
            Text(
              level.isTutorial ? '这一关的教学还在施工中，敬请期待！' : '这一关的题目还在编写中，敬请期待！',
              style: const TextStyle(
                fontFamily: kFontFamily,
                fontWeight: FontWeight.w500,
                  fontSize: 15,
                  height: 1.6,
                  color: Color(0xFF5F5E5A)),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('返回地图'),
            ),
          ],
        ),
      ),
    );
  }
}
