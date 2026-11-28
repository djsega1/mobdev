/// Вычисление арифметических выражений с учётом приоритета операций и скобок.
///
/// Не зависит от UI. Грамматика (рекурсивный спуск):
/// ```
/// expression := term (('+' | '−') term)*
/// term       := unary (('×' | '÷') unary)*
/// unary      := '−' unary | primary '%'?
/// primary    := number | '(' expression ')'
/// ```
/// Процент: `a ± b%` — b процентов от a (`200 + 10% = 220`), иначе `b% = b / 100`.
library;

enum CalcErrorType {
  emptyExpression,
  divisionByZero,
  mismatchedParentheses,
  consecutiveOperators,
  multipleDecimalPoints,
  trailingOperator,
  invalidExpression,
}

class CalcException implements Exception {
  const CalcException(this.type);

  final CalcErrorType type;

  String get message => switch (type) {
    CalcErrorType.emptyExpression => 'Введите выражение',
    CalcErrorType.divisionByZero => 'Деление на ноль',
    CalcErrorType.mismatchedParentheses => 'Неправильно расставлены скобки',
    CalcErrorType.consecutiveOperators => 'Два оператора подряд',
    CalcErrorType.multipleDecimalPoints => 'Несколько точек в одном числе',
    CalcErrorType.trailingOperator => 'Выражение заканчивается оператором',
    CalcErrorType.invalidExpression => 'Некорректное выражение',
  };

  @override
  String toString() => 'CalcException($type)';
}

class ExpressionEvaluator {
  const ExpressionEvaluator();

  static const _operators = '+−×÷';

  double evaluate(String input) {
    final expr = input.replaceAll(' ', '');
    _validate(expr);
    final parser = _Parser(expr);
    final value = parser.parseExpression().value;
    if (!parser.isAtEnd || value.isNaN || value.isInfinite) {
      throw const CalcException(CalcErrorType.invalidExpression);
    }
    return value == 0 ? 0 : value; // без «-0»
  }

  /// Проверки, дающие понятные сообщения до вычисления.
  void _validate(String expr) {
    if (expr.isEmpty) throw const CalcException(CalcErrorType.emptyExpression);

    if (RegExp(r'\d*\.\d*\.').hasMatch(expr)) {
      throw const CalcException(CalcErrorType.multipleDecimalPoints);
    }

    var depth = 0;
    for (final ch in expr.split('')) {
      if (ch == '(') depth++;
      if (ch == ')' && --depth < 0) break;
    }
    if (depth != 0) throw const CalcException(CalcErrorType.mismatchedParentheses);

    for (var i = 1; i < expr.length; i++) {
      final isOp = _operators.contains(expr[i]) || expr[i] == '%';
      if (isOp && _operators.contains(expr[i - 1])) {
        throw const CalcException(CalcErrorType.consecutiveOperators);
      }
    }

    if (_operators.contains(expr[expr.length - 1])) {
      throw const CalcException(CalcErrorType.trailingOperator);
    }
  }
}

class _Value {
  const _Value(this.value, {this.isPercent = false});

  final double value;
  final bool isPercent;
}

class _Parser {
  _Parser(this.s);

  final String s;
  int pos = 0;

  bool get isAtEnd => pos >= s.length;

  String? get _peek => isAtEnd ? null : s[pos];

  _Value parseExpression() {
    var result = parseTerm().value;
    while (_peek == '+' || _peek == '−') {
      final op = s[pos++];
      final term = parseTerm();
      final operand = term.isPercent ? result * term.value : term.value;
      result = op == '+' ? result + operand : result - operand;
    }
    return _Value(result);
  }

  _Value parseTerm() {
    var result = parseUnary();
    while (_peek == '×' || _peek == '÷') {
      final op = s[pos++];
      final right = parseUnary().value;
      if (op == '÷' && right == 0) throw const CalcException(CalcErrorType.divisionByZero);
      result = _Value(op == '×' ? result.value * right : result.value / right);
    }
    return result;
  }

  _Value parseUnary() {
    if (_peek == '−') {
      pos++;
      return _Value(-parseUnary().value);
    }
    var value = parsePrimary();
    if (_peek == '%') {
      pos++;
      return _Value(value / 100, isPercent: true);
    }
    return _Value(value);
  }

  double parsePrimary() {
    if (_peek == '(') {
      pos++;
      final value = parseExpression().value;
      if (_peek != ')') throw const CalcException(CalcErrorType.invalidExpression);
      pos++;
      return value;
    }
    final match = RegExp(r'\d*\.?\d*').matchAsPrefix(s, pos);
    final text = match?.group(0) ?? '';
    final value = double.tryParse(text);
    if (text.isEmpty || value == null) throw const CalcException(CalcErrorType.invalidExpression);
    pos += text.length;
    return value;
  }
}
