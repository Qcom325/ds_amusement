import 'package:flutter/material.dart';

/// 第一页：先讲数据结构是什么，再讲链表（节点 + 头指针）。
/// 布局：顶部全宽"什么是数据结构"；下方左右两栏（节点的构成 / 链表与头指针）。
class DefinitionPage extends StatelessWidget {
  const DefinitionPage({super.key, required this.onNext});

  /// 看完定义、点"我明白了"后回调（弹出提示框 → 进入第二页）。
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('教学：认识链表')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const Text(
              '先来认识一下数据结构',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            // 上半部分：数据结构的定义（全宽），引出查改增删
            const Expanded(
              flex: 43,
              child: SingleChildScrollView(child: _DsIntro()),
            ),
            const SizedBox(height: 8),
            // 过渡句：从"数据结构"自然引到"链表"
            const Text(
              '链表是怎么搭起来的？往下看——它由一个个「节点」串成，我们靠「头指针」找到它们。',
              style: TextStyle(fontSize: 13, color: Color(0xFF7A6E5C)),
            ),
            const SizedBox(height: 8),
            // 下半部分：节点 与 头指针（左右两栏）
            const Expanded(
              flex: 55,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _NodeIntro()),
                  SizedBox(width: 12),
                  Expanded(child: _ListIntro()),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: ElevatedButton(
                onPressed: onNext,
                child: const Text('我明白了，下一步'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 顶部全宽：什么是数据结构（面向初学者，引出查、增、改、删四件事）。
class _DsIntro extends StatelessWidget {
  const _DsIntro();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFFDF9F0),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD6CBB6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          Text(
            '1. 什么是数据结构',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF1F3F66)),
          ),
          SizedBox(height: 10),
          Text(
            '数据结构，说的是"数据在程序里怎么组织、怎么摆放"。'
            '同样的一堆数据，摆放方式不同，用起来就完全不同：',
            style: TextStyle(fontSize: 13, height: 1.6, color: Color(0xFF3A2E1F)),
          ),
          SizedBox(height: 6),
          Text(
            '• 排成一队、先来先走的，叫队列；　• 摞成一叠、后放先拿的，叫栈；\n'
            '• 像树枝一样分叉的，叫树；　　　• 像地图一样互相连通的，叫图。',
            style: TextStyle(fontSize: 13, height: 1.6, color: Color(0xFF3A2E1F)),
          ),
          SizedBox(height: 6),
          Text(
            '链表也是其中一种：它把「节点」一个接一个串成一条链。'
            '不管哪种结构，对数据的操作都逃不出四件事——查、增、改、删。'
            '接下来，我们就以链表为例，把这四件事一个一个学会。',
            style: TextStyle(fontSize: 13, height: 1.6, color: Color(0xFF3A2E1F)),
          ),
        ],
      ),
    );
  }
}

/// 左栏：一个节点的结构（数据部分 + 指针部分）。
class _NodeIntro extends StatelessWidget {
  const _NodeIntro();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF7FBFF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD6CBB6)),
      ),
      child: SingleChildScrollView(
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '2. 什么是节点',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF1F3F66)),
          ),
          const SizedBox(height: 14),
          // 一个放大的节点：左边数据、右边指针，外面用一个长方形框起来，
          // 表示这两格合起来才是"一个节点"这个整体。
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    border: Border.all(color: const Color(0xFF3F5B2C), width: 2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _Box(label: '数据', color: const Color(0xFFECF5E4), border: const Color(0xFF7FA35A)),
                      _Box(label: '指针 →', color: Colors.white, border: const Color(0xFFB4AB99)),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  '一个节点',
                  style: TextStyle(fontSize: 12, color: Color(0xFF3F5B2C)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            '链表是由一个个「节点」串起来的。',
            style: TextStyle(fontSize: 13, color: Color(0xFF3A2E1F)),
          ),
          const SizedBox(height: 8),
          const Text(
            '每个节点分成两格：\n'
            '• 左边是「数据区」，负责记录真正的数据；\n'
            '• 右边是「指针区」，它就像一枚指南针，'
            '始终指向下一个节点的位置。\n'
            '正是一根根指针，把分散的节点连成了一条链。',
            style: TextStyle(fontSize: 13, height: 1.6, color: Color(0xFF3A2E1F)),
          ),
        ],
        ),
      ),
    );
  }
}

/// 右栏：3 个节点连成链表 + 头指针。
class _ListIntro extends StatelessWidget {
  const _ListIntro();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF7FBFF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD6CBB6)),
      ),
      child: SingleChildScrollView(
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '3. 什么是头指针',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF1F3F66)),
          ),
          const SizedBox(height: 14),
          // 头指针 + 3 个节点
          Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Text('head', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFFD85A30))),
                const Icon(Icons.arrow_forward, size: 18, color: Color(0xFFD85A30)),
                _Box(label: '1', color: const Color(0xFFECF5E4), border: const Color(0xFF7FA35A)),
                const Icon(Icons.arrow_forward, size: 16, color: Color(0xFF8C8172)),
                _Box(label: '2', color: const Color(0xFFECF5E4), border: const Color(0xFF7FA35A)),
                const Icon(Icons.arrow_forward, size: 16, color: Color(0xFF8C8172)),
                _Box(label: '3', color: const Color(0xFFECF5E4), border: const Color(0xFF7FA35A)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            '把节点一个接一个连起来，就成了链表。',
            style: TextStyle(fontSize: 13, color: Color(0xFF3A2E1F)),
          ),
          const SizedBox(height: 8),
          const Text(
            '我们手里只握着一根「头指针」（head），它告诉我们第一个节点在哪里。'
            '顺着它往后走，才能依次找到后面的每个节点——'
            '没有它，整条链就无从找起了。',
            style: TextStyle(fontSize: 13, height: 1.6, color: Color(0xFF3A2E1F)),
          ),
        ],
        ),
      ),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.label, required this.color, required this.border});

  final String label;
  final Color color;
  final Color border;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 60,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: border, width: 2),
      ),
      child: Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: border)),
    );
  }
}
