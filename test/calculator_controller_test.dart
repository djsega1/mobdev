import 'package:advanced_calculator/logic/calculator_controller.dart';
import 'package:flutter_test/flutter_test.dart';

/// Набирает последовательность клавиш.
void press(CalculatorController c, String keys) {
  for (final k in keys.split('')) {
    if ('0123456789'.contains(k)) {
      c.inputDigit(k);
    } else if ('+−×÷'.contains(k)) {
      c.inputOperator(k);
    } else if ('()'.contains(k)) {
      c.inputParenthesis(k);
    } else {
      switch (k) {
        case '.':
          c.inputDecimalPoint();
        case '%':
          c.inputPercent();
        case '±':
          c.toggleSign();
        case '<':
          c.backspace();
        case '=':
          c.evaluate();
      }
    }
  }
}

void main() {
  late CalculatorController c;
  setUp(() => c = CalculatorController());

  test('вычисление выражения', () {
    press(c, '12+5×3=');
    expect(c.result, '27');
    press(c, '(12+5)×3=');
    expect(c.result, '51');
  });

  test('после = цифра начинает новое выражение, оператор продолжает от результата', () {
    press(c, '2+2=×3=');
    expect(c.result, '12');
    press(c, '7');
    expect(c.expression, '7');
  });

  test('C, ⌫, ±, %', () {
    press(c, '123<');
    expect(c.expression, '12');
    press(c, '+5±');
    expect(c.expression, '12+(−5)');
    press(c, '±');
    expect(c.expression, '12+5');
    c.clear();
    expect(c.expression, isEmpty);
    press(c, '200+10%=');
    expect(c.result, '220');
  });

  test('ошибки показываются, выражение остаётся для исправления', () {
    press(c, '5÷0=');
    expect(c.error, 'Деление на ноль');
    expect(c.expression, '5÷0');
    press(c, '<2=');
    expect(c.error, isNull);
    expect(c.result, '2.5');
  });

  test('история хранит 10 последних вычислений', () {
    for (var i = 1; i <= 12; i++) {
      press(c, '$i+0=');
    }
    expect(c.history, hasLength(10));
    expect(c.history.first, const HistoryEntry('12+0', '12'));
    expect(c.history.last, const HistoryEntry('3+0', '3'));
  });

  test('нажатие на историю возвращает выражение', () {
    press(c, '(12+5)×3=');
    c.clear();
    c.loadFromHistory(c.history.first);
    expect(c.expression, '(12+5)×3');
    press(c, '<4=');
    expect(c.result, '68');
  });

  test('память M+, M−, MR, MC', () {
    press(c, '10=');
    c.memoryAdd();
    press(c, '3');
    c.memorySubtract();
    expect(c.memory, 7);
    c.clear();
    press(c, '2×');
    c.memoryRecall();
    expect(c.expression, '2×7');
    c.memoryClear();
    expect(c.memory, 0);
  });

  test('форматирование результата', () {
    expect(CalculatorController.formatNumber(31), '31');
    expect(CalculatorController.formatNumber(0.1 + 0.2), '0.3');
    expect(CalculatorController.formatNumber(-2.5), '−2.5');
  });
}
