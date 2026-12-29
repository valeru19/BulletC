## Отладочные клавиши: карта арены, превью раскладки, размер окна, стресс-пачка.
## Не узел: поле main.debug (отладка). Тик зовёт main, своего _process нет.
## Док: docs/IMPLEMENTED.md
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает layout.gd.
const Layout := preload("res://scripts/world/room/layout.gd")
## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")

## Главная сцена, на неё вешается слой подписи.
var host: Node3D
## Подпись отладки в углу экрана.
var overlay: Label
## Индекс текущего тестового размера окна.
var window_slot: int = 0
## Индекс текущей ступени стресс-пачки.
var stress_slot: int = 0
## Сколько тел стресс-пачки ещё не выпущено.
var stress_left: int = 0
## Виды, которые чередует стресс-пачка F7.
var stress_kinds: Array[StringName] = [
	&"runner",
	&"shooter",
	&"swarm",
	&"charger",
	&"heavy",
	&"shield",
	&"grenadier",
	&"sniper",
]


## Запоминает главную сцену.
func setup(p_host: Node3D) -> void:
	host = p_host


## Каждый кадр дожимает очередь стресс-пачки.
func tick(_delta: float) -> void:
	drain_stress()


## Обрабатывает F3, F4, F6 и F7 только в отладочной сборке.
func handle_key(key: InputEventKey) -> void:
	if not OS.is_debug_build() or host == null:
		return
	if not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_F3:
			if overlay == null:
				return
			overlay.visible = not overlay.visible
			overlay.text = debug_text()
		KEY_F4:
			var bag := SceneContext.current
			if bag != null:
				bag.preview_salt += 1
			preview_arena()
		KEY_F6:
			cycle_window()
		KEY_F7:
			start_stress()


## Обновляет текст карты, если подпись сейчас видна.
func refresh_if_visible() -> void:
	if overlay != null and overlay.visible:
		overlay.text = debug_text()


## Создаёт слой и скрытую подпись отладки.
func build_layer() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 25
	host.add_child(layer)
	overlay = Label.new()
	overlay.position = Vector2(12, 12)
	overlay.add_theme_color_override(&"font_color", Config.UI_NEON)
	overlay.visible = false
	layer.add_child(overlay)


## Переключает окно на следующий тестовый размер. Без окна ничего не делает.
func cycle_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var sizes := Config.ui_test_sizes()
	if sizes.is_empty():
		return
	window_slot = (window_slot + 1) % sizes.size()
	var next := sizes[window_slot]
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(next)


## Собирает новую раскладку арены на карте или после зачистки и показывает сетку.
func preview_arena() -> void:
	var flow := host.get_tree().get_first_node_in_group(&"flow")
	var bag := SceneContext.current
	var layout: Dictionary = { } if bag == null else bag.layout
	if flow == null or layout.is_empty():
		return
	var state := int(flow.get("state"))
	if state != int(flow.State.CLEARED) and state != int(flow.State.MAP):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = bag.arena_seed + bag.preview_salt
	var exits := (layout.get("doors", []) as Array).size()
	bag.layout = Layout.make_arena(
		rng,
		int(layout.get("biome", 0)),
		int(layout.get("radius", Config.ARENA_SIZE_SMALL)),
		maxi(1, exits),
		StringName(layout.get("room_type", Layout.ROOM_COMBAT)),
	)
	var run = bag.room_run
	if run != null:
		run.apply_layout(bag.layout)
	if state == int(flow.State.CLEARED):
		var portals = null if SceneContext.current == null else SceneContext.current.portals
		if portals != null:
			portals.open_doors()
	if overlay != null:
		overlay.visible = true
		overlay.text = debug_text()


## Ставит в очередь следующую ступень стресс-пачки вокруг героя.
func start_stress() -> void:
	var hero: Node3D = null if SceneContext.current == null else SceneContext.current.player as Node3D
	if not OS.is_debug_build() or not host.is_running() or hero == null:
		return
	var sizes: Array[int] = Config.STRESS_PACK
	stress_slot = (stress_slot + 1) % sizes.size()
	stress_left = int(sizes[stress_slot])
	if overlay != null:
		overlay.visible = true
		overlay.text = "F7 стресс %d (очередь %d)" % [stress_left, stress_left]


## Выпускает несколько тел стресс-пачки за кадр через debug_force_spawn.
func drain_stress() -> void:
	if not OS.is_debug_build() or not host.is_running():
		stress_left = 0
		return
	var hero: Node3D = null if SceneContext.current == null else SceneContext.current.player as Node3D
	if stress_left <= 0 or hero == null:
		return
	var waves := host.get_tree().get_first_node_in_group(&"waves")
	if waves == null or not waves.has_method(&"debug_force_spawn"):
		stress_left = 0
		return
	var burst := mini(4, stress_left)
	for index: int in burst:
		var kind: StringName = stress_kinds[(stress_left + index) % stress_kinds.size()]
		var yaw := TAU * float(stress_left) / 12.0
		var at: Vector3 = hero.global_position + Vector3(
			cos(yaw) * 10.0,
			0.0,
			sin(yaw) * 10.0,
		)
		waves.call(&"debug_force_spawn", String(kind), at)
		stress_left -= 1
	if overlay != null:
		overlay.visible = true
		overlay.text = "F7 живых ~%d, очередь %d" % [
			host.get_tree().get_nodes_in_group(&"enemies").size(),
			stress_left,
		]


## Текстовая сетка арены: игрок, появление, двери, укрытия.
func debug_text() -> String:
	var bag := SceneContext.current
	var layout: Dictionary = { } if bag == null else bag.layout
	if layout.is_empty():
		return "Арена ещё не собрана"
	var radius := int(layout.get("radius", 6))
	var blocked: Dictionary = { }
	for cover: Dictionary in layout.get("covers", []):
		blocked[Vector2i(int(cover["x"]), int(cover["z"]))] = str(cover["kind"]).substr(0, 1)
	var spawns: Dictionary = { }
	for spawn: Dictionary in layout.get("spawns", []):
		spawns[Vector2i(int(spawn["x"]), int(spawn["z"]))] = true
	var doors: Dictionary = { }
	for door: Dictionary in layout.get("doors", []):
		doors[Vector2i(int(door["x"]), int(door["z"]))] = true
	var player_cell: Dictionary = layout.get("player", { })
	var start := Vector2i(int(player_cell.get("x", 0)), int(player_cell.get("z", 0)))
	var lines: PackedStringArray = PackedStringArray()
	var tries := int(layout.get("attempts", 1))
	lines.append("Код арены %d, попытка %d" % [bag.arena_seed + bag.preview_salt, tries])
	var template_names: PackedStringArray = layout.get("names", PackedStringArray())
	lines.append("Шаблоны: %s" % ", ".join(template_names))
	for z: int in range(radius, -radius - 1, -1):
		var row := ""
		for x: int in range(-radius, radius + 1):
			var cell := Vector2i(x, z)
			if cell == start:
				row += "И"
			elif spawns.has(cell):
				row += "В"
			elif doors.has(cell):
				row += "Д"
			elif blocked.has(cell):
				row += String(blocked[cell])
			elif x == 0 or x == 1:
				row += "+"
			else:
				row += "."
		lines.append(row)
	return "\n".join(lines)
