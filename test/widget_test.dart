import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:ds_amusement/levels/linked_list/龟兔判环/logic/cycle_flow.dart';
import 'package:ds_amusement/levels/queue/迷宫探路/logic/maze_flow.dart';
import 'package:ds_amusement/levels/stack/后缀还原/logic/postfix_flow.dart'
    show PostfixOutcome, PostfixPiece, PostfixState, kPostfixQuestions, parenAdvice;
import 'package:ds_amusement/data/level_data.dart';
import 'package:ds_amusement/logic/level_unlock.dart';
import 'package:ds_amusement/levels/stack/出栈顺序/logic/pop_order_flow.dart';
import 'package:ds_amusement/levels/queue/轮转出队/logic/rotate_flow.dart';
import 'package:ds_amusement/logic/tree_model.dart';
import 'package:ds_amusement/levels/tree/遍历打卡/logic/traversal_flow.dart';
import 'package:ds_amusement/levels/tree/BST寻宝/logic/bst_flow.dart';

void main() {
  test('迷宫三题都有解：报可见格→点其入队→队头自动出队，出口最后才到', () {
    for (var qi = 0; qi < kMazeQuestions.length; qi++) {
      final q = kMazeQuestions[qi];
      final walked = solveMaze(q);
      expect(walked, greaterThan(0), reason: '第 ${qi + 1} 题迷宫无解');

      final state = MazeState(q);
      // 开局「你」已经站在起点：队伍是空的，起点算已走过，看得见它的邻居。
      expect(state.queue, isEmpty);
      expect(state.explored, [q.startIndex]);
      expect(state.position, q.startIndex);
      expect(state.phase, MazePhase.enqueue);
      expect(state.visibleCells, isNotEmpty,
          reason: '起点至少要能看到一个可入队的邻居');
      // 报的可见格正好是蓝框候选。
      expect(state.visibleCells.first + 1,
          int.parse(state.visibleText.split('、').first));

      // 把可见格全部点进队尾：全部入队后进入「自动前进」阶段。
      for (final n in List<int>.of(state.pending)) {
        expect(state.pickCell(n).outcome, MazeOutcome.enqueued);
      }
      expect(state.phase, MazePhase.advance);
      expect(state.queue.length, greaterThan(0),
          reason: '点进队尾的格子应出现在队列里');
      // 自动出队：队头离开队列，「你」走到那一格，再报新的可见格。
      final goingTo = state.head;
      final moved = state.advance();
      expect(moved.outcome, anyOf(MazeOutcome.advanced, MazeOutcome.solved));
      expect(moved.dequeuedCell, goingTo,
          reason: '出队动画应带出从队头出去的格子编号');
      expect(state.position, goingTo);
      expect(state.explored.last, goingTo);
      expect(state.queue, isNot(contains(goingTo)));

      // 一路走到出口，出口必须是最后一步。
      var guard = 0;
      while (!state.won && guard++ < 200) {
        if (state.phase == MazePhase.enqueue) {
          for (final n in List<int>.of(state.pending)) {
            state.pickCell(n);
          }
        }
        if (state.phase == MazePhase.advance) state.advance();
      }
      expect(state.won, isTrue);
      expect(state.explored.last, q.exitIndex,
          reason: '出口必须是最后一步才到');
    }
  });

  test('迷宫：墙/怪物不能入队，点错讲因果且可撤销；前进时先等待', () {
    final state = MazeState(kMazeQuestions[1]);
    int wall = -1, monster = -1;
    for (var i = 0; i < state.cellCount; i++) {
      if (state.cellAt(i) == MazeCell.wall) wall = i;
      if (state.cellAt(i) == MazeCell.monster) monster = i;
    }
    // 点墙：当场拦下并讲因果，锁定后别的点击无效，撤销可退回。
    final bad = state.pickCell(wall);
    expect(bad.outcome, MazeOutcome.enqueueWrong);
    expect(bad.narration, contains('墙'));
    expect(state.locked, isTrue);
    expect(state.pickCell(state.head).outcome, MazeOutcome.blocked);
    expect(state.undo(), isTrue);
    expect(state.locked, isFalse);

    // 点怪物也讲因果。
    final badMonster = state.pickCell(monster);
    expect(badMonster.outcome, MazeOutcome.enqueueWrong);
    expect(badMonster.narration, contains('怪物'));
    expect(state.undo(), isTrue);

    // 全部可见格入队后，pickCell 会先让「你」等待自动前进。
    for (final n in List<int>.of(state.pending)) {
      state.pickCell(n);
    }
    expect(state.phase, MazePhase.advance);
    expect(state.pickCell(state.head).outcome, MazeOutcome.waiting);

    // 整局跑完，怪物格永远不会进入队列。
    final s3 = MazeState(kMazeQuestions[1]);
    var g = 0;
    while (!s3.won && g++ < 200) {
      if (s3.phase == MazePhase.enqueue) {
        for (final n in List<int>.of(s3.pending)) {
          s3.pickCell(n);
          for (final c in s3.queue) {
            expect(s3.cellAt(c) == MazeCell.monster, isFalse);
          }
        }
      }
      if (s3.phase == MazePhase.advance) s3.advance();
    }
    expect(s3.won, isTrue);
  });

  test('判环兔子一回合分两格推进，第一格可被看见', () {
    final puzzle = CyclePuzzle(
      next: const [1, 2, 3, 4, 5, 6, 7, 8, -1],
      hasCycle: false,
      entryIndex: -1,
    );
    final state = CycleState(puzzle);

    state.stepHareOnce();
    expect(state.hareSteps, 1);
    expect(state.tortSteps, 0);
    expect(state.harePos, 1); // 从 1 号跳到 2 号，中途位置停得住
    expect(state.isAnimating, isTrue);

    state.finishRound();
    expect(state.hareSteps, 2);
    expect(state.tortSteps, 1);
    expect(state.harePos, 2); // 第二格到 3 号
    expect(state.tortPos, 1);
    expect(state.isAnimating, isFalse);
  });

  test('有环题是纯环：末尾指回 1 号，且开局不算相遇', () {
    final rng = Random(20261213);
    for (var i = 0; i < 40; i++) {
      final p = CyclePuzzle.generate(rng);
      if (!p.hasCycle) continue;
      expect(p.entryIndex, 0);
      expect(p.next.last, 0, reason: '有环必须是纯环，不能有尾巴');
    }

    final pure = CyclePuzzle(
      next: const [1, 2, 0],
      hasCycle: true,
      entryIndex: 0,
    );
    final state = CycleState(pure);
    expect(state.isStopped, isFalse); // 开局两针同在 1 号不算相遇
    state.step();
    expect(state.isStopped, isFalse);
  });

  test('后缀取两块会记录动画来源，并给出具体判断依据', () {
    final state = PostfixState(kPostfixQuestions[2]); // 1 5 + 3 4 + *
    for (var i = 0; i < 6; i++) {
      state.dequeue();
    }
    final result = state.dequeue(); // '*'，这次两边都是式子，才需要判断
    expect(result.outcome, PostfixOutcome.panelPending);
    expect(state.lastPoppedLeft?.text, '1+5');
    expect(state.lastPoppedRight?.text, '3+4');
    expect(state.lastPopBaseLevel, 0);
    expect(parenAdvice(state.lastPoppedLeft!, '*'), contains('顶层是 +'));
    expect(parenAdvice(state.lastPoppedLeft!, '*'), contains('加括号'));
    expect(parenAdvice(PostfixPiece('3', null), '*'), contains('纯数字'));
  });

  test('出栈顺序题：三题都有解，撤销可退回', () {
    // 三题全部可解——玩家一定能靠正确操作通关。
    expect(isAchievableByStack(4, const [4, 3, 2, 1]), isTrue);
    expect(isAchievableByStack(4, const [2, 4, 3, 1]), isTrue);
    expect(isAchievableByStack(5, const [3, 5, 4, 2, 1]), isTrue);
    expect(kPopOrderQuestions.every((q) => q.achievable), isTrue);
    for (final q in kPopOrderQuestions) {
      expect(isAchievableByStack(q.count, q.target), isTrue,
          reason: '第 ${q.target} 题必须有解');
    }

    // 用一组合法的入/出操作凑 2431：入1 入2 出2 入3 入4 出4 出3 出1。
    final state = PopOrderState(kPopOrderQuestions[1]);
    state.push();
    state.push();
    expect(state.pop().outcome, PopOrderOutcome.poppedGood); // 2
    state.push();
    state.push();
    expect(state.pop().outcome, PopOrderOutcome.poppedGood); // 4
    expect(state.pop().outcome, PopOrderOutcome.poppedGood); // 3
    // 撤销一次：把 3 退回栈里，再重新出。
    expect(state.undo().outcome, PopOrderOutcome.undone);
    expect(state.output, [2, 4]);
    expect(state.stack.last, 3);
    expect(state.pop().outcome, PopOrderOutcome.poppedGood); // 3
    expect(state.pop().outcome, PopOrderOutcome.solved); // 1
    expect(state.solved, isTrue);
  });

  test('出错当场拦截并讲因果，撤销可退回；第三题 35421 能通关', () {
    // 首位就出 1，但目标首位要 3 → 当场判错并讲清因果。
    final s2 = PopOrderState(kPopOrderQuestions[2]);
    s2.push(); // 1 入栈
    final bad = s2.pop(); // 出来 1，但目标首位要 3
    expect(bad.outcome, PopOrderOutcome.poppedBad);
    expect(bad.narration, contains('这一格要 3'));
    expect(s2.undo().outcome, PopOrderOutcome.undone); // 撤销后回到出错前

    // 第三题 35421 的正确操作：入1 入2 入3 出3 入4 入5 出5 出4 出2 出1。
    final state = PopOrderState(kPopOrderQuestions[2]);
    state.push();
    state.push();
    state.push();
    expect(state.pop().outcome, PopOrderOutcome.poppedGood); // 3
    state.push();
    state.push();
    expect(state.pop().outcome, PopOrderOutcome.poppedGood); // 5
    expect(state.pop().outcome, PopOrderOutcome.poppedGood); // 4
    expect(state.pop().outcome, PopOrderOutcome.poppedGood); // 2
    expect(state.pop().outcome, PopOrderOutcome.solved); // 1 → 过关
    expect(state.solved, isTrue);
    expect(state.deadEnd, isFalse);
  });

  test('栈主题关卡顺序：出栈顺序在前、后缀还原在后，解锁链正确', () {
    final stackLevels = levelsOfTheme(2);
    expect(stackLevels.map((l) => l.content).toList(),
        ['stack_tutorial', 'pop_order', 'postfix_restore']);
    // 教学关通关 → 出栈顺序解锁；出栈顺序通关 → 后缀还原解锁。
    final tutorial = stackLevels[0];
    final popOrder = stackLevels[1];
    final postfix = stackLevels[2];
    expect(levelStateOf(popOrder, {tutorial.id}), LevelState.unlocked);
    expect(levelStateOf(postfix, {tutorial.id}), LevelState.locked);
    expect(levelStateOf(postfix, {tutorial.id, popOrder.id}), LevelState.unlocked);
  });

  test('轮转出队：三题都有解，出错当场讲因果，撤销可退回', () {
    for (final q in kRotateQuestions) {
      final state = RotateState(q);
      for (final step in solveSteps(q)) {
        if (step == 'requeue') {
          expect(state.requeue().outcome, RotateOutcome.requeued);
        } else {
          expect(state.dequeue().outcome,
              anyOf(RotateOutcome.dequeued, RotateOutcome.solved));
        }
      }
      expect(state.solved, isTrue, reason: '目标 ${q.target} 必须能凑出来');
      expect(state.output, q.target);
    }

    // 队头是 1、目标首位要 2，直接出队会被拦下并说清 2 在第几位。
    final state = RotateState(kRotateQuestions[0]);
    final bad = state.dequeue();
    expect(bad.outcome, RotateOutcome.poppedBad);
    expect(bad.narration, contains('这一格要 2'));
    expect(bad.narration, contains('出队再入队'));
    expect(state.locked, isTrue);
    expect(state.dequeue().outcome, RotateOutcome.blocked); // 未撤销不许继续
    expect(state.undo(), isTrue);
    expect(state.locked, isFalse);
    expect(state.queue, [1, 2, 3, 4]);
    expect(state.requeue().outcome, RotateOutcome.requeued);
    expect(state.queue, [2, 3, 4, 1]);
    expect(state.dequeue().narration, contains('正好'));
  });

  test('队列主题关卡顺序：轮转出队在前、迷宫探路在后', () {
    final queueLevels = levelsOfTheme(3);
    expect(queueLevels.map((l) => l.content).toList(),
        ['queue_tutorial', 'rotate_dequeue', 'maze_bfs']);
    final tutorial = queueLevels[0];
    final rotate = queueLevels[1];
    final maze = queueLevels[2];
    expect(levelStateOf(rotate, {tutorial.id}), LevelState.unlocked);
    expect(levelStateOf(maze, {tutorial.id}), LevelState.locked);
    expect(levelStateOf(maze, {tutorial.id, rotate.id}), LevelState.unlocked);
  });

  test('树的四种遍历算法正确，布局列号与深度合法', () {
    // 教学树 1(2(4,5),3(6,7)) 的四种遍历。
    const t = TNode(1,
        left: TNode(2, left: TNode(4), right: TNode(5)),
        right: TNode(3, left: TNode(6), right: TNode(7)));
    expect(traverse(t, TraversalOrder.pre), [1, 2, 4, 5, 3, 6, 7]);
    expect(traverse(t, TraversalOrder.inward), [4, 2, 5, 1, 6, 3, 7]);
    expect(traverse(t, TraversalOrder.post), [4, 5, 2, 6, 7, 3, 1]);
    expect(traverse(t, TraversalOrder.level), [1, 2, 3, 4, 5, 6, 7]);
    expect(levelLayers(t).length, 3);
    // 布局：7 个节点列号各不相同、根深度为 0、叶子标记正确。
    final pos = layoutTree(t);
    expect(pos.length, 7);
    expect(pos.map((p) => p.col).toSet().length, 7);
    expect(pos.firstWhere((p) => p.value == 1).row, 0);
    expect(pos.firstWhere((p) => p.value == 4).isLeaf, isTrue);
  });

  test('遍历打卡：三题按正确答案依次点能通关，点错讲因果且可撤销', () {
    for (final q in kTraversalQuestions) {
      final state = TraversalState(q);
      for (final value in q.answer) {
        expect(state.pickCell(value).outcome,
            anyOf(TraversalOutcome.pickedGood, TraversalOutcome.solved));
      }
      expect(state.solved, isTrue);
      expect(state.visited, q.answer);
    }
    // 前序第一格该访问根 4，点左孩子 2 → 当场讲因果、锁定、撤销可退回。
    final s = TraversalState(kTraversalQuestions[0]);
    final bad = s.pickCell(2);
    expect(bad.outcome, TraversalOutcome.pickedWrong);
    expect(bad.narration, contains('这一格该访问 4'));
    expect(bad.narration, contains('前序'));
    expect(s.locked, isTrue);
    expect(s.pickCell(1).outcome, TraversalOutcome.blocked);
    expect(s.undo().outcome, TraversalOutcome.undone);
    expect(s.locked, isFalse);
    expect(s.visited, isEmpty);
    // 点已访问过的节点只提示、不锁定。
    expect(s.pickCell(4).outcome, TraversalOutcome.pickedGood);
    expect(s.pickCell(4).outcome, TraversalOutcome.alreadyPicked);
    expect(s.locked, isFalse);
  });

  test('BST 寻宝：三题都是合法 BST、目标可达，选对方向能走到', () {
    for (final q in kBstQuestions) {
      expect(isBST(q.root), isTrue, reason: '${q.title} 必须是合法 BST');
      final state = BstState(q);
      var guard = 0;
      while (!state.solved && guard++ < 20) {
        final dir = q.target < state.currentValue
            ? BstDirection.left
            : BstDirection.right;
        expect(state.step(dir).outcome,
            anyOf(BstOutcome.moved, BstOutcome.solved));
      }
      expect(state.solved, isTrue, reason: '${q.title} 目标 ${q.target} 必须可达');
      expect(state.pathValues, q.path);
      expect(state.pathValues.length - 1,
          lessThanOrEqualTo(4), reason: '寻宝步数不宜过长');
    }
    // 第一步选错方向：讲因果、锁定、撤销可退回。
    final s = BstState(kBstQuestions[0]); // 根 4，目标 3 应往左
    final bad = s.step(BstDirection.right);
    expect(bad.outcome, BstOutcome.wrong);
    expect(bad.narration, contains('应该往左'));
    expect(s.locked, isTrue);
    expect(s.step(BstDirection.left).outcome, BstOutcome.blocked);
    expect(s.undo().outcome, BstOutcome.undone);
    expect(s.locked, isFalse);
    expect(s.currentValue, 4);
  });

  test('树主题关卡顺序：教学在前、遍历打卡与 BST 寻宝依次解锁', () {
    final treeLevels = levelsOfTheme(4);
    expect(treeLevels.map((l) => l.content).toList(),
        ['tree_traversal_tutorial', 'traversal_check', 'bst_search']);
    final tutorial = treeLevels[0];
    final check = treeLevels[1];
    final bst = treeLevels[2];
    expect(levelStateOf(check, {tutorial.id}), LevelState.unlocked);
    expect(levelStateOf(bst, {tutorial.id}), LevelState.locked);
    expect(levelStateOf(bst, {tutorial.id, check.id}), LevelState.unlocked);
  });
}
