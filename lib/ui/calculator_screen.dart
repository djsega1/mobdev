import 'package:material_ui/material_ui.dart';

import '../logic/calculator_controller.dart';
import 'display_panel.dart';
import 'keypad.dart';

/// Главный экран: дисплей + клавиатура.
///
/// Контроллер живёт в State, который Flutter не пересоздаёт при повороте экрана,
/// поэтому выражение, история, память, результат и ошибка сохраняются.
class CalculatorScreen extends StatefulWidget {
  const CalculatorScreen({super.key});

  @override
  State<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends State<CalculatorScreen> {
  final _controller = CalculatorController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) {
            final display = DisplayPanel(controller: _controller);
            final keypad = Keypad(controller: _controller);
            if (MediaQuery.orientationOf(context) == Orientation.landscape) {
              return Row(
                children: [
                  Expanded(child: display),
                  Expanded(child: keypad),
                ],
              );
            }
            return Column(
              children: [
                Expanded(flex: 4, child: display),
                Expanded(flex: 6, child: keypad),
              ],
            );
          },
        ),
      ),
    );
  }
}
