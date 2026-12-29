## Контекст сцены: сумка ссылок, не узел дерева и не автозагрузка.
## Главная сцена создаёт один экземпляр, пишет current; при выходе из дерева сбрасывает. Модули ходят сюда, а не в get_node.
## Док: docs/IMPLEMENTED.md › Мир и состояния
extends RefCounted

## Текущий контекст живой сцены. Главная сцена пишет при старте и сбрасывает при выходе.
static var current: RefCounted

## Корневой узел главной сцены (main.gd).
var host: Node3D
## Камера: слежение, зум, тряска (camera_rig.gd).
var rig: RefCounted
## Стены и зажим тел помещения (room_shell.gd).
var walls: RefCounted
## Двери игрока и противника (room_portals.gd).
var portals: RefCounted
## Коробки и стволы с пола или с трупа (room_loot.gd).
var loot: RefCounted
## Вход, раскладка, зачистка, рубильник (room_run.gd).
var room_run: RefCounted
## Тумба, снабженец, ряды покупок (room_fill.gd).
var fill: RefCounted
## Отладка F3/F4/F6/F7 (debug_f7.gd).
var debug: RefCounted
## Ход операции: меню, карта, помещение, пауза, итог (flow.gd).
var flow: Node
## Выпуск групп противника по таймеру (wave_manager.gd).
var waves: Node
## Жетоны «кому сейчас бить» (tactics.gd).
var tactics: Node
## Фонарь и слух ночной операции (night.gd).
var night: Node
## Герой на арене (player.gd).
var player: Node3D
## Вспышки, кровь, обломки (effects.gd).
var effects: Node
## Панели боя (hud.gd).
var hud: Node
## Шина убийств, попаданий и выстрелов (event_bus.gd).
var bus: Node
## Камера мира, которую ведёт rig.
var camera: Camera3D
## Склад повторно используемых пуль (pool.gd).
var pool: Node
## Сетка текущего помещения.
var layout: Dictionary = { }
## Код арены текущего помещения.
var arena_seed: int = 0
## Сдвиг превью F4.
var preview_salt: int = 0
## Рубильник света помещения.
var lights_on: bool = false
## Краска пола биома.
var floor_material: StandardMaterial3D
## Краски стен биома.
var wall_materials: Array[StandardMaterial3D] = []
## Небо и окружение мира.
var world_environment: Environment
## Направленный свет мира.
var world_light: DirectionalLight3D
## Яркость свечения после применения качества эффектов.
var glow_base: float = 0.0
