## Лестница коридоров: живая физика, прямой коридор, следующий уровень только после зелёного предыдущего.
## Проверка, в игру не входит. Читает layout.gd, room_shape.gd, tactics.gd.
## Док: docs/ENEMIES.md
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")
## Подключает layout.gd.
const Layout := preload("res://scripts/world/room/layout.gd")
## Подключает room_shape.gd.
const RoomShape := preload("res://scripts/world/room/room_shape.gd")
## Подключает room_graph.gd.
const RoomGraph := preload("res://scripts/world/room/room_graph.gd")
## Подключает room_bench.gd.
const RoomBench := preload("res://scripts/world/room/room_bench.gd")
## Подключает tactics.gd.
const TacticsScript := preload("res://scripts/world/tactics/tactics.gd")
## Подключает player.gd.
const PlayerScript := preload("res://scripts/actors/player.gd")
## Подключает pool.gd.
const PoolScript := preload("res://scripts/combat/pool.gd")
## Подключает bullet.gd.
const BulletScript := preload("res://scripts/combat/bullet.gd")
## Подключает steer.gd (ход и взгляд противника).
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")

## Служебное поле стенда проверки.
const STEP := 1.0 / 60.0
## Постоянная проверки: секунды.
const STOP_S := 0.5
## Постоянная проверки: секунды.
const WALL_S := 0.2
## Порог резкого поворота, градусы.
const TURN_DEG := 90.0

## Собранный мир.
var _world: Node3D
## Тактика стенда.
var _tactics: Node
## Герой стенда.
var _player: CharacterBody3D
## Тела противника.
var _bodies: Array = []
## След эталона.
var _trace: PackedStringArray = PackedStringArray()
## Шаг прогона.
var _phase := 0
## Прошедшее время стенда.
var _elapsed := 0.0
## Предел прогона.
var _limit := 15.0
## Служебное поле стенда проверки.
var _need_bite := false
## Служебное поле стенда проверки.
var _frac := 1.0
## Счётчик.
var _want_n := 1
## Служебное поле стенда проверки.
var _tag := &"L1"
## Время неподвижности.
var _still := 0.0
## Служебное поле стенда проверки.
var _wall := 0.0
## Повороты.
var _turns := 0
## Счётчик тел внутри укрытия.
var _inside := 0
## Кто дошёл счётчик.
var _reach_n := 0
## Служебное поле стенда проверки.
var _bite := false
## Служебное поле стенда проверки.
var _hp0 := 0
## Застревание журнал.
var _stuck_log := false
## Прошлые позиции тел.
var _last: Array = []
## Служебное поле стенда проверки.
var _yaw0: PackedFloat32Array = PackedFloat32Array()
## Время неподвижности.
var _still_one: PackedFloat32Array = PackedFloat32Array()
## Застревание признак.
var _stuck_flag: PackedByteArray = PackedByteArray()
## Служебное поле стенда проверки.
var _reached: PackedByteArray = PackedByteArray()
## Номер шага.
var _l6_i := 0
## Служебное поле стенда проверки.
var _l6_stuck := 0
## Служебное поле стенда проверки.
var _l6_inside := 0
## Повороты.
var _l6_turns := 0
## Служебное поле стенда проверки.
var _l6_maps := 0
## Выстрел стенда.
var _need_shot := false
## Выстрел стенда.
var _shot_hall := false
## Выстрел стенда помещение стенда.
var _shot_room := false
## Служебное поле стенда проверки.
var _mag0: PackedInt32Array = PackedInt32Array()
## Склад пуль стенда.
var _pool: Node


## Ускоряет время проверки.
func _init() -> void:
	Engine.time_scale = 8.0


## На старте считает кривые коридоры, дальше ждёт физику.
func _process(_delta: float) -> bool:
	if _phase != 0:
		return false
	var n1000 := _count_bent()
	print("CORRIDOR_LADDER bent_halls_1000=%d" % n1000)
	if n1000 != 0:
		push_error("есть изгиб внутри коридора")
		print("CORRIDOR_LADDER_EXIT 1")
		quit(1)
		return true
	_start_l1()
	return false


## Крутит текущий уровень лестницы.
func _physics_process(delta: float) -> bool:
	if _phase == 0:
		return false
	_tick_sim(delta)
	if not _sim_done():
		return false
	var row := _collect()
	_print_row(row)
	if not _accept(row):
		_dump_trace()
		print("CORRIDOR_LADDER_EXIT 1")
		quit(1)
		return true
	_clear()
	return _next_level()


## Сколько коридоров из тысячи кодов не прямые.
func _count_bent() -> int:
	var n := 0
	for code: int in 1000:
		var rng := RandomNumberGenerator.new()
		rng.seed = code * 17 + 3
		var built: Dictionary = Layout.make_arena(rng, 0, Config.ARENA_SIZE_SMALL, 2)
		for hall: Dictionary in built.get("corridors", []):
			if _bent(hall):
				n += 1
	return n


## Коридор не прямой: клетки не лежат на одной оси.
func _bent(hall: Dictionary) -> bool:
	var cells: Dictionary = hall.get("cells", { })
	if cells.is_empty():
		return true
	var min_x := 99
	var max_x := -99
	var min_z := 99
	var max_z := -99
	for cell: Vector2i in cells.keys():
		min_x = mini(min_x, cell.x)
		max_x = maxi(max_x, cell.x)
		min_z = mini(min_z, cell.y)
		max_z = maxi(max_z, cell.y)
	var cw := Config.CORRIDOR_WIDE_CELLS
	if StringName(hall.get("axis", &"x")) == &"x":
		if max_z - min_z + 1 != cw:
			return true
		return (max_x - min_x + 1) * cw != cells.size()
	if max_x - min_x + 1 != cw:
		return true
	return (max_z - min_z + 1) * cw != cells.size()


## Готовит уровень L1: прямой коридор, нужен укус.
func _start_l1() -> void:
	_tag = &"L1"
	_limit = 13.0
	_need_bite = true
	_need_shot = false
	_frac = 1.0
	_want_n = 1
	_boot(_pair(false), [&"runner"], 1)
	_arm_sim()
	_phase = 1


## Переходит к следующему уровню после зелёного предыдущего.
func _next_level() -> bool:
	if _phase == 1:
		_tag = &"L1b"
		_limit = 18.0
		_need_bite = false
		_need_shot = true
		_frac = 1.0
		_want_n = 1
		_boot(_pair(false), [&"shooter"], 1)
		_arm_sim()
		_phase = 10
		return false
	if _phase == 10:
		_tag = &"L2"
		_limit = 25.0
		_need_bite = false
		_need_shot = false
		_frac = 1.0
		_want_n = 3
		_boot(_pair(false), [&"runner"], 3)
		_arm_sim()
		_phase = 2
		return false
	if _phase == 2:
		_tag = &"L3"
		_limit = 20.0
		_need_bite = true
		_frac = 1.0
		_want_n = 3
		_boot(_pair(false), [&"swarm"], 3)
		_arm_sim()
		_phase = 3
		return false
	if _phase == 3:
		_tag = &"L4"
		_limit = 40.0
		_need_bite = false
		_frac = 0.8
		_want_n = 8
		_boot(_pair(false), [&"runner", &"swarm", &"charger"], 8)
		_arm_sim()
		_phase = 4
		return false
	if _phase == 4:
		_tag = &"L5"
		_limit = 40.0
		_need_bite = false
		_frac = 0.8
		_want_n = 8
		_boot(_pair(true), [&"runner", &"swarm", &"charger"], 8)
		_arm_sim()
		_phase = 5
		return false
	if _phase == 5:
		_phase = 6
		_l6_i = 0
		_l6_stuck = 0
		_l6_inside = 0
		_l6_turns = 0
		_l6_maps = 0
		return _boot_l6()
	if _phase == 6:
		return _boot_l6()
	print("CORRIDOR_LADDER bad=0")
	print("CORRIDOR_LADDER_EXIT 0")
	quit(0)
	return true


## Ищет карты для уровня L6.
func _boot_l6() -> bool:
	while _l6_maps < 20 and _l6_i < 800:
		var biome := _l6_i % 3
		var code := _l6_i / 3
		_l6_i += 1
		var rng := RandomNumberGenerator.new()
		rng.seed = code * 17 + biome * 1009 + 11
		var built: Dictionary = Layout.make_arena(rng, biome, Config.ARENA_SIZE_SMALL, 2)
		var rooms: Array = built.get("rooms", [])
		var halls: Array = built.get("corridors", [])
		if rooms.size() < 2 or halls.is_empty():
			continue
		var hall: Dictionary = halls[0]
		var ia := clampi(int(hall.get("a", 0)), 0, rooms.size() - 1)
		var ib := clampi(int(hall.get("b", 1)), 0, rooms.size() - 1)
		var a := _open(built, rooms[ia])
		var b := _open(built, rooms[ib])
		_tag = &"L6"
		_limit = 22.0
		_need_bite = false
		_frac = 1.0
		_want_n = 1
		_boot_built(built, [&"runner"], 1, a, b)
		_arm_sim()
		_l6_maps += 1
		return false
	print(
		"CORRIDOR_LADDER L6 maps=%d stuck=%d inside=%d turns=%d"
		% [_l6_maps, _l6_stuck, _l6_inside, _l6_turns]
	)
	if _l6_maps < 20:
		push_error("L6 мало карт")
		print("CORRIDOR_LADDER_EXIT 1")
		quit(1)
		return true
	if _l6_stuck > 0 or _l6_inside > 0 or _l6_turns > 0:
		push_error("L6 застрявшие / укрытие / разворот")
		print("CORRIDOR_LADDER_EXIT 1")
		quit(1)
		return true
	print("CORRIDOR_LADDER bad=0")
	print("CORRIDOR_LADDER_EXIT 0")
	quit(0)
	return true


## Обнуляет таймеры текущего прогона.
func _arm_sim() -> void:
	_elapsed = 0.0
	_still = 0.0
	_wall = 0.0
	_turns = 0
	_inside = 0
	_reach_n = 0
	_bite = false
	_stuck_log = false
	_trace.clear()
	_last.clear()
	_yaw0.resize(_bodies.size())
	_still_one.resize(_bodies.size())
	_stuck_flag.resize(_bodies.size())
	_reached.resize(_bodies.size())
	for i: int in _bodies.size():
		_last.append((_bodies[i] as Node3D).global_position)
		_yaw0[i] = 0.0
		_still_one[i] = 0.0
		_stuck_flag[i] = 0
		_reached[i] = 0
	_hp0 = int(_player.hp) if _player != null else 0
	_shot_hall = false
	_shot_room = false
	_mag0.resize(_bodies.size())
	for i: int in _bodies.size():
		var body: Object = _bodies[i]
		_mag0[i] = int(body.get(&"mag")) if "mag" in body else 0


## Шагает тактику и тела, копит простой и касание стены.
func _tick_sim(delta: float) -> void:
	if _tactics != null:
		_tactics.call(&"_tick_nav", delta)
		if Engine.get_physics_frames() % 4 == 0:
			_tactics.call(&"step")
	for i: int in _bodies.size():
		var body: CharacterBody3D = _bodies[i]
		if body == null or not is_instance_valid(body):
			continue
		_drive(body, delta)
		var here := body.global_position
		var moved: Vector3 = here - _last[i]
		moved.y = 0.0
		var speed := moved.length() / maxf(delta, 0.0001)
		var yaw := atan2(body.velocity.x, body.velocity.z)
		if speed < 0.2:
			_still += delta
			_still_one[i] += delta
			if _still_one[i] >= 2.0 and _reached[i] == 0:
				_stuck_flag[i] = 1
				if not _stuck_log:
					_stuck_log = true
					_trace_body(body, _elapsed)
		else:
			_still_one[i] = 0.0
			_stuck_flag[i] = 0
			if speed < 0.35 and absf(angle_difference(yaw, _yaw0[i])) > deg_to_rad(TURN_DEG):
				_turns += 1
		_yaw0[i] = yaw
		if body.get_slide_collision_count() > 0:
			_wall += delta
		if _in_cover(here):
			_inside += 1
		if _reached[i] == 0 and here.distance_to(_player.global_position) <= Config.ENGAGE_DIST:
			_reached[i] = 1
			_reach_n += 1
		if _stuck_log and _elapsed < 3.2:
			_trace_body(body, _elapsed)
		if _need_shot:
			var hall := Steer.in_corridor(body)
			var mag := int(body.get(&"mag")) if "mag" in body else _mag0[i]
			var lining := float(body.get(&"line")) if "line" in body else 0.0
			if hall and (mag < _mag0[i] or lining > 0.0):
				_shot_hall = true
			if (not hall) and (mag < _mag0[i] or lining > 0.0):
				_shot_room = true
			if (not hall) and here.x >= 24.0 and _reached[i] == 0:
				_reached[i] = 1
				_reach_n += 1
		_last[i] = here
	if _player != null and int(_player.hp) < _hp0:
		_bite = true
		if _need_shot:
			_shot_room = true
	_elapsed += delta


## Прогон кончился по времени или по нужному удару.
func _sim_done() -> bool:
	if _elapsed >= _limit:
		return true
	if _need_shot:
		return _shot_room and not _shot_hall
	if _reach_n >= _bodies.size() and (not _need_bite or _bite):
		return true
	return false


## Считает дошедших, застрявших и тела внутри стен.
func _collect() -> Dictionary:
	var stuck := 0
	for i: int in _stuck_flag.size():
		if _stuck_flag[i] != 0 and _reached[i] == 0:
			stuck += 1
	var ok := _reach_n >= int(ceil(float(_want_n) * _frac)) and (not _need_bite or _bite)
	if _tag == &"L1":
		ok = _reach_n >= _bodies.size() and _still <= STOP_S and _turns == 0 and _wall <= WALL_S
	return {
		"t": _elapsed,
		"still": _still,
		"wall": _wall,
		"turns": _turns,
		"stuck": stuck,
		"inside": _inside,
		"reach_n": _reach_n,
		"ok": ok,
	}


## Печатает строку итога уровня.
func _print_row(row: Dictionary) -> void:
	print(
		"CORRIDOR_LADDER %s reached=%d/%d t=%.2f stuck=%d inside=%d turns=%d still=%.2f wall_s=%.2f hall_shot=%s room_shot=%s bite=%s"
		% [
			String(_tag),
			int(row["reach_n"]),
			_want_n,
			float(row["t"]),
			int(row["stuck"]),
			int(row["inside"]),
			int(row["turns"]),
			float(row["still"]),
			float(row["wall"]),
			str(_shot_hall),
			str(_shot_room),
			str(_bite),
		]
	)


## Сверяет пороги уровня. Ложь — лестница останавливается.
func _accept(row: Dictionary) -> bool:
	if _phase == 6:
		_l6_stuck += int(row["stuck"])
		_l6_inside += int(row["inside"])
		_l6_turns += int(row["turns"])
		if int(row["stuck"]) > 0:
			push_error("L6 застревание")
			return false
		if int(row["inside"]) > 0:
			push_error("L6 тело в укрытии")
			return false
		if int(row["turns"]) > 0:
			push_error("L6 разворот на месте")
			return false
		if int(row["reach_n"]) < 1:
			for body: Variant in _bodies:
				if body is CharacterBody3D:
					_trace_body(body as CharacterBody3D, _elapsed)
			push_error("L6 не дошёл A→B")
			return false
		return true
	if _tag == &"L1":
		if int(row["reach_n"]) < 1:
			push_error("L1 не дошёл")
			return false
		if not _bite:
			push_error("L1 не ударил")
			return false
		if float(row["still"]) > STOP_S:
			push_error("L1 остановка")
			return false
		if int(row["turns"]) > 0:
			push_error("L1 разворот")
			return false
		if float(row["wall"]) > WALL_S:
			push_error("L1 касание стен")
			return false
		return true
	if _tag == &"L1b":
		if _shot_hall:
			push_error("L1b выстрел в коридоре")
			return false
		if not _shot_room:
			for body: Variant in _bodies:
				if body is CharacterBody3D:
					_trace_body(body as CharacterBody3D, _elapsed)
			push_error("L1b нет выстрела в комнате")
			return false
		if int(row["stuck"]) > 0:
			push_error("L1b застревание")
			return false
		return true
	if int(row["reach_n"]) < int(ceil(float(_want_n) * _frac)):
		push_error("%s не дошли" % String(_tag))
		return false
	if int(row["stuck"]) > 0:
		push_error("%s застревание" % String(_tag))
		return false
	if _need_bite and not _bite:
		push_error("%s не укусили" % String(_tag))
		return false
	return true


## Собирает две комнаты и коридор, прямой или с углом.
func _pair(corner: bool) -> Dictionary:
	var a := { "id": 0, "x": 0, "z": 0, "w": 8, "h": 8, "kind": &"large", "shape": &"rect" }
	var b := { "id": 1, "x": 12, "z": 0, "w": 8, "h": 8, "kind": &"small", "shape": &"rect" }
	var cells: Dictionary = { }
	for x: int in range(8, 12):
		for t: int in 2:
			cells[Vector2i(x, 3 + t)] = true
	var halls: Array = [
		{
			"a": 0,
			"b": 1,
			"tech": false,
			"axis": &"x",
			"cells": cells,
			"clear_m": Config.CORRIDOR_CLEAR_M,
			"inset_m": 0.0,
			"outset": false,
		}
	]
	if corner:
		var c := { "id": 2, "x": 12, "z": 12, "w": 8, "h": 8, "kind": &"small", "shape": &"rect" }
		var cells2: Dictionary = { }
		for z: int in range(8, 12):
			for t: int in 2:
				cells2[Vector2i(15 + t, z)] = true
		halls.append(
			{
				"a": 1,
				"b": 2,
				"tech": false,
				"axis": &"z",
				"cells": cells2,
				"clear_m": Config.CORRIDOR_CLEAR_M,
				"inset_m": 0.0,
				"outset": false,
			}
		)
		var built := { "rooms": [a, b, c], "corridors": halls, "cores": { }, "blocked": { } }
		_paint(built)
		built["corridor_walls"] = RoomGraph.corridor_walls(built)
		_zones(built)
		return built
	var built2 := { "rooms": [a, b], "corridors": halls, "cores": { }, "blocked": { } }
	_paint(built2)
	built2["corridor_walls"] = RoomGraph.corridor_walls(built2)
	_zones(built2)
	return built2


## Красит маску пола по комнатам и коридорам.
func _paint(built: Dictionary) -> void:
	var mask: Dictionary = { }
	for room: Dictionary in built.get("rooms", []):
		for z: int in range(int(room["z"]), int(room["z"]) + int(room["h"])):
			for x: int in range(int(room["x"]), int(room["x"]) + int(room["w"])):
				mask[Vector2i(x, z)] = true
	for hall: Dictionary in built.get("corridors", []):
		for cell: Vector2i in (hall.get("cells", { }) as Dictionary).keys():
			mask[cell] = true
	built["mask"] = mask
	var min_x := 99
	var max_x := -99
	var min_z := 99
	var max_z := -99
	for cell: Vector2i in mask.keys():
		min_x = mini(min_x, cell.x)
		max_x = maxi(max_x, cell.x)
		min_z = mini(min_z, cell.y)
		max_z = maxi(max_z, cell.y)
	built["span"] = maxi(maxi(absi(min_x), absi(max_x)), maxi(absi(min_z), absi(max_z))) + 2
	built["radius"] = int(built["span"])


## Пишет zone_of по комнатам.
func _zones(built: Dictionary) -> void:
	var zone_of: Dictionary = { }
	var rooms: Array = built.get("rooms", [])
	for i: int in rooms.size():
		var room: Dictionary = rooms[i]
		for z: int in range(int(room["z"]), int(room["z"]) + int(room["h"])):
			for x: int in range(int(room["x"]), int(room["x"]) + int(room["w"])):
				zone_of[Vector2i(x, z)] = i
	built["zone_of"] = zone_of


## Ставит героя и тела на готовую карту.
func _boot(built: Dictionary, kinds: Array, n: int) -> void:
	var rooms: Array = built.get("rooms", [])
	var spawn := _open(built, rooms[0])
	var dest := _open(built, rooms[rooms.size() - 1])
	_boot_built(built, kinds, n, spawn, dest)


## Собирает мир проверки по готовой сетке.
func _boot_built(
	built: Dictionary, kinds: Array, n: int, spawn: Vector2i, dest: Vector2i
) -> void:
	_trace.clear()
	_world = Node3D.new()
	root.add_child(_world)
	current_scene = _world
	RoomBench.stamp(_world, built, false)
	_tactics = Node.new()
	_tactics.set_script(TacticsScript)
	_world.add_child(_tactics)
	_tactics.set_process(true)
	var span := maxi(14, int(built.get("span", 14)))
	_tactics.call(
		&"bind",
		{
			"radius": span,
			"span": span,
			"mask": built.get("mask", { }),
			"cores": built.get("cores", { }),
			"corridor_walls": built.get("corridor_walls", []),
			"zone_of": built.get("zone_of", { }),
			"corridors": built.get("corridors", []),
			"rooms": built.get("rooms", []),
		}
	)
	_player = CharacterBody3D.new()
	_player.set_script(PlayerScript)
	_player.add_to_group(&"player")
	_world.add_child(_player)
	_player.set_physics_process(false)
	_player.set_process(false)
	var weapon := _player.get_node_or_null("Weapon")
	if weapon != null:
		weapon.set_physics_process(false)
		weapon.set_process(false)
	_player.hp = 900
	_player.global_position = RoomShape.world_cell(dest, 0.9)
	_tactics.call(&"set_player", _player)
	_pool = Node.new()
	_pool.set_script(PoolScript)
	_world.add_child(_pool)
	_pool.call(&"setup", 24, _make_bullet.bind(_pool))
	_tactics.call(&"_tick_nav", 1.0)
	if _tactics.has_method(&"warm_nav"):
		_tactics.call(&"warm_nav")
	_bodies.clear()
	for i: int in n:
		var kind: StringName = kinds[i % kinds.size()]
		var at := RoomShape.world_cell(spawn, 0.9)
		at.x += float(i % 3) * 0.4
		at.z += float(i / 3) * 0.4
		_bodies.append(_spawn(kind, at))
	_tactics.call(&"step")


## Зовёт кадр физики тела.
func _drive(body: CharacterBody3D, delta: float) -> void:
	if body.has_method(&"_physics_process"):
		body._physics_process(delta)


## Создаёт тело вида по карточке catalog.gd и ставит его в мир проверки.
func _spawn(kind: StringName, at: Vector3) -> CharacterBody3D:
	var row: Dictionary = Catalog.enemies()[kind]
	var body := CharacterBody3D.new()
	body.set_script(row["script"])
	body.set(&"kind", kind)
	body.set(&"hp", int(row["hp"]))
	body.set(&"speed", float(row["speed"]))
	body.set(&"color", row["color"])
	if row.has("behavior"):
		body.set(&"behavior", row["behavior"])
	if row.has("hunt_speed"):
		body.set(&"hunt_speed", float(row["hunt_speed"]))
	if row.has("melee_damage"):
		body.set(&"melee_damage", int(row["melee_damage"]))
		body.set(&"melee_range", float(row["melee_range"]))
		body.set(&"melee_cooldown", float(row["melee_cooldown"]))
	if row.has("fire_interval"):
		body.set(&"fire_range", float(row["fire_range"]))
		body.set(&"fire_interval", float(row["fire_interval"]))
		body.set(&"hunt_interval", float(row["hunt_interval"]))
		body.set(&"shot_damage", int(row["shot_damage"]))
		body.set(&"retarget_interval", float(row["retarget_interval"]))
		body.set(&"bullet_pool", _pool)
	body.position = at
	_world.add_child(body)
	body.set_physics_process(false)
	return body


## Фабрика тела пули для склада проверки.
func _make_bullet(pool: Node) -> Node:
	var bullet := CharacterBody3D.new()
	bullet.set_script(BulletScript)
	bullet.set(&"pool", pool)
	pool.add_child(bullet)
	return bullet


## Клетка ближе к центру комнаты внутри маски.
func _open(built: Dictionary, room: Dictionary) -> Vector2i:
	var mask: Dictionary = built.get("mask", { })
	var cx := int(room["x"]) + int(room["w"]) / 2
	var cz := int(room["z"]) + int(room["h"]) / 2
	var mid := Vector2i(cx, cz)
	if mask.has(mid):
		return mid
	return Vector2i(int(room["x"]) + 1, int(room["z"]) + 1)


## Точка внутри ящика группы covers.
func _in_cover(at: Vector3) -> bool:
	if _world == null:
		return false
	for node: Node in _world.get_tree().get_nodes_in_group(&"covers"):
		if node is Node3D and at.distance_to((node as Node3D).global_position) < 0.32:
			return true
	return false


## Пишет короткий след застрявшего тела.
func _trace_body(body: CharacterBody3D, t: float) -> void:
	if _trace.size() > 80:
		return
	_trace.append(
		"t=%.2f pos=(%.2f,%.2f) v=(%.2f,%.2f) hall=%s"
		% [
			t,
			body.global_position.x,
			body.global_position.z,
			body.velocity.x,
			body.velocity.z,
			str(Steer.in_corridor(body)),
		]
	)


## Печатает след застревания.
func _dump_trace() -> void:
	for line: String in _trace:
		print("CORRIDOR_STUCK %s" % line)


## Удаляет узлы, созданные этой проверкой.
func _clear() -> void:
	if _world != null and is_instance_valid(_world):
		_world.free()
	_world = null
	_tactics = null
	_player = null
	_bodies.clear()
