import 'package:flutter_test/flutter_test.dart';

import 'package:ds_amusement/levels/queue/expression_pipeline/pipeline_flow.dart';

void main() {
  test('三道前缀题逐步还原后能从结果树求值', () {
    for (final q in kPipelineQuestions) {
      final state = PipelineState(q);
      var guard = 0;
      while (!state.finished && guard++ < 100) {
        if (state.hasPendingPanel) {
          // 按 flow 的括号规则自动确认，验证整条还原链走得通。
          final node = state.pendingNode!;
          final l = node.left!.piece!;
          final r = node.right!.piece!;
          final wantL = !l.isNumber && _prec(l.text) < _prec(node.op!);
          final wantR = !r.isNumber && _prec(r.text) < _prec(node.op!);
          state.confirmMerge(wantL, wantR);
        } else {
          state.dequeue();
        }
      }
      expect(state.finished, isTrue,
          reason: '前缀式 ${q.tokens.join(' ')} 未能还原');
      expect(evalInfix(state.root.piece!.text), evalInfix(q.answer));
    }
  });
}

int _prec(String text) => text.contains('*') ? 2 : 1;
