import 'dart:async';

import 'package:flutter/material.dart';
import '../theme.dart';

/// 教学关通用的"初见旁白"提示框：1 秒内点击无效，1 秒后点任意处消失。
///
/// 三个教学关（链表 / 栈 / 队列）原来各有一份完全相同的 _HintDialog，
/// 现在统一收敛到这里。各页只需调用 [showHint]，不必各自维持实现。
///
/// 注意：这里只服务于"初见旁白 / 阶段切换提示"这类需要玩家主动关闭的
/// 弹窗；过程中的逐步旁白仍画在各页底部的灰条里，不走这里。
Future<void> showHint(BuildContext context, String message) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => HintDialog(message: message),
  );
}

class HintDialog extends StatefulWidget {
  const HintDialog({super.key, required this.message});

  final String message;

  @override
  State<HintDialog> createState() => _HintDialogState();
}

class _HintDialogState extends State<HintDialog> {
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    Timer(const Duration(seconds: 1), () {
      if (mounted) setState(() => _ready = true);
    });
  }

  void _close() {
    if (_ready && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _close,
      child: Container(
        color: Colors.black26,
        alignment: Alignment.center,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lightbulb_outline,
                    size: 32, color: Colors.amber),
                const SizedBox(height: 12),
                SizedBox(
                  width: 280,
                  child: Text(
                    widget.message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontFamily: kFontFamily, fontWeight: FontWeight.w500, fontSize: 16, height: 1.6),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  _ready ? '点击任意处继续' : '请稍候…',
                  style: TextStyle(
                    fontFamily: kFontFamily,
                    fontWeight: FontWeight.w500,
                      fontSize: 12,
                      color: _ready ? Colors.grey : Colors.grey.shade400),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
