import 'package:advanced_calculator/logic/expression_evaluator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const evaluator = ExpressionEvaluator();
  double eval(String s) => evaluator.evaluate(s);

  void expectError(String expr, CalcErrorType type) => expect(
    () => eval(expr),
    throwsA(isA<CalcException>().having((e) => e.type, 'type', type)),
    reason: expr,
  );

  test('приоритет операций и скобки', () {
    expect(eval('12+5×3'), 27);
    expect(eval('(12+5)×3'), 51);
    expect(eval('20÷4+7'), 12);
    expect(eval('10−4−3'), 3);
    expect(eval('((2+3)×(4−1))÷5'), 3);
  });

  test('вещественные числа', () {
    expect(eval('15.5×2'), 31);
    expect(eval('7÷2'), 3.5);
    expect(eval('0.1+0.2'), closeTo(0.3, 1e-12));
  });

  test('отрицательные числа (±)', () {
    expect(eval('12+(−5)'), 7);
    expect(eval('−5×2'), -10);
  });

  test('процент', () {
    expect(eval('200+10%'), 220);
    expect(eval('200−10%'), 180);
    expect(eval('50×10%'), 5);
    expect(eval('50%'), 0.5);
  });

  test('ошибки из задания', () {
    expectError('5÷0', CalcErrorType.divisionByZero);
    expectError('5÷(3−3)', CalcErrorType.divisionByZero);
    expectError('(2+3', CalcErrorType.mismatchedParentheses);
    expectError('2+3)', CalcErrorType.mismatchedParentheses);
    expectError(')2+3(', CalcErrorType.mismatchedParentheses);
    expectError('5+×3', CalcErrorType.consecutiveOperators);
    expectError('5−−3', CalcErrorType.consecutiveOperators);
    expectError('1.2.3', CalcErrorType.multipleDecimalPoints);
    expectError('', CalcErrorType.emptyExpression);
    expectError('5+', CalcErrorType.trailingOperator);
  });

  test('прочий некорректный ввод не роняет вычислитель', () {
    for (final s in ['×5', '()', '2(3)', '%', '5%3', '.', '(5+)']) {
      expect(() => eval(s), throwsA(isA<CalcException>()), reason: s);
    }
  });
}
