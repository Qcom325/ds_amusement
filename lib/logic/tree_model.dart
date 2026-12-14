/// 树主题三关共用的纯数据结构与算法层（无 Flutter 依赖）。
///
/// 提供：
///  - [TNode]：不可变二叉树节点；
///  - [layoutTree]：给每个节点算「中序列号 + 深度行号」，画布据此换算成像素坐标，
///    用中序序号当横坐标能保证左子树永远在左、右子树永远在右，不重叠；
///  - [traverse]：前序 / 中序 / 后序 / 层序四种遍历，返回按访问顺序排列的值；
///  - [TreePos]：一个节点的位置描述（值、列、行、是否是根/叶子）。
///
/// 判定与画面分离：这里只吐数据和坐标，动画由各关 scene 根据进度画。

/// 遍历顺序。
enum TraversalOrder { pre, inward, post, level }

extension TraversalOrderLabel on TraversalOrder {
  String get label {
    switch (this) {
      case TraversalOrder.pre:
        return '前序（根 → 左 → 右）';
      case TraversalOrder.inward:
        return '中序（左 → 根 → 右）';
      case TraversalOrder.post:
        return '后序（左 → 右 → 根）';
      case TraversalOrder.level:
        return '层序（从上到下、每层从左到右）';
    }
  }

  String get shortLabel {
    switch (this) {
      case TraversalOrder.pre:
        return '前序';
      case TraversalOrder.inward:
        return '中序';
      case TraversalOrder.post:
        return '后序';
      case TraversalOrder.level:
        return '层序';
    }
  }
}

/// 不可变二叉树节点。
class TNode {
  const TNode(this.value, {this.left, this.right});

  final int value;
  final TNode? left;
  final TNode? right;

  bool get isLeaf => left == null && right == null;
}

/// 一个节点在画布上的逻辑位置。
class TreePos {
  const TreePos(this.value, this.col, this.row, this.isLeaf);

  final int value;

  /// 中序序号（从左到右 0..n-1），画布用它当横坐标。
  final int col;

  /// 深度（根为 0），画布用它当纵坐标。
  final int row;

  final bool isLeaf;

  @override
  String toString() => '$value@($col,$row)';
}

/// 用中序序号布局：返回每个节点的 [TreePos]，按值排序。
///
/// 做法：中序遍历时用一个自增计数器给出列号，深度作为行号。
/// 这样同一层里左子树的列号一定小于右子树，画出来不会交叉。
List<TreePos> layoutTree(TNode root) {
  final out = <TreePos>[];
  var col = 0;
  void walk(TNode node, int row) {
    if (node.left != null) walk(node.left!, row + 1);
    out.add(TreePos(node.value, col++, row, node.isLeaf));
    if (node.right != null) walk(node.right!, row + 1);
  }

  walk(root, 0);
  return out..sort((a, b) => a.value.compareTo(b.value));
}

/// 按给定顺序遍历，返回访问到的值序列。
List<int> traverse(TNode root, TraversalOrder order) {
  final out = <int>[];
  switch (order) {
    case TraversalOrder.pre:
      void pre(TNode n) {
        out.add(n.value);
        if (n.left != null) pre(n.left!);
        if (n.right != null) pre(n.right!);
      }

      pre(root);
      break;
    case TraversalOrder.inward:
      void inn(TNode n) {
        if (n.left != null) inn(n.left!);
        out.add(n.value);
        if (n.right != null) inn(n.right!);
      }

      inn(root);
      break;
    case TraversalOrder.post:
      void post(TNode n) {
        if (n.left != null) post(n.left!);
        if (n.right != null) post(n.right!);
        out.add(n.value);
      }

      post(root);
      break;
    case TraversalOrder.level:
      final queue = <TNode>[root];
      while (queue.isNotEmpty) {
        final n = queue.removeAt(0);
        out.add(n.value);
        if (n.left != null) queue.add(n.left!);
        if (n.right != null) queue.add(n.right!);
      }
      break;
  }
  return out;
}

/// 按层序返回每一层的节点值，供层序遍历教学逐层点亮。
List<List<int>> levelLayers(TNode root) {
  final layers = <List<int>>[];
  var current = <TNode>[root];
  while (current.isNotEmpty) {
    layers.add(current.map((n) => n.value).toList());
    final next = <TNode>[];
    for (final n in current) {
      if (n.left != null) next.add(n.left!);
      if (n.right != null) next.add(n.right!);
    }
    current = next;
  }
  return layers;
}

/// 找出 value 对应的节点（BST 寻宝/遍历打卡点节点时用）。
TNode? findNode(TNode root, int value) {
  if (root.value == value) return root;
  final l = root.left == null ? null : findNode(root.left!, value);
  if (l != null) return l;
  return root.right == null ? null : findNode(root.right!, value);
}

/// 判断一棵树是不是合法二叉搜索树（出题自检 / 测试用）。
/// 左子树所有值 < 根 < 右子树所有值。
bool isBST(TNode? node, {int? low, int? high}) {
  if (node == null) return true;
  if (low != null && node.value <= low) return false;
  if (high != null && node.value >= high) return false;
  return isBST(node.left, low: low, high: node.value) &&
      isBST(node.right, low: node.value, high: high);
}
