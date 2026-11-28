import 'package:material_ui/material_ui.dart';

import '../logic/calculator_controller.dart';

/// История, текущее выражение и результат/ошибка.
class DisplayPanel extends StatelessWidget {
  const DisplayPanel({super.key, required this.controller});

  final CalculatorController controller;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final c = controller;

    final String bottomText;
    final Color bottomColor;
    if (c.error != null) {
      bottomText = c.error!;
      bottomColor = scheme.error;
    } else {
      bottomText = c.justEvaluated ? '= ${c.result}' : '';
      bottomColor = scheme.onSurface;
    }

    return Container(
      color: scheme.surfaceContainerLow,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView.builder(
              reverse: true,
              itemCount: c.history.length,
              itemBuilder: (context, i) => InkWell(
                key: Key('history_$i'),
                onTap: () => c.loadFromHistory(c.history[i]),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    c.history[i].toString(),
                    textAlign: TextAlign.right,
                    style: TextStyle(fontSize: 18, color: scheme.onSurfaceVariant),
                  ),
                ),
              ),
            ),
          ),
          if (c.memory != 0)
            Text(
              'M = ${CalculatorController.formatNumber(c.memory)}',
              key: const Key('memory'),
              style: TextStyle(color: scheme.tertiary),
            ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            reverse: true,
            child: Text(
              c.expression.isEmpty ? '0' : c.expression,
              key: const Key('expression'),
              style: const TextStyle(fontSize: 40),
            ),
          ),
          SizedBox(
            height: 48,
            child: Align(
              alignment: Alignment.centerRight,
              child: FittedBox(
                child: Text(
                  bottomText,
                  key: const Key('result'),
                  style: TextStyle(fontSize: 32, color: bottomColor, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
