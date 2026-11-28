import 'package:advanced_calculator/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> tapKeys(WidgetTester tester, List<String> keys) async {
  for (final k in keys) {
    await tester.tap(find.byKey(Key('btn_$k')));
    await tester.pump();
  }
}

String textOf(WidgetTester tester, String key) => tester.widget<Text>(find.byKey(Key(key))).data!;

void main() {
  testWidgets('вычисление через кнопки и ошибка', (tester) async {
    await tester.pumpWidget(const CalculatorApp());

    await tapKeys(tester, ['1', '2', '+', '5', '×', '3', '=']);
    expect(textOf(tester, 'result'), '= 27');
    expect(find.text('12+5×3 = 27'), findsOneWidget);

    await tapKeys(tester, ['5', '÷', '0', '=']);
    expect(textOf(tester, 'result'), 'Деление на ноль');
  });

  testWidgets('поворот экрана не теряет состояние', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 800);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const CalculatorApp());
    await tapKeys(tester, ['7', '×', '6', '=', 'M+', '1', '÷', '0', '=']);

    // Выражение, история, память и ошибка — в обеих ориентациях.
    void expectStateKept() {
      expect(textOf(tester, 'expression'), '1÷0');
      expect(textOf(tester, 'result'), 'Деление на ноль');
      expect(find.text('7×6 = 42'), findsOneWidget);
      expect(textOf(tester, 'memory'), 'M = 42');
    }

    expectStateKept();
    tester.view.physicalSize = const Size(800, 400); // альбомная ориентация
    await tester.pumpAndSettle();
    expectStateKept();
    tester.view.physicalSize = const Size(400, 800); // обратно в портрет
    await tester.pumpAndSettle();
    expectStateKept();

    // Последний результат тоже сохраняется.
    await tapKeys(tester, ['⌫', '2', '=']);
    tester.view.physicalSize = const Size(800, 400);
    await tester.pumpAndSettle();
    expect(textOf(tester, 'result'), '= 0.5');
  });
}
