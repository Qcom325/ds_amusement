import '../../models/level_step.dart';

/// 教学页内置的初始链表（演示用）。
const List<int> kInitialList = <int>[1, 2, 3];

/// 链表"增"操作的步骤生成器。
///
/// [values] 当前链表；[index] 插入位置（从 1 开始，新结点成为第 index 个）；
/// [data] 要插入的数据。
///
/// 返回 4 步演示。画面全用纯数据描述，画布照着画即可。
List<LevelStep> buildInsertSteps(
  List<int> values,
  int index,
  int data,
) {
  // index 从 1 开始 → 转成"插入到第几个下标之后"。
  // index=1 插到最前面（下标 0），index=长度+1 插到最后。
  final insertAt = index - 1;

  // 插入后的结果链表
  final result = List<int>.from(values)..insert(insertAt, data);

  final isHeadInsert = insertAt == 0; // 是否头插
  // 前驱下标：插入位置前面那个结点（头插时没有前驱）
  final prevIndex = insertAt - 1;

  return [
    LevelStep(
      title: '第 1 步：准备新结点',
      narration: '新建一个值为 $data 的结点（虚线框）。它还没接进链表，'
          '现在链表仍是 ${values.join(' → ')}。',
      values: values,
      insertAtIndex: insertAt,
      pendingData: data,
    ),
    LevelStep(
      title: '第 2 步：找到插入位置',
      narration: isHeadInsert
          ? '要在最前面插入，直接看头指针 head：它指向第一个结点。'
          : '从头指针 head 出发往后找，定位到第 $index 个位置，'
          '它的前一个结点是 ${values[prevIndex]}。',
      values: values,
      insertAtIndex: insertAt,
      pendingData: data,
      highlightIndex: isHeadInsert ? 0 : prevIndex,
    ),
    LevelStep(
      title: '第 3 步：接上新结点',
      narration: isHeadInsert
          ? '让新结点的 next 指向原来的头结点，再把 head 改指向新结点 $data。'
          : '让新结点的 next 指向后面的结点，再让前驱的 next 指向新结点 $data。',
      values: result,
      highlightIndex: insertAt,
      headPointsToNew: isHeadInsert,
    ),
    LevelStep(
      title: '第 4 步：完成',
      narration: '插入完成，链表变成 ${result.join(' → ')}，'
          '新结点 $data 成了第 $index 个结点。',
      values: result,
      highlightIndex: insertAt,
      headPointsToNew: isHeadInsert,
    ),
  ];
}
