import 'package:material_ui/material_ui.dart';

import '../logic/calculator_controller.dart';

/// Клавиатура калькулятора.
class Keypad extends StatelessWidget {
  const Keypad({super.key, required this.controller});

  final CalculatorController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final scheme = Theme.of(context).colorScheme;

    Widget button(String label, VoidCallback onTap, {Color? color, Widget? child}) => Expanded(
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: FilledButton.tonal(
          key: Key('btn_$label'),
          style: FilledButton.styleFrom(
            backgroundColor: color,
            padding: EdgeInsets.zero,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          onPressed: onTap,
          child: child ?? FittedBox(child: Text(label, style: const TextStyle(fontSize: 24))),
        ),
      ),
    );

    Widget digit(String d) => button(d, () => c.inputDigit(d));
    Widget op(String o) => button(o, () => c.inputOperator(o), color: scheme.secondaryContainer);
    Widget row(List<Widget> buttons) => Expanded(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: buttons),
    );

    return Padding(
      padding: const EdgeInsets.all(4),
      child: Column(
        children: [
          row([
            button('MC', c.memoryClear),
            button('MR', c.memoryRecall),
            button('M+', c.memoryAdd),
            button('M−', c.memorySubtract),
          ]),
          row([
            button('C', c.clear),
            button('(', () => c.inputParenthesis('(')),
            button(')', () => c.inputParenthesis(')')),
            // Символа ⌫ нет в стандартном шрифте — используем иконку.
            button('⌫', c.backspace, child: const Icon(Icons.backspace_outlined)),
          ]),
          row([button('±', c.toggleSign), button('%', c.inputPercent), op('÷'), op('×')]),
          row([digit('7'), digit('8'), digit('9'), op('−')]),
          row([digit('4'), digit('5'), digit('6'), op('+')]),
          row([digit('1'), digit('2'), digit('3'), button('.', c.inputDecimalPoint)]),
          row([digit('0'), button('=', c.evaluate, color: scheme.primaryContainer)]),
        ],
      ),
    );
  }
}
