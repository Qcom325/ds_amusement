import 'package:flutter/material.dart';

import '../data/catalog_data.dart';
import '../logic/theme_unlock.dart';
import '../models/ds_theme.dart';
import '../state/learner_progress.dart';
import 'theme_world_page.dart';
import '../theme.dart';

/// 课程目录树 —— 按 Pixso 高保真稿（画板 1152×514，横屏）落地。
///
/// 实现方式：固定设计画布 + FittedBox 等比缩放。
/// 所有坐标/颜色/圆角/字号均来自设计稿数值表，便于后续对照调整。
/// 点击叶子的解锁校验逻辑不变（仍走 decideThemeUnlock）。
class CatalogPage extends StatefulWidget {
  const CatalogPage({super.key, required this.progress});

  final LearnerProgress progress;

  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<CatalogPage> {
  // ===== 设计稿画板尺寸（Pixso：1152 × 514）=====
  static const double designW = 1152;
  static const double designH = 514;

  // ===== 设计稿色板 =====
  static const Color cBackground = Color(0xFFFFFDF6); // 底色
  static const Color cTextDark = Color(0xFF3A2E1F); // 深棕标题
  static const Color cTextSub = Color(0xFF8C8172); // 次要文字
  static const Color cLine = Color(0xFFD6CBB6); // 连线

  // 绿色系（根节点 / 草地）
  static const Color cGreenBorder = Color(0xFF7FA35A);
  static const Color cGreenFill = Color(0xFFECF5E4);
  static const Color cGreenText = Color(0xFF3F5B2C);
  static const Color cSprout = Color(0xFF9BC47A);
  static const Color cGrass = Color(0xFFE7F3D8);

  // 蓝色系（解锁态关卡卡）
  static const Color cBlueBorder = Color(0xFF4A90D9);
  static const Color cBlueFill = Color(0xFFDCEBFA);
  static const Color cBlueTitle = Color(0xFF1F3F66);
  static const Color cBlueDesc = Color(0xFF3A5F86);

  // 琥珀系（分组标签 / 徽章 / 学习者圆点）
  static const Color cAmberBorder = Color(0xFFD8923F);
  static const Color cAmberFill = Color(0xFFFBEFDD);
  static const Color cAmberText = Color(0xFF8A5314);
  static const Color cBadgeFill = Color(0xFFFFF3D6);
  static const Color cBadgeBorder = Color(0xFFFFD166);
  static const Color cBadgeText = Color(0xFFB07A12);
  static const Color cDotFill = Color(0xFFFFE1B8);

  // 灰锁定态
  static const Color cLockFill = Color(0xFFF4F1EA);
  static const Color cLockBorder = Color(0xFFDFD8C9);
  static const Color cLockText = Color(0xFFA79E8D);
  static const Color cLockBadge = Color(0xFFB4AB99);

  /// 解锁卡上的小锁标：设计稿保留了（作装饰）。true=按稿显示，false=隐藏。
  static const bool showLockBadgeOnUnlocked = true;

  // ===== 关卡卡坐标（设计稿：y=318，148×112）=====
  static const double cardY = 318;
  static const double cardW = 148;
  static double _cardX(int index) => 150 + index * 166.0; // 150/316/482/716/882
  // 注：非线性两卡从 716 开始，间距不同，单独换算
  static double cardX(int index) =>
      index <= 2 ? _cardX(index) : 716.0 + (index - 3) * 166.0;

  // 分类中心 x：线性 390（324+132/2），非线性 873（802+142/2）
  static const double linearCx = 390;
  static const double nonlinearCx = 873;
  static const double rootCx = 576; // 456 + 240/2

  /// 解锁校验逻辑与之前完全一致：先校验，再决定跳转或弹窗。
  void _onThemeTapped(BuildContext context, DsTheme theme) {
    final decision = decideThemeUnlock(
      theme: theme,
      completedThemeIds: widget.progress.completedThemeIds,
    );

    if (!decision.allowed) {
      showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('尚未解锁'),
          content: Text(decision.message),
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

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ThemeWorldPage(
          themeId: theme.id,
          progress: widget.progress,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        color: cBackground,
        child: ListenableBuilder(
          listenable: widget.progress,
          builder: (context, _) {
            return Center(
              // 固定设计画布等比缩放：窗口多大多小都保持 1152×514 的构图。
              child: FittedBox(
                child: SizedBox(
                  width: designW,
                  height: designH,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // ① 背景装饰：云、sparkles、气球、草地
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _BackdropPainter(),
                          size: const Size(designW, designH),
                        ),
                      ),

                      // ② 关卡连线（4px 圆头，#D6CBB6）
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _TreeLinePainter(),
                          size: const Size(designW, designH),
                        ),
                      ),

                      // ③ 页头：trees 图标 + 标题（30px/800）
                      const Positioned(
                        left: 48,
                        top: 32,
                        child: Row(
                          children: [
                            Icon(Icons.park, size: 30, color: cGreenBorder),
                            SizedBox(width: 10),
                            Text(
                              '数据结构游乐园',
                              style: TextStyle(
                                fontFamily: kFontFamily,
                                fontSize: 30,
                                fontWeight: FontWeight.w500,
                                color: cTextDark,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // ④ 学习者行：圆点 + 文字（13px，#8C8172）
                      const Positioned(
                        left: 88, // 48 + 左内边距 40
                        top: 72,
                        child: Row(
                          children: [
                            _LearnerDot(),
                            SizedBox(width: 6),
                            Text(
                              '学习者：游客（编号 1）',
                              style:
                                  TextStyle(fontFamily: kFontFamily, fontWeight: FontWeight.w500, fontSize: 13, color: cTextSub),
                            ),
                          ],
                        ),
                      ),

                      // ⑤ 右上角徽章「已通关 N / 5」（动态读真实进度）
                      Positioned(
                        left: 948,
                        top: 30,
                        child: _ProgressBadge(
                          completed: widget.progress.completedThemeIds.length,
                          total: kThemes.length,
                        ),
                      ),

                      // ⑥ 调试按钮（设计稿没有，验收演示用；正式版可删）
                      Positioned(
                        right: 48,
                        top: 76,
                        child: TextButton(
                          onPressed: () => widget.progress.markThemeCompleted(1),
                          child: Text(
                            widget.progress.completedThemeIds.contains(1)
                                ? '链表已完成 ✓'
                                : '标记链表已完成（调试）',
                            style: const TextStyle(
                              fontFamily: kFontFamily,
                              fontWeight: FontWeight.w500,
                                fontSize: 12, color: cTextSub),
                          ),
                        ),
                      ),

                      // ⑦ 根节点（456,88，240×44）
                      Positioned(
                        left: 456,
                        top: 88,
                        child: Container(
                          width: 240,
                          height: 44,
                          decoration: BoxDecoration(
                            color: cGreenFill,
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: cGreenBorder, width: 2.5),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x457FA35A), // #7FA35A45
                                offset: Offset(0, 4),
                                blurRadius: 10,
                              ),
                            ],
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.park, size: 18, color: cGreenBorder),
                              SizedBox(width: 10),
                              Text(
                                '数据结构游乐园',
                                style: TextStyle(
                                  fontFamily: kFontFamily,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                    color: cGreenText),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // ⑧ 分组标签：线性结构（324,170,132×42）/ 非线性结构（802,170,142×42）
                      _groupLabel(
                        left: 324,
                        width: 132,
                        label: '线性结构',
                      ),
                      _groupLabel(
                        left: 802,
                        width: 142,
                        label: '非线性结构',
                      ),

                      // ⑨ 五张关卡卡（y=318，148×112）
                      for (var i = 0; i < kThemes.length; i++)
                        Positioned(
                          left: cardX(i),
                          top: cardY,
                          child: _LevelCard(
                            theme: kThemes[i],
                            state: _stateOf(kThemes[i]),
                            onTap: () => _onThemeTapped(context, kThemes[i]),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  /// 分组标签（琥珀胶囊，不可点击——设计稿为静态标签）。
  Widget _groupLabel({
    required double left,
    required double width,
    required String label,
  }) {
    return Positioned(
      left: left,
      top: 170,
      child: Container(
        width: width,
        height: 42,
        decoration: BoxDecoration(
          color: cAmberFill,
          borderRadius: BorderRadius.circular(21),
          border: Border.all(color: cAmberBorder, width: 2),
          boxShadow: const [
            BoxShadow(
              color: Color(0x2E8C8172), // #8C81722E
              offset: Offset(0, 3),
              blurRadius: 8,
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.folder, size: 16, color: cAmberBorder),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                fontFamily: kFontFamily,
                  fontSize: 14, fontWeight: FontWeight.w500, color: cAmberText),
            ),
          ],
        ),
      ),
    );
  }

  /// 三态判定：已完成（绿，设计稿未给出、按绿系扩展）＞已解锁（蓝）＞锁定（灰）。
  _CardState _stateOf(DsTheme theme) {
    if (widget.progress.completedThemeIds.contains(theme.id)) {
      return _CardState.completed;
    }
    final pre = theme.prerequisiteThemeId;
    if (pre == null || widget.progress.completedThemeIds.contains(pre)) {
      return _CardState.unlocked;
    }
    return _CardState.locked;
  }
}

/// 学习者行圆点：18×18，#FFE1B8 填充，#D8923F 1.5 描边。
class _LearnerDot extends StatelessWidget {
  const _LearnerDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        color: const Color(0xFFFFE1B8),
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFD8923F), width: 1.5),
      ),
    );
  }
}

/// 「已通关 N / 5」徽章：#FFF3D6 填充，#FFD166 1.5 描边，圆角 17。
class _ProgressBadge extends StatelessWidget {
  const _ProgressBadge({required this.completed, required this.total});

  final int completed;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3D6),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFFFD166), width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.star_rounded, size: 16, color: Color(0xFFFFD166)),
          const SizedBox(width: 6),
          Text(
            '已通关 $completed / $total',
            style: const TextStyle(
              fontFamily: kFontFamily,
                fontSize: 14, fontWeight: FontWeight.w500, color: Color(0xFFB07A12)),
          ),
        ],
      ),
    );
  }
}

/// 关卡卡三态。
enum _CardState { completed, unlocked, locked }

/// 关卡卡：148×112，圆角 16，内边距 12/10/10/10，竖向间距 6。
/// 配色随 [_CardState] 切换（数值来自设计稿颜色清单）。
class _LevelCard extends StatelessWidget {
  const _LevelCard({
    required this.theme,
    required this.state,
    required this.onTap,
  });

  static const double w = 148;
  static const double h = 112;

  final DsTheme theme;
  final _CardState state;
  final VoidCallback onTap;

  Color get _fill {
    switch (state) {
      case _CardState.completed:
        return const Color(0xFFECF5E4);
      case _CardState.unlocked:
        return const Color(0xFFDCEBFA);
      case _CardState.locked:
        return const Color(0xFFF4F1EA);
    }
  }

  Color get _border {
    switch (state) {
      case _CardState.completed:
        return const Color(0xFF7FA35A);
      case _CardState.unlocked:
        return const Color(0xFF4A90D9);
      case _CardState.locked:
        return const Color(0xFFDFD8C9);
    }
  }

  Color get _iconColor {
    switch (state) {
      case _CardState.completed:
        return const Color(0xFF7FA35A);
      case _CardState.unlocked:
        return const Color(0xFF4A90D9);
      case _CardState.locked:
        return const Color(0xFFA79E8D);
    }
  }

  Color get _titleColor {
    switch (state) {
      case _CardState.completed:
        return const Color(0xFF3F5B2C);
      case _CardState.unlocked:
        return const Color(0xFF1F3F66);
      case _CardState.locked:
        return const Color(0xFFA79E8D);
    }
  }

  Color get _descColor {
    switch (state) {
      case _CardState.completed:
        return const Color(0xFF6B8A4F);
      case _CardState.unlocked:
        return const Color(0xFF3A5F86);
      case _CardState.locked:
        return const Color(0xFFA79E8D);
    }
  }

  Color get _shadowColor {
    switch (state) {
      case _CardState.completed:
        return const Color(0x457FA35A);
      case _CardState.unlocked:
        return const Color(0x664A90D9); // #4A90D9 40%
      case _CardState.locked:
        return const Color(0x268C8172); // #8C817226
    }
  }

  double get _borderWidth =>
      state == _CardState.locked ? 1.5 : 2.5;

  /// 图标底上的小锁标 / 绿勾标：13×13，圆角 6.5。
  /// 解锁态按设计稿保留为装饰（可用 _CatalogPageState.showLockBadgeOnUnlocked 关掉）。
  Widget? get _badge {
    switch (state) {
      case _CardState.completed:
        return _iconBadge(const Color(0xFF7FA35A), Icons.check, true);
      case _CardState.unlocked:
        // 设计稿确认：解锁卡保留蓝色锁标作装饰。
        return _iconBadge(const Color(0xFF4A90D9), Icons.lock, false);
      case _CardState.locked:
        return _iconBadge(const Color(0xFFB4AB99), Icons.lock, false);
    }
  }

  Widget _iconBadge(Color color, IconData icon, bool isCheck) {
    return Container(
      width: 13,
      height: 13,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6.5),
      ),
      child: Icon(
        isCheck ? Icons.check : Icons.lock,
        size: 8,
        color: Colors.white,
      ),
    );
  }

  IconData get _icon {
    switch (theme.id) {
      case 1:
        return Icons.link;
      case 2:
        return Icons.layers;
      case 3:
        return Icons.menu;
      case 4:
        return Icons.account_tree;
      case 5:
        return Icons.device_hub;
      default:
        return Icons.extension;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: w,
          height: h,
          padding: const EdgeInsets.fromLTRB(12, 6, 10, 6),
          decoration: BoxDecoration(
            color: _fill,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _border, width: _borderWidth),
            boxShadow: [
              BoxShadow(
                color: _shadowColor,
                offset: const Offset(0, 3),
                blurRadius: 8,
              ),
            ],
          ),
          // 卡片高 112 固定：内容用 MainAxisSize.min 居中，绝不撑出边界。
          // 描述行高收紧 + 间距压缩，根治 BOTTOM OVERFLOWED。
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(_icon, size: 16, color: _iconColor),
                  ),
                  if (_badge != null)
                    Positioned(right: -2, bottom: -2, child: _badge!),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                theme.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: kFontFamily,
                    fontSize: 14, fontWeight: FontWeight.w500, color: _titleColor),
              ),
              const SizedBox(height: 1),
              Text(
                theme.coreTrait,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: kFontFamily,
                  fontWeight: FontWeight.w500,
                    fontSize: 11, height: 1.15, color: _descColor),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 关卡连线：粗 4px、#D6CBB6、圆头端点。
/// 布局：根(576,132)↓总线 y=151 → 两分类(390/873)；
///       分类底 y=212 ↓ 总线 y=265 → 各卡顶 y=318（卡中心 224/390/556/790/956）。
class _TreeLinePainter extends CustomPainter {
  static const Color lineColor = Color(0xFFD6CBB6);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // 根 → 分类
    canvas.drawLine(const Offset(576, 132), const Offset(576, 151), paint);
    canvas.drawLine(const Offset(390, 151), const Offset(873, 151), paint);
    canvas.drawLine(const Offset(390, 151), const Offset(390, 170), paint);
    canvas.drawLine(const Offset(873, 151), const Offset(873, 170), paint);

    // 线性结构 → 三卡（224/390/556）
    canvas.drawLine(const Offset(390, 212), const Offset(390, 265), paint);
    canvas.drawLine(const Offset(224, 265), const Offset(556, 265), paint);
    for (final x in const [224.0, 390.0, 556.0]) {
      canvas.drawLine(Offset(x, 265), Offset(x, 318), paint);
    }

    // 非线性结构 → 两卡（790/956）
    canvas.drawLine(const Offset(873, 212), const Offset(873, 265), paint);
    canvas.drawLine(const Offset(790, 265), const Offset(956, 265), paint);
    for (final x in const [790.0, 956.0]) {
      canvas.drawLine(Offset(x, 265), Offset(x, 318), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _TreeLinePainter oldDelegate) => false;
}

/// 背景装饰：5 组云 + 8 组 sparkles + 2 个气球 + 草地（3 椭圆 + 3 嫩芽）。
/// 全部代码绘制，零素材。
class _BackdropPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    _paintClouds(canvas);
    _paintSparkles(canvas);
    _paintBalloons(canvas);
    _paintGrass(canvas);
  }

  void _paintClouds(Canvas canvas) {
    // (中心x, 中心y, 缩放, 透明度)
    const clouds = [
      (150.0, 78.0, 1.0, 0.95),
      (668.0, 42.0, 0.8, 0.9),
      (1046.0, 84.0, 0.9, 0.7),
      (70.0, 330.0, 0.7, 0.55),
      (1094.0, 340.0, 0.6, 0.5),
    ];
    for (final (cx, cy, s, opacity) in clouds) {
      final paint = Paint()..color = Colors.white.withOpacity(opacity);
      canvas.drawOval(
          Rect.fromCenter(
              center: Offset(cx, cy), width: 96 * s, height: 30 * s),
          paint);
      canvas.drawCircle(Offset(cx - 26 * s, cy - 8 * s), 16 * s, paint);
      canvas.drawCircle(Offset(cx + 20 * s, cy - 10 * s), 20 * s, paint);
    }
  }

  void _paintSparkles(Canvas canvas) {
    // (x, y, 大小, 颜色)
    const sparkles = [
      (300.0, 46.0, 9.0, Color(0xFFF7B7C8)),
      (580.0, 54.0, 8.0, Color(0xFFD8923F)),
      (930.0, 124.0, 9.0, Color(0xFFD8923F)),
      (116.0, 200.0, 8.0, Color(0xFFF7B7C8)),
      (1100.0, 170.0, 9.0, Color(0xFFF7B7C8)),
      (46.0, 122.0, 7.0, Color(0xFFD8923F)),
      (240.0, 336.0, 7.0, Color(0xFFF7B7C8)),
      (1006.0, 300.0, 7.0, Color(0xFFD8923F)),
    ];
    final paint = Paint()
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (final (x, y, s, color) in sparkles) {
      paint.color = color;
      // 四角星：两条交叉线 + 中心小点
      canvas.drawLine(Offset(x - s, y), Offset(x + s, y), paint);
      canvas.drawLine(Offset(x, y - s), Offset(x, y + s), paint);
      canvas.drawCircle(Offset(x, y), 1.5, paint..style = PaintingStyle.fill);
      paint.style = PaintingStyle.stroke;
    }
  }

  void _paintBalloons(Canvas canvas) {
    // 粉气球（左）
    final pinkFill = Paint()..color = const Color(0xFFFFD9E2);
    final pinkEdge = Paint()
      ..color = const Color(0xFFF2A9BE)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final pinkString = Paint()
      ..color = const Color(0xFFF2A9BE)
      ..strokeWidth = 1.2;
    canvas.drawOval(
        Rect.fromCenter(
            center: const Offset(72, 262), width: 30, height: 38),
        pinkFill);
    canvas.drawOval(
        Rect.fromCenter(
            center: const Offset(72, 262), width: 30, height: 38),
        pinkEdge);
    canvas.drawLine(const Offset(72, 281), const Offset(70, 330), pinkString);

    // 蓝气球（右）
    final blueFill = Paint()..color = const Color(0xFFD9ECFF);
    final blueEdge = Paint()
      ..color = const Color(0xFF9FC6EF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final blueString = Paint()
      ..color = const Color(0xFF9FC6EF)
      ..strokeWidth = 1.2;
    canvas.drawOval(
        Rect.fromCenter(
            center: const Offset(1082, 252), width: 30, height: 38),
        blueFill);
    canvas.drawOval(
        Rect.fromCenter(
            center: const Offset(1082, 252), width: 30, height: 38),
        blueEdge);
    canvas.drawLine(
        const Offset(1082, 271), const Offset(1084, 320), blueString);
  }

  void _paintGrass(Canvas canvas) {
    final grass = Paint()..color = const Color(0xFFE7F3D8);
    // 三个大椭圆草地（画布底边）
    canvas.drawOval(
        Rect.fromCenter(
            center: const Offset(200, 522), width: 620, height: 84),
        grass);
    canvas.drawOval(
        Rect.fromCenter(
            center: const Offset(700, 528), width: 720, height: 96),
        grass);
    canvas.drawOval(
        Rect.fromCenter(
            center: const Offset(1060, 524), width: 520, height: 76),
        grass);

    // 三株嫩芽：短茎 + 两片叶
    final sproutStroke = Paint()
      ..color = const Color(0xFF9BC47A)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final sproutFill = Paint()
      ..color = const Color(0xFF9BC47A)
      ..style = PaintingStyle.fill;
    for (final x in const [180.0, 576.0, 950.0]) {
      canvas.drawLine(Offset(x, 478), Offset(x, 462), sproutStroke);
      canvas.save();
      canvas.translate(x, 466);
      canvas.rotate(-0.7);
      canvas.drawOval(const Rect.fromLTWH(-9, -2.5, 11, 5), sproutFill);
      canvas.rotate(1.4);
      canvas.drawOval(const Rect.fromLTWH(-2, -2.5, 11, 5), sproutFill);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _BackdropPainter oldDelegate) => false;
}
