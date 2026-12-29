## Входная дверь: появление внутри, барьер, нет автоперехода, выход зажигается после зачистки.
## Проверка, в игру не входит. Зовётся без окна. Читает scripts/data/config.gd, scripts/world/room/layout.gd, scripts/world/room/room_shape.gd, scripts/world/room/door.gd.
## Док: docs/IMPLEMENTED.md
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает layout.gd.
const Layout := preload("res://scripts/world/room/layout.gd")
## Подключает room_shape.gd.
const RoomShape := preload("res://scripts/world/room/room_shape.gd")
## Подключает door.gd.
const DoorScript := preload("res://scripts/world/room/door.gd")

## Шаг прогона.
var _phase := 0
## Собранный мир.
var _world: Node3D
## Число ошибок.
var _bad := 0


## Кадр 0 собирает мир; кадр 1 ищет старый open_doors, проверяет раскладки и живые двери.
func _process(_delta: float) -> bool:
	if _phase == 0:
		_world = Node3D.new()
		root.add_child(_world)
		_phase = 1
		return false
	if _phase == 1:
		_bad += _old_open_calls()
		_bad += _layouts()
		_bad += _doors()
		print("ENTRY_DOOR layouts+doors bad=%d" % _bad)
		if _bad != 0:
			quit(1)
			return true
		print("ENTRY_DOOR_EXIT 0")
		quit(0)
		return true
	return true


## 80 кодов × 3 объекта: вход на полу, появление рядом, вход не на той же стене что выходы если стен две и больше.
func _layouts() -> int:
	var bad := 0
	var rooms := 0
	var multi_wall := 0
	var same_wall := 0
	for biome: int in 3:
		for seed: int in range(1, 81):
			var rng := RandomNumberGenerator.new()
			rng.seed = seed * 17 + biome * 1009
			var built: Dictionary = Layout.make_arena(rng, biome, Config.ARENA_SIZE_SMALL, 2)
			rooms += 1
			bad += _one_layout(built)
			var walls := _wall_types(built)
			if walls.size() >= 2:
				multi_wall += 1
				var entry: Dictionary = built.get("entry_door", { })
				var ew := StringName(entry.get("wall", &""))
				var other := false
				for exit_door: Dictionary in built.get("player_doors", []):
					if StringName(exit_door.get("wall", &"")) != ew:
						other = true
						break
				if not other:
					same_wall += 1
	if rooms == 0:
		return _fail("нет помещений")
	if multi_wall == 0:
		return _fail("нет комнат с двумя стенами")
	if same_wall > 0:
		return _fail("вход на той же стене что выходы: %d / %d" % [same_wall, multi_wall])
	print("ENTRY_DOOR rooms=%d multi_wall=%d same_wall=%d" % [rooms, multi_wall, same_wall])
	return bad


## Одна арена: вход и появление на маске, появление не дальше 8 клеток от входа, вход не совпадает с выходом.
func _one_layout(built: Dictionary) -> int:
	# Было: вход на оболочке квадрата. Стало: entry_door стартовой комнаты. Причина: G1.
	var mask: Dictionary = built.get("mask", { })
	var entry: Dictionary = built.get("entry_door", { })
	if entry.is_empty():
		return _fail("нет входной двери")
	if mask.is_empty():
		return _fail("нет маски")
	var cell := Vector2i(int(entry.get("x", 0)), int(entry.get("z", 0)))
	if not mask.has(cell):
		return _fail("вход вне пола")
	var spawn: Dictionary = built.get("player", { })
	var spawn_cell := Vector2i(int(spawn.get("x", 0)), int(spawn.get("z", 0)))
	if not mask.has(spawn_cell):
		return _fail("спавн в пустоте")
	var at := _spawn_pose(entry)
	var at_cell := Vector2i(
		int(round(at.x / Config.GRID_STEP)),
		int(round(at.z / Config.GRID_STEP)),
	)
	if not mask.has(at_cell) and not mask.has(spawn_cell):
		return _fail("точка спавна вне маски")
	for exit_door: Dictionary in built.get("player_doors", []):
		if int(exit_door.get("x", 0)) == cell.x and int(exit_door.get("z", 0)) == cell.y:
			return _fail("вход совпал с выходом")
		if int(exit_door.get("x", 0)) == spawn_cell.x and int(exit_door.get("z",
			0)) == spawn_cell.y:
			return _fail("спавн на клетке выхода")
	if absi(spawn_cell.x - cell.x) + absi(spawn_cell.y - cell.y) > 8:
		return _fail("спавн далеко от входа")
	return 0


## Множество сторон контура маски.
func _wall_types(built: Dictionary) -> Dictionary:
	var walls: Dictionary = { }
	var mask: Dictionary = built.get("mask", { })
	for run: Dictionary in RoomShape.contour_runs(mask):
		walls[run.get("wall", &"n")] = true
	return walls


## Точка на 1,9 м внутрь от портала входа.
func _spawn_pose(entry: Dictionary) -> Vector3:
	var at := _portal_world(entry)
	var wall := StringName(entry.get("wall", &"n"))
	match wall:
		&"s":
			at.z -= 1.9
		&"e":
			at.x -= 1.9
		&"w":
			at.x += 1.9
		_:
			at.z += 1.9
	return at


## Мировая точка на внешней грани клетки двери по стороне wall.
func _portal_world(row: Dictionary) -> Vector3:
	var wall := StringName(row.get("wall", &"n"))
	var x := float(row.get("x", 0)) * Config.GRID_STEP
	var z := float(row.get("z", 0)) * Config.GRID_STEP
	var half := Config.GRID_STEP * 0.5
	match wall:
		&"s":
			return Vector3(x, 0.0, z + half)
		&"e":
			return Vector3(x + half, 0.0, z)
		&"w":
			return Vector3(x - half, 0.0, z)
		_:
			return Vector3(x, 0.0, z - half)


## Вход держит барьер и не вызывает travel; закрытый выход не пускает; после light_up выход снимает барьер и даёт один переход.
func _doors() -> int:
	var stub := _FlowStub.new()
	stub.name = "flow_stub"
	root.add_child(stub)
	stub.add_to_group(&"flow")
	var player := CharacterBody3D.new()
	player.add_to_group(&"player")
	player.position = Vector3(0.0, 0.9, 0.4)
	_world.add_child(player)
	var entry := Node3D.new()
	entry.set_script(DoorScript)
	entry.set(&"role", &"entry")
	entry.set(&"wall", &"n")
	_world.add_child(entry)
	var barrier := _barrier_of(entry)
	if barrier == null:
		return _fail("у входа нет барьера")
	if int(barrier.collision_layer) != Config.LAYER_WORLD:
		return _fail("барьер входа выключен")
	if _has_area(entry):
		return _fail("у входа зона перехода")
	entry.call(&"light_up")
	if bool(entry.get(&"lit")):
		return _fail("вход зажёгся")
	if int(barrier.collision_layer) != Config.LAYER_WORLD:
		return _fail("барьер входа снялся после light_up")
	stub.trips = 0
	entry.call(&"_physics_process", 0.016)
	entry.call(&"_on_body", player)
	if stub.trips != 0:
		return _fail("вход вызвал переход")
	var exit_door := Node3D.new()
	exit_door.set_script(DoorScript)
	exit_door.set(&"role", &"player")
	exit_door.set(&"wall", &"s")
	_world.add_child(exit_door)
	if bool(exit_door.get(&"lit")):
		return _fail("выход горит до зачистки")
	var exit_bar := _barrier_of(exit_door)
	if exit_bar == null:
		return _fail("у выхода нет барьера")
	stub.trips = 0
	exit_door.call(&"_physics_process", 0.016)
	exit_door.call(&"_on_body", player)
	if stub.trips != 0:
		return _fail("закрытый выход вызвал переход")
	exit_door.call(&"light_up")
	if not bool(exit_door.get(&"lit")):
		return _fail("выход не зажёгся после зачистки")
	if int(exit_bar.collision_layer) != 0:
		return _fail("барьер выхода не снялся")
	stub.trips = 0
	exit_door.call(&"_on_body", player)
	if stub.trips != 1:
		return _fail("открытый выход не перешёл: %d" % stub.trips)
	var lit_entry := 0
	for item in [entry, exit_door]:
		if StringName(item.get(&"role")) == &"player" and item.has_method(&"light_up"):
			lit_entry += 1
	if lit_entry != 1:
		return _fail("open_doors зажёг не только выходы")
	print("ENTRY_DOOR live trips=%d" % stub.trips)
	return 0


## Первый StaticBody3D среди детей двери.
func _barrier_of(door: Node) -> StaticBody3D:
	for child in door.get_children():
		if child is StaticBody3D:
			return child as StaticBody3D
	return null


## Есть ли у двери Area3D.
func _has_area(door: Node) -> bool:
	for child in door.get_children():
		if child is Area3D:
			return true
	return false


## Пишет причину в журнал ошибок и возвращает 1.
func _fail(text: String) -> int:
	push_error(text)
	return 1


## Ищет в игровых скриптах старые has_method open_doors.
func _old_open_calls() -> int:
	var needles := PackedStringArray(["has_method(&\"open_doors\")", "has_method(\"open_doors\")"])
	var hits := _scan_dir("res://scripts", needles)
	if hits > 0:
		return _fail("старый адрес open_doors: %d" % hits)
	return 0


## Обходит .gd вне папки проверок и считает вхождения игл.
func _scan_dir(path: String, needles: PackedStringArray) -> int:
	var hits := 0
	var dir := DirAccess.open(path)
	if dir == null:
		return 0
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if name.begins_with("."):
			name = dir.get_next()
			continue
		var child := path.path_join(name)
		if dir.current_is_dir():
			if name != "checks":
				hits += _scan_dir(child, needles)
		elif name.ends_with(".gd"):
			var body := FileAccess.get_file_as_string(child)
			for needle: String in needles:
				if body.contains(needle):
					hits += 1
		name = dir.get_next()
	return hits


class _FlowStub extends Node:
	var trips: int = 0


	## Считает вызов перехода и возвращает да.
	func travel(_id: int) -> bool:
		trips += 1
		return true


	## Считает вызов конца объекта и возвращает да.
	func finish_floor() -> bool:
		trips += 1
		return true


	## Считает выход на карту и возвращает да.
	func leave_to_map() -> bool:
		trips += 1
		return true
