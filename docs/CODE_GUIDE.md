# Путеводитель по коду

Для человека, который читает проект, чтобы принимать дизайнерские решения. Программировать не нужно: достаточно открыть `scripts/README.md` (кто кому принадлежит), затем шапки `##` в файле. Имя функции или класса в комментарии сопровождается смыслом в скобках.

Игра собирается в Godot 4.8. Одна сцена, без автозагрузки. Числа — в `scripts/data/config.gd`, видимые слова — в `scripts/data/text_ru.gd`. Что уже сделано по смыслу — `docs/IMPLEMENTED.md`. Слова на экране — `docs/GLOSSARY.md`.

## Карта папок

| Папка | Что внутри |
|---|---|
| `scenes/` | Одна сцена `main.tscn`. Мир и меню дописываются кодом. |
| `scripts/main.gd` | Точка входа: собирает арену, камеру, игрока, сценарии. |
| `scripts/runtime/` | Ход операции, сейв, шесть генераторов, шина, `binds.gd`. |
| `scripts/actors/` | Игрок и командир; рядовые — `enemies/core` и `enemies/roles`. |
| `scripts/combat/` | Пули, урон, граната; стволы — `weapons/`. |
| `scripts/world/` | `room/`, `cover/`, `hazards/`, `siege/`, `night/`, `tactics/`; волны у корня world. |
| `scripts/ui/` | Оболочка, `hud/`, `screens/`, `widgets/`. |
| `scripts/data/` | Все числа, карточки стволов и врагов, тексты. Не переезжает. |
| `scripts/fx/` | Кровь, вспышки, процедурный звук. |
| `scripts/checks/` | Проверки по подпапкам. В игру не входят. |
| `docs/` | Библия, баланс, глоссарий, этот файл. |

## Как запустить

1. Godot 4.8 → Import → папка проекта.
2. F5 (Play). Открывается `scenes/main.tscn`, первым работает `main.gd`.
3. Сборка без окна: `godot --headless --path . --quit`.
4. Одна проверка: `godot --headless --path . --script res://scripts/checks/<область>/ИМЯ.gd` (рекурсивно под `checks/`). Флаг `--quit-after` не ставить.

## Порядок чтения (от входа к деталям)

1. `scripts/main.gd` — что создаётся при старте и при входе в помещение.
2. `scripts/runtime/flow.gd` — меню → карта → помещение → зачистка → пауза → итог.
3. `scripts/runtime/flow_store.gd` — сейв `run.cfg`, результаты, счёт B1.
4. `scripts/ui/shell.gd` — какие экраны рисуются поверх боя.
5. `scripts/actors/player.gd` — ход, здоровье, удар V, граната G.
6. `scripts/combat/weapons/weapon.gd` и `weapon_fire.gd` — слоты, обойма, выстрел.
7. `scripts/data/config.gd` — все числа (здоровье, таймеры, счёт).
8. `scripts/data/catalog.gd` — кто какой враг и какой скрипт у него.
9. `scripts/world/wave_manager.gd` и `director.gd` — состав групп.
10. `scripts/world/night/night.gd` — фонарь, батарея, слух (ночная операция).
11. `scripts/world/siege/siege.gd` — три помещения, волны, ящики (осада).
12. `scripts/data/text_ru.gd` — всё, что игрок читает на экране.
13. `scripts/ui/hud/hud.gd` — панели боя: ствол, жизнь, подсказки.
14. `scripts/checks/README.md` — какая проверка что стережёт.

## Где что искать

| Хочешь | Куда |
|---|---|
| Урон дробовика (обычный / бронебой / огонь, дробины) | `scripts/data/config.gd`, константы `SHOTGUN_RAW_DAMAGE`, `SHOTGUN_AP_DAMAGE`, `SHOTGUN_FIRE_DAMAGE`, `SHOTGUN_PELLETS` |
| Урон револьвера или ПП | `scripts/data/relics.gd`, словарь `GUNS`, поле `"damage"` |
| Текст кнопки или подсказки | `scripts/data/text_ru.gd` |
| Добавить вид противника | карточка в `scripts/data/catalog.gd` (`ENEMIES`) и скрипт в `scripts/actors/enemies/roles/` |
| Состав группы в помещении | `scripts/world/tactics/director.gd`, числа тел — `ROOM_BODIES` в `config.gd` |
| Архетип, двери, опасности | `scripts/data/archetypes.gd`; форма — `room_shape.gd`; двери — `door.gd`; таблица — `docs/ARCHETYPES.md`; вход — `spawn_entry.gd` |
| Сборные плиты и прозрачность камеры | `cover_kit.gd`, `cover_fade.gd` |
| Интервал волн осады 40–60 с | `config.gd`: `SIEGE_FIRST_DELAY`, `SIEGE_WAVE_MIN`, `SIEGE_WAVE_MAX` |
| Батарея фонаря 240 с | `config.gd`: `FLASHLIGHT_BATTERY`; логика — `scripts/world/night/night.gd` |
| Луч фонаря с тенью | `FLASHLIGHT_ENERGY`, `FLASHLIGHT_ATTEN`; `night._apply_player_light` |
| Засвет от выстрела 5 м | `config.gd`: `MUZZLE_FLASH_RANGE`; `night._muzzle_lit` |
| Свет с рубильника 20% | `config.gd`: `SWITCH_LIGHT_CHANCE`; `night.try_switch_lights`, турель — `main.pull_switch` |
| Сейв помещения | `flow_store.save_place` → `run.cfg` `place`; бой — JSON `fight`; продолжение — `flow._restore_place` + `waves.restore_fight`; проверка — `save_check.gd` |
| Полоска рывка на HUD | `hud_view.gd` ProgressBar «Рывок»; на перезарядке ×0,8 — `player.dash_speed` / `DODGE_RELOAD_SCALE` |
| Счёт за убийство ×10 | `config.gd`: `SCORE_KILL`; сборка счёта — `flow_store.compute_score` |
| Восемь стартовых стволов | `scripts/data/relics.gd`, массив `KITS`; экран — `ui/screens/new_run.gd` |
| Клавиша (зум, фонарь, переназначение) | `scripts/runtime/binds.gd`; UI — вкладка «Игра» в `ui/screens/settings.gd`; проверка — `checks/input_check.gd` |
| Пауза, «Сохранить и выйти» | `scripts/ui/screens/pause.gd`; запись сейва — `flow_store._write_run` (`place`, `node`) |
| Полоска здоровья на HUD | `scripts/ui/widgets/hp_bar.gd`; сборка панелей — `hud_view.gd` |
| Цвет и сжатие укрытия от прочности | `scripts/world/cover/cover.gd` |
| Запрещённые слова в текстах | `text_ru.forbidden_stems`; проверка — `checks/text_check.gd` |

## Глоссарий кода

| Слово в файле | Простыми словами |
|---|---|
| `signal` | Сообщение «случилось событие» (убийство, выстрел). Другие узлы могут подписаться. |
| `preload` | Файл подключается заранее, без автозагрузки Godot. |
| `class_name` | Короткое имя типа, как у `Config`. |
| `extends` | Тот же узел плюс общее поведение родителя. Командир наследует удары, ствол — стрельбу, HUD — раскладку панелей. Отдельного объекта-родителя на арене нет. Карта — `scripts/README.md`. |
| `Node` / `Node3D` | Кусок сцены. `Node3D` ещё имеет место в мире. |
| `SceneTree` | Дерево всей запущенной игры. Проверки сами себе такое дерево. |
| `group` | Ярлык поиска: `"player"`, `"flow"`, `"siege"`. |
| `@onready` | В этом проекте почти не используется: узлы создаёт код. |
| `export` | Поле, которое видно в инспекторе Godot. Карточки врагов живут в `catalog.gd`, не в инспекторе. |
| `RandomNumberGenerator` | Генератор случайных чисел. Код операции открывает шесть отдельных потоков (`streams.gd`). |
| `ConfigFile` | Текстовый сейв `run.cfg` / `settings.cfg` / `records.cfg`. |
| `queue_free` | «удали этот узел в конце кадра» (сломалось укрытие, подобрали предмет). |
| `headless` | Godot без окна, для проверок. |
| `InputMap` | Таблица клавиш. Дефолты и `[input]` — `binds.gd`. Колесо и Esc не переназначаются. |
| `bool` / `int` / `float` | Да/нет, целое число, дробное число. |
