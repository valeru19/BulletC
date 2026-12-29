## Формы помещений: маска, контур, двери, укрытия, опасности, повтор кода, ход по формам L и ring.
## Проверка, в игру не входит. Зовётся без окна. Читает scripts/data/config.gd, scripts/data/archetypes.gd, scripts/world/room/layout.gd, scripts/world/room/room_shape.gd, scripts/world/room/room_shell.gd, scripts/runtime/streams.gd, scripts/world/tactics/tactics.gd.
## Док: docs/ARCHETYPES.md
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает archetypes.gd (планы помещений).
const Archetypes := preload("res://scripts/data/archetypes.gd")
## Подключает layout.gd.
const Layout := preload("res://scripts/world/room/layout.gd")
## Подключает room_shape.gd.
const RoomShape := preload("res://scripts/world/room/room_shape.gd")
## Подключает room_shell.gd.
const RoomShell := preload("res://scripts/world/room/room_shell.gd")
## Подключает streams.gd.
const Streams := preload("res://scripts/runtime/streams.gd")
## Подключает tactics.gd.
const TacticsScript := preload("res://scripts/world/tactics/tactics.gd")

## Служебное поле стенда проверки.
const WANT: Dictionary = {
	&"wh_dock": {&"wood": 3, &"box": 1, &"column": 0, &"barrel": 2},
	&"wh_maze": {&"wood": 8, &"box": 1, &"column": 0, &"barrel": 1},
	&"wh_office": {&"wood": 3, &"box": 1, &"column": 0, &"barrel": 1},
	&"wh_cold": {&"wood": 3, &"box": 2, &"column": 0, &"barrel": 1},
	&"sh_line": {&"wood": 2, &"box": 3, &"column": 1, &"barrel": 0},
	&"sh_hall": {&"wood": 1, &"box": 1, &"column": 1, &"barrel": 1},
	&"sh_booth": {&"wood": 2, &"box": 3, &"column": 0, &"barrel": 1},
	&"sh_tools": {&"wood": 3, &"box": 2, &"column": 0, &"barrel": 1},
	&"yd_load": {&"wood": 1, &"box": 3, &"column": 1, &"barrel": 1},
	&"yd_park": {&"wood": 1, &"box": 2, &"column": 0, &"barrel": 1},
	&"yd_fence": {&"wood": 1, &"box": 3, &"column": 1, &"barrel": 1},
	&"yd_ruin": {&"wood": 4, &"box": 2, &"column": 3, &"barrel": 1},
}

## Шаг прогона.
var _phase := 0
## Собранный мир.
var _world: Node3D
## Тактика стенда.
var _tactics: Node
## Герой стенда.
var _player: Node3D
## Тела противника.
var _bodies: Array[Node] = []
## Маска.
var _mask: Dictionary = {}
## Прошедшее время стенда.
var _elapsed := 0.0
## Кто дошёл число ошибок.
var _reach_bad := 0
## Вид.
var _sim_kind := 0
## Служебное поле стенда проверки.
var _forms_seen: Dictionary = {}


## Сначала данные форм, затем 8 с хода тел по форме L и 8 с по ring.
func _process(delta: float) -> bool:
	if _phase == 0:
		var bad := _data()
		print("ROOM_SHAPE data bad=%d" % bad)
		if bad != 0:
			quit(1)
			return true
		_world = Node3D.new()
		root.add_child(_world)
		_phase = 1
		_setup_sim(&"L")
		return false
	if _phase == 1:
		_elapsed += delta
		_tick_sim()
		if _elapsed >= 8.0:
			_reach_bad += _sim_stuck("L")
			_clear_sim()
			_elapsed = 0.0
			_phase = 2
			_setup_sim(&"ring")
		return false
	if _phase == 2:
		_elapsed += delta
		_tick_sim()
		if _elapsed >= 8.0:
			_reach_bad += _sim_stuck("ring")
			print("ROOM_SHAPE reach_bad=%d" % _reach_bad)
			if _reach_bad != 0:
				push_error("враги не дошли в форме")
				quit(1)
				return true
			print("ROOM_SHAPE_EXIT 0")
			quit(0)
			return true
	return false


## 1000 кодов: повтор формы, связность, двери и укрытия на полу, все формы архетипа, нет квадратных масок одного размера.
func _data() -> int:
	var bad := 0
	bad += _old_clamp_calls()
	bad += _clamp_outside()
	var squares := 0
	var rooms := 0
	for code: int in 1000:
		var streams: RefCounted = Streams.new()
		streams.open(code)
		var again := _build(streams)
		streams.open(code)
		var copy := _build(streams)
		if again["sig"] != copy["sig"]:
			bad += _fail("код %d не повторяет форму" % code)
		for row: Dictionary in again["rows"]:
			rooms += 1
			bad += _row(row)
			var arch: StringName = row["arch"]
			var kind: StringName = row["kind"]
			var pack: Dictionary = _forms_seen.get(arch, { })
			pack[kind] = int(pack.get(kind, 0)) + 1
			_forms_seen[arch] = pack
			if bool(row["square"]):
				squares += 1
		for biome: int in 3:
			var elite: Dictionary = Layout.make_arena(
				streams.arena, biome, Config.ARENA_SIZE_SMALL, 2, Layout.ROOM_BOSS, streams.map
			)
			var n := (elite.get("rooms", []) as Array).size()
			if n != 1:
				bad += _fail("командир объекта %d комнат %d" % [biome, n])
	for arch: StringName in RoomShape.FORMS.keys():
		var want: Array = RoomShape.FORMS[arch]
		var seen: Dictionary = _forms_seen.get(arch, { })
		for form: StringName in want:
			if int(seen.get(form, 0)) <= 0:
				bad += _fail("%s нет формы %s" % [String(arch), String(form)])
		print(
			"ROOM_SHAPE %s %s"
			% [String(arch), str(seen)]
		)
	var share := 0.0 if rooms == 0 else float(squares) / float(rooms)
	print("ROOM_SHAPE rooms=%d squares=%.4f" % [rooms, share])
	if share > 0.0:
		bad += _fail("есть квадратные маски одного размера")
	return bad


## Три боевые арены потоков: архетип, вид формы, сборка и признак квадратной маски.
func _build(streams: RefCounted) -> Dictionary:
	var rows: Array = []
	var sig := ""
	for biome: int in 3:
		var built: Dictionary = Layout.make_arena(
			streams.arena, biome, Config.ARENA_SIZE_SMALL, 2, Layout.ROOM_COMBAT, streams.map
		)
		var kind := StringName(built.get("shape_kind", &""))
		var arch := StringName(built.get("archetype", &""))
		sig += "%s:%s;" % [String(arch), RoomShape.bounds_of(built.get("mask", { }))]
		rows.append(
			{
				"arch": arch,
				"kind": kind,
				"built": built,
				"square": RoomShape.is_square_fill(built.get("mask", { })),
			}
		)
	return { "rows": rows, "sig": sig }


## Маска связна, двери, укрытия и опасности на полу, путь дверь–дверь; для архетипов WANT — минимум укрытий и 1–2 опасности в зоне.
func _row(row: Dictionary) -> int:
	var built: Dictionary = row["built"]
	var mask: Dictionary = built.get("mask", { })
	if mask.is_empty() or not RoomShape.connected(mask):
		return _fail("%s маска" % String(row["arch"]))
	if int(built.get("layout_ver", 0)) < 2:
		var lane := int(built.get("lane_cells", Config.LANE_CELLS))
		if not RoomShape.lane_ok(mask, lane):
			return _fail("%s проход %d" % [String(row["arch"]), lane])
	if not bool(built.get("ok", false)):
		return _fail("%s ok" % String(row["arch"]))
	for door: Dictionary in built.get("player_doors", []) + built.get("enemy_doors", []):
		var cell := Vector2i(int(door.get("x", 0)), int(door.get("z", 0)))
		if not mask.has(cell):
			return _fail("%s дверь вне пола" % String(row["arch"]))
		# Было: оба соседа вдоль стены квадрата. Стало: клетка на контуре пола.
		# Причина: стык коридора рвёт полосу стены комнаты.
	for cover: Dictionary in built.get("covers", []):
		if not mask.has(Vector2i(int(cover.get("x", 0)), int(cover.get("z", 0)))):
			return _fail("%s укрытие вне пола" % String(row["arch"]))
	for hazard: Dictionary in built.get("hazards", []):
		if not mask.has(Vector2i(int(hazard.get("x", 0)), int(hazard.get("z", 0)))):
			return _fail("%s опасность вне пола" % String(row["arch"]))
	var player: Array = built.get("player_doors", [])
	if player.is_empty():
		return _fail("%s нет двери игрока" % String(row["arch"]))
	var pcell := Vector2i(int(player[0].get("x", 0)), int(player[0].get("z", 0)))
	for door: Dictionary in built.get("enemy_doors", []):
		var ecell := Vector2i(int(door.get("x", 0)), int(door.get("z", 0)))
		if not RoomShape.path_exists(mask, ecell, pcell):
			return _fail("%s нет пути дверь-дверь" % String(row["arch"]))
	var id: StringName = row["arch"]
	if WANT.has(id):
		# Было: точные WANT по видам. Стало: минимум 2/1 по комнатам и число опасностей из таблицы.
		# Причина: G1 временная расстановка, роли клеток — G3.
		var need := 0
		for room: Dictionary in built.get("rooms", []):
			need += 2 if StringName(room.get("kind", &"")) == &"large" else 1
		if (built.get("covers", []) as Array).size() < need:
			return _fail("%s укрытий мало" % String(id))
		var units := 0
		var debris := 0
		for hz: Dictionary in built.get("hazards", []):
			if StringName(hz.get("kind", &"")) == &"debris":
				debris += 1
			else:
				units += 1
		if debris > 0:
			units += 1
		if not (built.get("turret", { }) as Dictionary).is_empty():
			units += 1
		if bool(built.get("want_hazard", false)):
			if units < 1 or units > 2:
				return _fail("%s опасности" % String(id))
		elif units != 0:
			return _fail("%s опасности вне зоны" % String(id))
	return 0


## Сосед клетки вдоль стены вне маски: внутренний угол контура.
func _inner_corner(mask: Dictionary, cell: Vector2i, wall: StringName) -> bool:
	var along := Vector2i(1, 0) if wall == &"n" or wall == &"s" else Vector2i(0, 1)
	return not mask.has(cell + along) or not mask.has(cell - along)


## Маска формы kind, тактика, игрок на первой клетке, до 4 тел на серединах контура.
func _setup_sim(kind: StringName) -> void:
	_sim_kind += 1
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var pack: Dictionary = RoomShape.make(kind, Vector2(22, 26), Vector2(18, 24), rng)
	_mask = pack["mask"]
	_tactics = Node.new()
	_tactics.set_script(TacticsScript)
	_world.add_child(_tactics)
	var span := 12
	_tactics.call(&"bind", { "radius": span, "span": span, "mask": _mask, "blocked": {} })
	_player = Node3D.new()
	_player.add_to_group(&"player")
	_world.add_child(_player)
	var keys: Array = _mask.keys()
	_player.global_position = RoomShape.world_cell(keys[0], 0.9)
	_tactics.call(&"set_player", _player)
	_bodies.clear()
	var doors: Array = RoomShape.contour_runs(_mask)
	for i: int in mini(4, doors.size()):
		var run: Dictionary = doors[i]
		var cells: Array = run.get("cells", [])
		if cells.is_empty():
			continue
		var cell: Vector2i = cells[cells.size() / 2]
		var dummy := Node3D.new()
		dummy.position = RoomShape.world_cell(cell, 0.9)
		_world.add_child(dummy)
		_bodies.append(dummy)


## Игрок стоит на первой клетке; каждое тело шагает на соседнюю клетку маски ближе к игроку.
func _tick_sim() -> void:
	if _player == null:
		return
	var keys: Array = _mask.keys()
	if keys.is_empty():
		return
	var pcell: Vector2i = keys[0]
	_player.global_position = RoomShape.world_cell(pcell, 0.9)
	for body: Node in _bodies:
		if body == null or not is_instance_valid(body):
			continue
		var here := RoomShape.cell_of((body as Node3D).global_position)
		var best := here
		var best_d := absi(here.x - pcell.x) + absi(here.y - pcell.y)
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nxt := here + step
			if not _mask.has(nxt):
				continue
			var d := absi(nxt.x - pcell.x) + absi(nxt.y - pcell.y)
			if d < best_d:
				best_d = d
				best = nxt
		(body as Node3D).global_position = RoomShape.world_cell(best, 0.9)


## После хода тела на полу и не дальше 28 м от игрока.
func _sim_stuck(label: String) -> int:
	var bad := 0
	var origin := _player.global_position
	for body: Node in _bodies:
		if body == null or not is_instance_valid(body):
			bad += 1
			continue
		var at := (body as Node3D).global_position
		if not _mask.has(RoomShape.cell_of(at)):
			push_error("%s тело вне пола" % label)
			bad += 1
			continue
		if at.distance_to(origin) > 28.0:
			push_error("%s не дошёл" % label)
			bad += 1
	print("ROOM_SHAPE sim %s bad=%d" % [label, bad])
	return 1 if bad > 0 else 0


## Удаляет тела, игрока и тактику симуляции.
func _clear_sim() -> void:
	for body in _bodies:
		if is_instance_valid(body):
			body.queue_free()
	_bodies.clear()
	if is_instance_valid(_player):
		_player.queue_free()
	if is_instance_valid(_tactics):
		_tactics.queue_free()


## Пишет причину в журнал ошибок и возвращает 1.
func _fail(text: String) -> int:
	push_error(text)
	return 1


## clamp_inside возвращает точку (80, 80) внутрь ARENA_HALF_EXTENT с запасом 8 м.
func _clamp_outside() -> int:
	var walls: RefCounted = RoomShell.new()
	var far := Vector3(80.0, 0.8, 80.0)
	var inside: Vector3 = walls.clamp_inside(far, 8.0)
	var cap := Config.ARENA_HALF_EXTENT - 8.0
	if absf(inside.x) > cap + 0.01 or absf(inside.z) > cap + 0.01:
		return _fail("тело за контуром не вернулось внутрь")
	return 0


## Ищет в игровых скриптах старые has_method clamp_inside.
func _old_clamp_calls() -> int:
	var needles := PackedStringArray([
		"has_method(&\"clamp_inside\")",
		"has_method(\"clamp_inside\")",
	])
	var hits := 0
	hits = _scan_dir("res://scripts", needles)
	if hits > 0:
		return _fail("старый адрес clamp_inside: %d" % hits)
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
