import 'package:flutter/foundation.dart';

import 'expression_evaluator.dart';

/// Запись истории: выражение и результат.
@immutable
class HistoryEntry {
  const HistoryEntry(this.expression, this.result);

  final String expression;
  final String result;

  @override
  bool operator ==(Object other) =>
      other is HistoryEntry && other.expression == expression && other.result == result;

  @override
  int get hashCode => Object.hash(expression, result);

  @override
  String toString() => '$expression = $result';
}

/// Состояние и логика калькулятора, отделённые от виджетов.
class CalculatorController extends ChangeNotifier {
  static const int historyLimit = 5;

  final _evaluator = const ExpressionEvaluator();

  String _expression = '';
  String? _result;
  String? _error;
  final List<HistoryEntry> _history = [];
  double _memory = 0;

  /// true сразу после «=»: цифра начинает новое выражение, оператор продолжает от результата.
  bool _justEvaluated = false;

  String get expression => _expression;
  String? get result => _result;
  String? get error => _error;
  List<HistoryEntry> get history => List.unmodifiable(_history);
  double get memory => _memory;
  bool get justEvaluated => _justEvaluated;

  // ---------------------------------------------------------------- ввод

  void inputDigit(String digit) => _append(digit, startNew: true);

  void inputDecimalPoint() {
    _prepare(startNew: true);
    final endsWithDigit = RegExp(r'[\d.]$').hasMatch(_expression);
    _expression += endsWithDigit ? '.' : '0.';
    notifyListeners();
  }

  void inputOperator(String op) => _append(op, startNew: false);

  void inputParenthesis(String paren) => _append(paren, startNew: paren == '(');

  void inputPercent() => _append('%', startNew: false);

  /// ± — смена знака последнего числа: `12+5` → `12+(−5)` → `12+5`.
  void toggleSign() {
    _prepare(startNew: false);
    final negative = RegExp(r'\(−([\d.]+)\)$').firstMatch(_expression);
    final number = RegExp(r'[\d.]+$').firstMatch(_expression);
    if (negative != null) {
      _expression = _expression.substring(0, negative.start) + negative.group(1)!;
    } else if (number != null) {
      _expression = '${_expression.substring(0, number.start)}(−${number.group(0)})';
    }
    notifyListeners();
  }

  /// ⌫ — удалить последний символ.
  void backspace() {
    _error = null;
    _justEvaluated = false;
    if (_expression.isNotEmpty) {
      _expression = _expression.substring(0, _expression.length - 1);
    }
    notifyListeners();
  }

  /// C — полная очистка текущего ввода.
  void clear() {
    _expression = '';
    _result = null;
    _error = null;
    _justEvaluated = false;
    notifyListeners();
  }

  /// = — вычислить выражение.
  void evaluate() {
    if (_justEvaluated) return;
    try {
      final value = formatNumber(_evaluator.evaluate(_expression));
      _history.insert(0, HistoryEntry(_expression, value));
      if (_history.length > historyLimit) _history.removeLast();
      _result = value;
      _error = null;
      _justEvaluated = true;
    } on CalcException catch (e) {
      _error = e.message;
    }
    notifyListeners();
  }

  /// Нажатие на запись истории возвращает выражение для редактирования.
  void loadFromHistory(HistoryEntry entry) {
    _expression = entry.expression;
    _result = null;
    _error = null;
    _justEvaluated = false;
    notifyListeners();
  }

  // ---------------------------------------------------------------- память

  void memoryAdd() => _changeMemory(1);

  void memorySubtract() => _changeMemory(-1);

  void _changeMemory(int sign) {
    try {
      final value = _evaluator.evaluate(_justEvaluated ? _result! : _expression);
      _memory += sign * value;
      _error = null;
    } on CalcException catch (e) {
      _error = e.message;
    }
    notifyListeners();
  }

  /// MR — подставить значение из памяти.
  void memoryRecall() {
    final text = formatNumber(_memory);
    if (_justEvaluated || _expression.isEmpty) {
      _expression = text;
      _result = null;
      _justEvaluated = false;
    } else {
      _expression += _memory < 0 ? '($text)' : text;
    }
    _error = null;
    notifyListeners();
  }

  /// MC — очистить память.
  void memoryClear() {
    _memory = 0;
    notifyListeners();
  }

  // ---------------------------------------------------------------- helpers

  void _append(String text, {required bool startNew}) {
    _prepare(startNew: startNew);
    _expression += text;
    notifyListeners();
  }

  void _prepare({required bool startNew}) {
    _error = null;
    if (_justEvaluated) {
      _expression = startNew ? '' : (_result ?? '');
      _justEvaluated = false;
    }
  }

  /// `31.0` → `31`, `0.1+0.2` → `0.3`, минус пишется как `−`.
  static String formatNumber(double value) {
    var text = double.parse(value.toStringAsPrecision(12)).toString();
    if (text.endsWith('.0')) text = text.substring(0, text.length - 2);
    return text.replaceFirst('-', '−');
  }
}
