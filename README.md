# Лабораторная работа №1 — «Продвинутый калькулятор» (Flutter)

Калькулятор вычисляет выражение целиком с учётом приоритета операций и скобок:
`12 + 5 × 3 = 27`, `(12 + 5) × 3 = 51`.

## Что нужно установить (macOS)

```bash
brew install --cask flutter                     # Flutter SDK (вместе с Dart)
brew install openjdk@21                         # Java для сборки под Android
brew install --cask android-commandlinetools    # sdkmanager / avdmanager
```

Android SDK и эмулятор:

```bash
export JAVA_HOME=/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home
SDK=$HOME/Library/Android/sdk
mkdir -p $SDK
sdkmanager --sdk_root=$SDK --licenses
sdkmanager --sdk_root=$SDK "cmdline-tools;latest" "platform-tools" "emulator" \
  "platforms;android-36" "build-tools;36.1.0" "system-images;android-36;google_apis;arm64-v8a"
$SDK/cmdline-tools/latest/bin/avdmanager create avd -n Pixel_8 \
  -k "system-images;android-36;google_apis;arm64-v8a" -d pixel_8
flutter config --jdk-dir "$JAVA_HOME" --android-sdk $SDK
flutter doctor                                  # Flutter и Android toolchain должны быть с ✓
```

Для iOS-симулятора вместо этого нужен Xcode из App Store и `sudo xcode-select -s /Applications/Xcode.app`.

## Запуск из терминала

```bash
flutter pub get                       # скачать зависимости
flutter emulators --launch Pixel_8    # запустить эмулятор Android
flutter run                           # собрать и запустить (r — hot reload, R — перезапуск, q — выход)
flutter test                          # все тесты
flutter analyze                       # статический анализ
```

Первая сборка под Android занимает несколько минут (Gradle скачивает зависимости и NDK).

## Запуск из VS Code

1. Установить расширения **Flutter** и **Dart** (Dart-Code).
2. Если Flutter установлен через brew, а VS Code запускается из Dock, указать путь к SDK в настройках:
   `"dart.flutterSdkPath": "/opt/homebrew/share/flutter"`.
3. Открыть папку проекта, в статус-баре справа внизу выбрать устройство (**Pixel 8**), нажать **F5**.
   При сохранении файла срабатывает hot reload.
4. Тесты — вкладка **Testing** или ссылки «Run | Debug» над каждым тестом.
5. Поворот экрана в эмуляторе — кнопки ⟲ ⟳ на боковой панели.

## Структура

```
lib/
  main.dart                        # точка входа, MaterialApp и тема
  logic/expression_evaluator.dart  # разбор и вычисление выражения (рекурсивный спуск), ошибки
  logic/calculator_controller.dart # состояние: выражение, результат, ошибка, история, память
  ui/calculator_screen.dart        # экран, раскладка для портретной/альбомной ориентации
  ui/display_panel.dart            # история, выражение, результат/ошибка
  ui/keypad.dart                   # кнопки
test/
  expression_evaluator_test.dart   # приоритеты, скобки, %, ошибки
  calculator_controller_test.dart  # кнопки, история, память
  widget_test.dart                 # UI и поворот экрана
android/, ios/                     # платформенные обёртки, сгенерированы flutter create
```

Логика вычисления (`ExpressionEvaluator`, `CalculatorController`) отделена от UI и проверяется тестами без виджетов.

## Функциональность

- `+ − × ÷`, вещественные числа, скобки, приоритет операций, `=`.
- `C` — очистка ввода, `⌫` — удалить символ, `±` — сменить знак последнего числа (`5` → `(−5)`),
  `%` — процент (`200 + 10% = 220`, `50 × 10% = 5`).
- История последних 10 вычислений; нажатие на запись возвращает выражение в калькулятор.
- Память `M+`, `M−`, `MR`, `MC`.
- Состояние хранится в `State` экрана, который Flutter не пересоздаёт при повороте, поэтому выражение,
  история, память, результат и ошибка сохраняются.
- Ошибки (приложение не падает): деление на ноль, неправильные скобки, два оператора подряд,
  несколько точек в числе, пустое выражение, выражение заканчивается оператором.

## Как вычисляется выражение

`ExpressionEvaluator` сначала проверяет строку (`_validate`), затем разбирает её рекурсивным спуском (`_Parser`).
Каждый уровень приоритета — отдельная функция, которая за операндами обращается к уровню ниже:

```
parseExpression   A + B − C …   (самый низкий приоритет)
  └─ parseTerm    A × B ÷ C …
      └─ parseUnary    −A  или  A%
          └─ parsePrimary   число  или  ( expression )  ← для скобок снова вызывается parseExpression
```

Все функции делят строку `s` и курсор `pos`: каждая «съедает» свой кусок и сдвигает курсор,
а следующая продолжает с этого места. `_peek` — символ под курсором без сдвига (`null` в конце строки).

### Стек вызовов для `2×(3+4)−5`

```
s   =  2  ×  (  3  +  4  )  −  5
pos =  0  1  2  3  4  5  6  7  8      длина 9
```

Отступ — глубина вызова, `←` — возврат значения:

```
parseExpression#1                         pos=0
│ result = parseTerm#1()
│ │ result = parseUnary#1()
│ │ │ _peek='2' не '−'
│ │ │ value = parsePrimary#1()
│ │ │ │ _peek='2' не '('  → regex с pos 0 читает "2"
│ │ │ │ pos = 1
│ │ │ │ ← 2
│ │ │ _peek='×' не '%'
│ │ │ ← _Value(2)
│ │ result = 2
│ │ while: _peek='×' ✓  → op='×', pos=2
│ │ right = parseUnary#2()
│ │ │ _peek='(' не '−'
│ │ │ value = parsePrimary#2()
│ │ │ │ _peek='(' ✓ → pos=3
│ │ │ │ value = parseExpression#2()          ← РЕКУРСИЯ: заходим внутрь скобок
│ │ │ │ │ result = parseTerm#2()
│ │ │ │ │ │ parseUnary#3 → parsePrimary#3: читает "3", pos=4  ← 3
│ │ │ │ │ │ while: _peek='+' — не × и не ÷, выходим
│ │ │ │ │ │ ← _Value(3)
│ │ │ │ │ result = 3
│ │ │ │ │ while: _peek='+' ✓ → op='+', pos=5
│ │ │ │ │ term = parseTerm#3()
│ │ │ │ │ │ parseUnary#4 → parsePrimary#4: читает "4", pos=6  ← 4
│ │ │ │ │ │ while: _peek=')' — выходим
│ │ │ │ │ │ ← _Value(4)
│ │ │ │ │ result = 3 + 4 = 7
│ │ │ │ │ while: _peek=')' — не + и не −, выходим
│ │ │ │ │ ← _Value(7)                       ← вышли из скобок
│ │ │ │ _peek=')' ✓ → pos=7
│ │ │ │ ← 7
│ │ │ _peek='−' не '%'
│ │ │ ← _Value(7)
│ │ result = 2 × 7 = 14
│ │ while: _peek='−' — не × и не ÷, выходим
│ │ ← _Value(14)
│ result = 14
│ while: _peek='−' ✓ → op='−', pos=8
│ term = parseTerm#4()
│ │ parseUnary#5 → parsePrimary#5: читает "5", pos=9  ← 5
│ │ while: _peek=null (конец) — выходим
│ │ ← _Value(5)
│ result = 14 − 5 = 9
│ while: _peek=null — выходим
│ ← _Value(9)
```

После возврата `evaluate()` проверяет `isAtEnd` (`pos == 9`, строка прочитана целиком) и возвращает **9**.

Что видно из трассировки:

1. **Скобки — это рекурсия.** `parsePrimary#2` вызывает новый `parseExpression#2`; пока он не вернёт 7,
   внешние вызовы ждут.
2. **Каждая функция останавливается на «чужом» символе.** `parseExpression#2` не знает, что делать с `)`, и просто
   возвращается; скобку съедает открывший её `parsePrimary#2`.
3. **Приоритет получается сам.** Умножение целиком выполняется внутри `parseTerm` и возвращается в
   `parseExpression` готовым числом, поэтому `12+5×3 = 27`, а не `51`.
4. **Ошибка прерывает весь стек.** Например, в `5÷(3−3)` `parseTerm` бросает `CalcException(divisionByZero)`,
   исключение проходит через все вызовы и ловится в `CalculatorController.evaluate()`, который показывает текст ошибки.
