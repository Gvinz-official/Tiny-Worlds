# Tiny Worlds: Little Island

Уютная top-down песочница на Godot 4.8 (GDScript). Документы проекта:
[GDD](docs/GDD.md) · [TDD](docs/TDD.md) · [План](docs/PLAN.md).

## Запуск
1. Установите **Godot 4.8-stable** (стандартная сборка, не .NET).
2. Откройте `project.godot` в редакторе: при первом открытии Godot импортирует ассеты.
3. F5 — запуск.

## Управление (текущее)
| Клавиша | Действие |
|---|---|
| WASD / стрелки | ходить (прогулка) / двигать камеру (стройка) |
| Shift | бежать |
| B | переключить режим: прогулка ↔ стройка |
| Средняя кнопка мыши | тащить камеру (стройка) |
| Колесо мыши | зум ×1 / ×2 / ×3 |
| L (на заставке) | сменить язык |
| Esc | вернуться на заставку |
| **F3** (только debug) | скорость времени ×1 / ×10 / ×60 |
| **F4** (только debug) | открыть случайный соседний участок |

## Тесты
```bash
godot --headless --path . --import
godot --headless --path . -s res://tests/run_tests.gd
```
Код выхода 0 — все тесты прошли.

## Графика
Все спрайты рисуются кодом из палитры проекта (Python 3 + Pillow):
```bash
python3 tools/art/build_all.py
```
Генераторы лежат в `tools/art/`. Палитра в `tools/art/palette.py`: любой цвет
вне палитры вызывает ошибку генерации.

## Скриншот без монитора
```bash
xvfb-run -a godot --path . -s res://tools/screenshot.gd -- res://scenes/main/boot.tscn out.png 30 ru
```

## Лицензии сторонних ассетов
- Шрифт **Fusion Pixel Font** (12px, подмножество Latin + Cyrillic) © TakWolf,
  SIL Open Font License 1.1 — `assets/fonts/OFL-fusion-pixel.txt`.
