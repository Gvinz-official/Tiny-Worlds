# Tiny Worlds: Little Island — Technical Design Document

> Статус: **черновик на утверждение**.

---

## 1. Платформа и движок

| Параметр | Значение |
|---|---|
| Движок | **Godot 4.8-stable** (последняя стабильная на 13.12.2026). Фиксируется на весь проект |
| Язык | GDScript со **статической типизацией** (предупреждения о нетипизированном коде включены) |
| Рендерер | **Compatibility** (OpenGL 3.3): максимальная совместимость Linux и Windows, 2D-свет поддерживается |
| Базовое разрешение | 640×360, `stretch_mode = viewport`, `scale_mode = integer` |
| Фильтрация | Nearest, без mipmaps |
| Цель FPS | стабильные 60 на слабом ноутбуке (эталон для тестов: ASUS TUF F15 с запасом) |
| Экспорт | Linux x86_64 и Windows x86_64 |

## 2. Архитектурные принципы
1. **Данные отдельно от поведения.** Предметы, существа, правила, квесты и
   торговцы описываются ресурсами `.tres`, а не отдельными скриптами.
2. **Состояние отдельно от отображения.** `IslandState` — чистые данные (что
   где стоит). Ноды на сцене — визуальное представление, которое строится по
   данным. Сохранение сериализует только данные.
3. **Минимум глобальных синглтонов.** Autoload только для того, что живёт
   дольше одной сцены.
4. **Связь через сигналы** (шина `Events`) вместо прямых ссылок между системами.
5. **Пересчёт по событию**, а не каждый кадр (экология, Harmony).

## 3. Autoload (глобальные)

| Autoload | Назначение |
|---|---|
| `Events` | шина сигналов (object_placed, creature_discovered, currency_changed…) |
| `Database` | реестр всех ресурсов данных по `id` (загружается при старте) |
| `Settings` | настройки пользователя, применение и сохранение в `user://settings.cfg` |
| `SaveManager` | слоты, автосохранение, бэкапы, миграции |
| `GameSession` | состояние текущей игры: кошелёк, инвентарь, прогресс, альбом (данные, без нод) |
| `AudioManager` | музыка (кроссфейд день/ночь), SFX-пул, шины громкости |

## 4. Системы внутри игровой сцены (не глобальные)

| Система | Ответственность |
|---|---|
| `IslandWorld` | корень мира, строит отображение по `IslandState` |
| `IslandRenderer` | процедурно рисует весь остров (трава, обрыв, «днище», контур) в одну текстуру по маске суши |
| `GridService` | занятость клеток, футпринты, проверки границ и участков |
| `TerrainPainter` | рисуемые слои (пруды, дорожки), автотайлинг берегов |
| `PlacementController` | режим строительства: предпросмотр, установка, перемещение, удаление |
| `CommandHistory` | Undo/Redo (паттерн Command) |
| `PlayerController` | персонаж, движение, взаимодействие |
| `CameraRig` | слежение и свободная камера, целочисленный зум |
| `EcologySystem` | карта влияния тегов, проверка правил обитания, вместимость зон |
| `CreatureDirector` | спавн, приманки, потолок активных существ, уход в инвентарь |
| `Creature` (сцена) | одна универсальная сцена + `CreatureData` + машина состояний |
| `DayNightCycle` | время суток, тонировка, сигнал смены фазы |
| `HarmonyCalculator` | подсчёт Harmony по разнообразию, уровни острова |
| `ProductionSystem` | таймеры сбора и продукции |
| `QuestBoard` | генерация, перезарядка в реальном времени, редкие квесты |
| `TraderSystem` | условия прихода, ассортимент, взвешенный рандом |
| `AchievementTracker` | подписка на `Events`, выдача наград |
| `OfflineProgress` | расчёт дохода за время отсутствия, защита от подкрутки часов |
| `TutorialDirector` | шаги обучения духа острова по событиям |
| `DevTools` | режим разработчика, только в debug-сборке |

## 5. Схема взаимодействия

```mermaid
flowchart LR
  Input --> PlacementController
  Input --> PlayerController
  PlacementController --> CommandHistory --> IslandState
  PlayerController -->|harvest/clear| IslandState
  IslandState -->|object_changed| EcologySystem
  EcologySystem -->|habitat_ready| CreatureDirector
  CreatureDirector -->|creature_discovered| GameSession
  EcologySystem --> HarmonyCalculator --> GameSession
  DayNightCycle --> EcologySystem
  DayNightCycle --> CreatureDirector
  GameSession --> Events
  Events --> UI
  Events --> AchievementTracker --> GameSession
  QuestBoard <--> GameSession
  TraderSystem <--> GameSession
  SaveManager <-->|serialize| GameSession
  SaveManager <-->|serialize| IslandState
```

## 6. Модель данных (ресурсы)

```text
ItemData (базовый)        id, name_key, desc_key, icon, rarity, stack_max, sell_price
├── PlaceableData         sprite_frames/variants, footprint: Vector2i, category,
│                         cost: Dictionary{currency:int}, habitat_tags: Dictionary{tag:strength},
│                         influence_radius, surface (ground/water/any), can_rotate,
│                         rotations, can_overlap, unlock_level, light: bool,
│                         production: ProductionData?
├── ConsumableData        (приманки, лампочки, семена-расходники)
└── CosmeticData          (слот, спрайт-слой)

CreatureData              id, name_key, hint_key, rarity, size, sprite_frames,
                          variants: Array[CreatureVariant], habitat: HabitatRule,
                          active_time, movement (walk/fly/swim), produces: ItemData?
HabitatRule               required_tags: Dictionary{tag:min_strength},
                          min_zone_tiles, time_condition, min_island_level, capacity_per_zone
ObstacleData              id, sprite, clear_time, required_tool, drop_table: DropTable
DropTable                 Array[{item, weight, min, max}] — общий для дропа, торговцев, квестов
QuestTemplate             requirements, reward, rarity, weight
TraderData                id, arrival_rule, stock: DropTable, rare_stock: DropTable
AchievementData           id, condition (тип + параметры), reward, secret: bool
IslandLevelData           harmony_required, unlocks, object_limit, new_plots
```

Все игровые числа (баланс) лежат в ресурсах, а не в коде. Это заодно
готовит почву для модов в будущем.

## 7. Экология: алгоритм
- **Карта влияния:** для каждого тега хранится `PackedFloat32Array` размером
  с остров. Когда объект ставят или убирают, его вклад (тег × сила в радиусе)
  прибавляется или вычитается **инкрементально**. Это O(радиус²), полного
  пересчёта нет.
- Изменённые области помечаются **грязными чанками** 8×8. Проверка правил идёт
  по таймеру (раз в ~1 с) только для грязных чанков и при смене фазы суток.
- Зона вида — связная область клеток, где все `required_tags` ≥ порога.
  Вместимость = площадь / коэффициент вида.
- Существа живут вне физики: простое перемещение по клеткам (A* не нужен,
  случайные цели внутри своей зоны). Мелкие летающие двигаются без учёта коллизий.

## 8. Сохранения
- Формат: **JSON** (читаемо, легко мигрировать).
- Путь: `user://saves/slot_{1..3}/save.json` + `save.bak1.json`, `save.bak2.json`.
- Запись атомарная: пишем в `save.tmp`, проверяем, перемещаем бэкапы по кругу, потом rename.
- Заголовок: `format_version`, `game_version`, `saved_at_unix`, `checksum`
  (контрольная сумма для обнаружения повреждения, не античит).
- Загрузка: если файл повреждён или checksum не сходится, берём bak1, потом bak2,
  и сообщаем игроку.
- **Миграции:** цепочка функций `migrate_v1_to_v2()` и т.д. применяется по порядку.
- Содержимое: персонаж, имя острова, участки, объекты (id, позиция, поворот,
  вариация, состояние и таймеры), препятствия, рисуемые слои, существа на острове
  и в инвентаре, кошелёк, инвентарь, альбом, Harmony и уровень, достижения,
  квесты и их таймеры, торговцы, время суток, метка последнего выхода,
  прогресс обучения.
- Настройки хранятся отдельно в `user://settings.cfg` (ConfigFile), общие для всех слотов.
- Автосохранение каждые ~2 мин, при выходе и при `NOTIFICATION_WM_CLOSE_REQUEST`.

## 9. Локализация
Встроенный `TranslationServer` с CSV-таблицей (`ru`, `en`). Весь текст хранится
как ключи вида `ITEM_OAK_NAME`. Шрифт пиксельный с кириллицей (лицензия OFL/CC0).

## 10. Ввод
Все действия заведены через **InputMap**, переназначение хранится в настройках.
Геймпад архитектурно возможен (InputMap), но в MVP не настраивается.

## 11. Графика: пайплайн
- **Генерация спрайтов кодом:** `tools/art/` — Python 3 + Pillow. Скрипты
  рисуют PNG попиксельно строго по палитре `tools/art/palette.py` (палитра ТЗ).
  Результат кладётся в `assets/sprites/...` и коммитится вместе со скриптами.
  В игру сами скрипты не попадают.
- Кастомизация персонажа: слои (тело, волосы, наряд, аксессуар) +
  **шейдер замены палитры** для цветов.
- Шейдеры Godot: покачивание растений (vertex), рябь воды, обводка
  выделения, мерцание светлячков.
- Ночь: `CanvasModulate` по градиенту суток + `PointLight2D` у источников света.
- **Плагины:** не планируются. Каждый плагин согласуется отдельно с обоснованием.

### 11.0. Персонаж
Слои (волосы сзади → тело → одежда → волосы спереди) рисуются **ключевыми
цветами** `key_1..key_4` (R = 0,2·тон, G = 0, B = 1). Шейдер
`palette_swap.gdshader` заменяет ключи на тона выбранного набора из
`Palette.RAMPS` (кожа, волосы, одежда). Лист: кадр 24×32, 6 колонок, строки =
анимация × направление (idle 4, walk 6, run 6; вниз/вверх/вбок; правое
направление получается зеркалом левого). Движение по осям раздельно: игрок
скользит вдоль края острова; проходимость проверяется по пикселям суши.

### 11.0.1. Строительство
`ObjectLayer` (данные + занятость клеток + единая проверка `check()` с
причиной отказа) ← `CommandHistory` (Place/Remove/Change, обе стороны
валидируются) ← `PlacementController` (ввод, «призрак», перетаскивание,
удаление удержанием). `ObjectsView` держит по спрайту на объект под
y-сортированным `Entities`; якорь спрайта — низ-центр футпринта.
Блокирующие объекты нельзя ставить на клетки под ногами персонажа.

**Земля (веха 4).** `TerrainLayer` — клетка → тип (вода, тропинка, камень,
доски). У объектов есть `surface`: наземные нельзя ставить на воду, водные
(кувшинка) — только на воду; воду нельзя рисовать под наземным объектом и
под персонажем, а убрать воду из-под кувшинки нельзя. По воде не ходят.
Мазок кисти (`TerrainStroke`) применяется сразу, а в историю попадает одним
`TerrainCommand`. `TerrainRenderer` рисует куски 8×8 тайлов тем же
билинейным полем, что и остров; `TerrainView` перерисовывает только
изменённые куски (не больше 4 за кадр).

**Препятствия.** `ObstacleData` (наследник `PlaceableData`, категория
`obstacle`, не продаётся и не считается в лимит). `ObstacleSpawner`
детерминированно (сид острова + участок) заполняет ~8% суши участка, кроме
стартовой зоны 7×7. `ObstacleClearer` в режиме прогулки: цель — клетка перед
персонажем, удержание E, анимация `action`, полоска прогресса, щепки; по
завершении — `Events.obstacle_cleared` и `Events.rewards_dropped` (кошелёк
подключится на вехе 6), всплывающие «+N». Расчистка не отменяется Ctrl+Z.

### 11.1. Отрисовка острова
Остров не собирается из тайлов, а **рисуется процедурно** (`IslandRenderer`)
в одну текстуру по маске суши из `IslandState`:
1. Билинейное поле по центрам тайлов с порогом 0.5 даёт скруглённые выпуклые
   и мягкие вогнутые углы для любой формы.
2. Под сушей выдавливаются обрыв (12 px) и сужающееся каменное «днище».
3. Цвета строго из палитры: детерминированный шум, пятна травы, пучки травинок.
4. Контур `#283B42`.

Перерисовка нужна только при открытии участка: ~0,25 с на старте, ~1,6 с на
максимуме 64×64. Береговая линия задаётся плавным 1D-шумом вдоль краёв
участков. Открытие участка **только добавляет сушу**.

## 12. Звук
- Шины: Master → Music, SFX, Ambience.
- Музыка и эффекты генерируются ИИ-сервисом (это тратит кредиты пользователя;
  список согласуется заранее). Формат: OGG.

## 13. Проверка качества
- **Headless-тесты:** собственный минимальный раннер
  `godot --headless -s tests/run_tests.gd`, без внешних зависимостей. Покрывают
  логику: сетку, экономику, правила экологии, сохранения и миграции, оффлайн-доход.
- **Смоук-тест:** перед каждым push проект импортируется и запускается
  headless без ошибок в логе.
- **Скриншоты:** запуск под виртуальным дисплеем (Xvfb) для визуальной проверки.
- **Игровое ощущение** проверяет пользователь на своей машине после каждого этапа.

## 14. Структура папок

```text
Tiny-Worlds/
├── project.godot
├── docs/                     # GDD, TDD, план
├── assets/
│   ├── sprites/{terrain,nature,buildings,creatures,characters,decorations,obstacles,ui,fx}/
│   ├── tilesets/
│   ├── shaders/
│   ├── fonts/
│   └── audio/{music,sfx,ambience}/
├── data/                     # ресурсы .tres
│   ├── items/  placeables/  consumables/  cosmetics/
│   ├── creatures/  obstacles/  traders/  quests/
│   ├── achievements/  island_levels/  drop_tables/
├── localization/             # translations.csv
├── scenes/
│   ├── main/                 # Boot, MainMenu, CharacterCreator
│   ├── world/                # IslandWorld, Terrain
│   ├── objects/              # PlacedObject (универсальная), Obstacle
│   ├── creatures/            # Creature (универсальная)
│   ├── player/
│   └── ui/                   # HUD, окна, виджеты
├── scripts/
│   ├── autoload/             # Events, Database, Settings, SaveManager, GameSession, AudioManager
│   ├── data/                 # классы ресурсов (ItemData, CreatureData…)
│   ├── world/  building/  ecology/  creatures/  player/
│   ├── progression/  economy/  saving/  ui/  dev/
├── tests/                    # headless-тесты
└── tools/art/                # генераторы спрайтов (не входят в экспорт)
```

## 15. Производительность
- Объекты острова — `Sprite2D` без физики. Для одинакового декора возможен
  батчинг через `TileMapLayer`.
- Экология инкрементальная, без пересчёта каждый кадр.
- Существа за пределами экрана упрощают обновление (низкий тик).
- Потолок активных существ ~40–60.
- Профилирование на максимальном острове 64×64 с ~1500 объектами.
