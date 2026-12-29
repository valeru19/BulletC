## Слух выстрела: порог дистанции, цель с ошибкой, без сигнала патруль, не текущая клетка героя.
## Проверка, в игру не входит. Живая физика. Читает sense.gd, tactics.gd, layout.gd.
## Док: docs/ENEMIES.md › Как они думают
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")
## Подключает layout.gd.
const Layout := preload("res://scripts/world/room/layout.gd")
## Подключает room_shape.gd.
const RoomShape := preload("res://scripts/world/room/room_shape.gd")
## Подключает room_bench.gd.
const RoomBench := preload("res://scripts/world/room/room_bench.gd")
## Подключает tactics.gd.
const TacticsScript := preload("res://scripts/world/tactics/tactics.gd")
## Подключает player.gd.
const PlayerScript := preload("res://scripts/actors/player.gd")
## Подключает night.gd.
const NightScript := preload("res://scripts/world/night/night.gd")
## Подключает steer.gd (ход и взгляд противника).
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")

## Служебное поле стенда проверки.
const STEP := 1.0 / 60.0
## Служебное поле стенда проверки.
const NEED := 6

## Число ошибок.
var _bad := 0
## Шаг прогона.
var _phase := 0
## Собранный мир.
var _world: Node3D
## Тактика стенда.
var _tactics: Node
## Герой стенда.
var _player: CharacterBody3D
## Ночной режим стенда.
var _night: Node
## Тела противника.
var _bodies: Array = []
## Служебное поле стенда проверки.
var _built: Dictionary = {}
## Появление.
var _spawn: Vector2i
## Служебное поле стенда проверки.
var _dest: Vector2i
## Прошедшее время стенда.
var _elapsed := 0.0
## Предел прогона.
var _limit := 20.0
## Собранная сцена.
var _scene := &""
## Задания эталона.
var _jobs: Array = []
## Текущее задание эталона номер шага.
var _job_i := -1
## Насколько тела сдвинулись.
var _moved := 0.0
## Живые тела секунды.
var _alive_s := 0.0
## Время контакта.
var _contact := -1.0
## Застревание в углу счётчик.
var _corner_n := 0
## Повороты.
var _turns := 0
## Последний поворот.
var _last_yaw: PackedFloat32Array = PackedFloat32Array()
## Последний точка.
var _last_pos: Array = []
## Кто дошёл.
var _reach := 0
## Сколько услышали прогон успешен.
var _heard_ok := 0
## Сколько врагов услышали выстрел.
var _enemy_ok := 0
## Выстрел стенда.
var _shot_at := Vector3.ZERO
## Служебное поле стенда проверки.
var _blast_at := Vector3.ZERO


## Ускоряет время проверки.
func _init() -> void:
	Engine.time_scale = 8.0


## Собирает список карт и запускает первый прогон.
func _process(_delta: float) -> bool:
	if _phase != 0:
		return false
	_jobs = _collect()
	_phase = 1
	_next()
	return false


## Крутит текущую карту.
func _physics_process(delta: float) -> bool:
	if _phase != 1:
		return false
	_tick(delta)
	if _elapsed < _limit:
		return false
	_score()
	_clear()
	_next()
	return _phase != 1


## Набирает карты склада и цеха с коридором.
func _collect() -> Array:
	var jobs: Array = []
	for biome: int in 2:
		var n := 0
		for code: int in 40:
			if n >= 5:
				break
			var built := _map(biome, code)
			if built.is_empty():
				continue
			n += 1
			jobs.append({ "kind": &"diag_shot", "built": built, "biome": biome, "code": code })
			jobs.append({ "kind": &"diag_silent", "built": built, "biome": biome, "code": code })
	var acc: Dictionary = {}
	var acc_code := 8
	acc = _map(0, 8)
	if acc.is_empty():
		for code: int in 80:
			acc = _map(0, code)
			if not acc.is_empty():
				acc_code = code
				break
	if not acc.is_empty():
		jobs.append({ "kind": &"shot", "built": acc, "biome": 0, "code": acc_code })
		jobs.append({ "kind": &"silent", "built": acc, "biome": 0, "code": acc_code })
		jobs.append({ "kind": &"night", "built": acc, "biome": 0, "code": acc_code })
		jobs.append({ "kind": &"nvg", "built": acc, "biome": 0, "code": acc_code })
		jobs.append({ "kind": &"blast", "built": acc, "biome": 0, "code": acc_code })
		jobs.append({ "kind": &"enemy", "built": acc, "biome": 0, "code": acc_code })
	return jobs


## Собирает арену кода.
func _map(biome: int, code: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = code * 17 + biome * 1009 + 11
	var built: Dictionary = Layout.make_arena(rng, biome, Config.ARENA_SIZE_SMALL, 2)
	var rooms: Array = built.get("rooms", [])
	var halls: Array = built.get("corridors", [])
	if rooms.size() < 2 or halls.is_empty():
		return {}
	var hall: Dictionary = halls[0]
	var ia := clampi(int(hall.get("a", 0)), 0, rooms.size() - 1)
	var ib := clampi(int(hall.get("b", 1)), 0, rooms.size() - 1)
	if ia == ib:
		return {}
	var pa := RoomShape.world_cell(_open(built, rooms[ia]), 0.9)
	var pb := RoomShape.world_cell(_open(built, rooms[ib]), 0.9)
	if pa.distance_to(pb) < Config.TRANSIT_DIST + 6.0:
		return {}
	return built


## Закрывает карту и открывает следующую или печатает итог.
func _next() -> void:
	_job_i += 1
	if _job_i >= _jobs.size():
		print("SHOT_REVEAL bad=%d" % _bad)
		print("SHOT_REVEAL_EXIT %d" % (1 if _bad > 0 else 0))
		quit(1 if _bad > 0 else 0)
		_phase = 2
		return
	var job: Dictionary = _jobs[_job_i]
	_scene = job["kind"] as StringName
	_built = job["built"] as Dictionary
	_boot(job)
	_elapsed = 0.0
	_moved = 0.0
	_alive_s = 0.0
	_contact = -1.0
	_corner_n = 0
	_turns = 0
	_reach = 0
	_heard_ok = 0
	_limit = 25.0 if _scene == &"silent" or _scene == &"diag_silent" else 20.0
	if _scene == &"night" or _scene == &"nvg" or _scene == &"blast" or _scene == &"enemy":
		_limit = 4.0


## Ставит героя и тела: стрелок в соседней комнате, остальные рядом.
func _boot(job: Dictionary) -> void:
	var rooms: Array = _built.get("rooms", [])
	var hall: Dictionary = (_built.get("corridors", []) as Array)[0]
	var ia := clampi(int(hall.get("a", 0)), 0, rooms.size() - 1)
	var ib := clampi(int(hall.get("b", 1)), 0, rooms.size() - 1)
	if ia == ib:
		ib = (ia + 1) % rooms.size()
	_spawn = _open(_built, rooms[ia])
	_dest = _open(_built, rooms[ib])
	_world = Node3D.new()
	root.add_child(_world)
	current_scene = _world
	RoomBench.stamp(_world, _built, false)
	_tactics = Node.new()
	_tactics.set_script(TacticsScript)
	_world.add_child(_tactics)
	_tactics.set_process(true)
	var span := maxi(14, int(_built.get("span", 14)))
	_tactics.call(
		&"bind",
		{
			"radius": span,
			"span": span,
			"mask": _built.get("mask", { }),
			"cores": _built.get("cores", { }),
			"corridor_walls": _built.get("corridor_walls", []),
			"zone_of": _built.get("zone_of", { }),
			"corridors": _built.get("corridors", []),
			"rooms": _built.get("rooms", []),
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
	_player.global_position = RoomShape.world_cell(_dest, 0.9)
	_tactics.call(&"set_player", _player)
	_tactics.call(&"_tick_nav", 1.0)
	_bodies.clear()
	var kind := &"runner"
	if _scene == &"nvg":
		kind = &"sniper"
	for i: int in NEED:
		var cell := _spawn
		if _scene == &"nvg":
			cell = _dest
		var at := RoomShape.world_cell(cell, 0.9)
		at.x += float(i % 3) * 0.45
		at.z += float(i / 3) * 0.45
		_bodies.append(_make(kind, at))
	_tactics.call(&"step")
	_shot_at = _player.global_position
	_last_pos.clear()
	_last_yaw.resize(_bodies.size())
	for i: int in _bodies.size():
		_last_pos.append((_bodies[i] as Node3D).global_position)
		_last_yaw[i] = 0.0
	_night = null
	if _scene == &"night" or _scene == &"nvg":
		_night = Node.new()
		_night.set_script(NightScript)
		_world.add_child(_night)
		_night.set(&"test_on", true)
		_night.call(&"begin")
	match _scene:
		&"shot", &"diag_shot":
			_tactics.call(&"note_player_shot", _shot_at)
		&"night":
			_night.call(&"hear_shot", _shot_at)
			_tactics.call(&"note_player_shot", _shot_at)
		&"nvg":
			_night.call(&"hear_shot", _shot_at)
			_tactics.call(&"note_player_shot", _shot_at)
		&"blast":
			_blast_at = RoomShape.world_cell(_spawn, 0.9)
			_tactics.call(&"note_player_blast", _blast_at)
		&"enemy":
			var before := 0
			for item: Variant in _bodies:
				if bool(_tactics.call(&"heard_known", item)):
					before += 1
			var foe: CharacterBody3D = _bodies[0] as CharacterBody3D
			if foe.has_method(&"shoot"):
				foe.call(&"shoot", Vector3.FORWARD)
			var after := 0
			for item2: Variant in _bodies:
				if bool(_tactics.call(&"heard_known", item2)):
					after += 1
			_enemy_ok = NEED if after <= before else 0


## Шагает слух и тела, копит, кто услышал выстрел.
func _tick(delta: float) -> void:
	_elapsed += delta
	if _tactics != null:
		_tactics.call(&"_tick_sense", delta)
		_tactics.call(&"_tick_nav", delta)
		if Engine.get_physics_frames() % 4 == 0:
			_tactics.call(&"step")
	if _scene == &"night" and _elapsed > 0.4 and _player != null:
		_player.global_position = _shot_at + Vector3(4.5, 0.0, 0.0)
	var hunt := _player.global_position
	for i: int in _bodies.size():
		var raw: Variant = _bodies[i]
		if typeof(raw) != TYPE_OBJECT or not is_instance_valid(raw):
			continue
		var body := raw as CharacterBody3D
		if body.has_method(&"_physics_process"):
			body._physics_process(delta)
		_alive_s += delta
		var here := body.global_position
		var step: Vector3 = here - (_last_pos[i] as Vector3)
		step.y = 0.0
		if step.length() > 0.04:
			_moved += delta
		var yaw := atan2(step.x, step.z)
		if _elapsed > 0.4 and step.length() > 0.05:
			var d := absf(yaw - _last_yaw[i])
			if d > PI:
				d = TAU - d
			if d > 2.4:
				_turns += 1
		_last_yaw[i] = yaw
		_last_pos[i] = here
		if here.distance_to(hunt) <= Config.ENGAGE_DIST:
			if _contact < 0.0:
				_contact = _elapsed


## Сверяет порог слуха, ошибку цели и патруль без сигнала.
func _score() -> void:
	var n := maxi(_bodies.size(), 1)
	var reach_n := 0
	_heard_ok = 0
	for i: int in _bodies.size():
		if not is_instance_valid(_bodies[i]):
			continue
		var body := _bodies[i] as CharacterBody3D
		var here := body.global_position
		if here.distance_to(_player.global_position) <= Config.ENGAGE_DIST:
			reach_n += 1
		var heard: Vector3 = _tactics.call(&"heard_at", body) as Vector3
		var know := bool(_tactics.call(&"heard_known", body))
		match _scene:
			&"shot", &"diag_shot":
				var can: bool = _tactics.call(&"hear_can", _shot_at, here, Config.HEAR_SHOT_AIR)
				if can == know:
					_heard_ok += 1
				if know:
					var mem: Dictionary = _tactics.call(&"memory_of", body)
					var spr := float(mem.get("spread", 0.0))
					if heard.distance_to(_shot_at) > spr + 0.4:
						_heard_ok -= 1
			&"nvg":
				if know:
					_heard_ok += 1
			&"night":
				if know:
					if heard.distance_to(_shot_at) <= heard.distance_to(_player.global_position) + 0.8:
						_heard_ok += 1
				else:
					_heard_ok += 1
			&"blast":
				var can_b: bool = _tactics.call(&"hear_can", _blast_at, here, Config.HEAR_BLAST)
				if can_b == know:
					_heard_ok += 1
			&"enemy":
				pass
	var reach_share := float(reach_n) / float(n)
	var move_share := 0.0
	if _alive_s > 0.01:
		move_share = _moved / _alive_s
	var corner_now := 0
	for i: int in _bodies.size():
		if not is_instance_valid(_bodies[i]):
			continue
		var body := _bodies[i] as CharacterBody3D
		if body.global_position.distance_to(_player.global_position) <= Config.ENGAGE_DIST:
			continue
		if _in_corner(body):
			corner_now += 1
	print(
		(
			"SHOT_REVEAL %s biome=%s code=%s reach=%.2f contact=%.2f move=%.2f corner=%d turns=%d heard=%d"
			% [
				String(_scene),
				str(_jobs[_job_i].get("biome", -1)),
				str(_jobs[_job_i].get("code", -1)),
				reach_share,
				_contact,
				move_share,
				corner_now,
				_turns,
				_heard_ok,
			]
		)
	)
	match _scene:
		&"shot":
			if _heard_ok < NEED:
				_fail("слух не совпал с порогом")
			if corner_now > 0:
				_fail("после выстрела в углу %d" % corner_now)
		&"silent":
			if move_share < 0.15:
				_fail("тихо не патрулируют %.2f" % move_share)
			if corner_now > 0:
				_fail("тихо в углу %d" % corner_now)
			if _heard_ok > 0:
				pass
		&"diag_shot", &"diag_silent":
			if corner_now > 0:
				print("SHOT_REVEAL diag_corner n=%d" % corner_now)
		&"night":
			if _heard_ok < 1:
				_fail("ночь без ПНВ к живой позиции")
		&"nvg":
			if _heard_ok < 1:
				_fail("ночь с ПНВ без цели")
		&"blast":
			if _heard_ok < NEED:
				_fail("взрыв не совпал с порогом 20 м")
		&"enemy":
			if _enemy_ok < NEED:
				_fail("выстрел врага открыл цель")


## Пишет ошибку проверки и увеличивает счётчик сбоев.
func _fail(why: String) -> void:
	push_error(why)
	_bad += 1


## Тело стоит в углу комнаты.
func _in_corner(body: CharacterBody3D) -> bool:
	if _tactics == null or not _tactics.has_method(&"nav_field"):
		return false
	if Steer.in_corridor(body):
		return false
	var nav: Variant = _tactics.call(&"nav_field")
	if nav == null or not nav.has_method(&"is_corner"):
		return false
	return bool(nav.is_corner(body.global_position))


## Клетка ближе к центру комнаты внутри маски.
func _open(built: Dictionary, room: Dictionary) -> Vector2i:
	var mask: Dictionary = built.get("mask", { })
	var cx := int(room.get("x", 0)) + int(room.get("w", 4)) / 2
	var cz := int(room.get("y", 0)) + int(room.get("h", 4)) / 2
	var cell := Vector2i(cx, cz)
	if mask.has(cell):
		return cell
	for key: Variant in mask.keys():
		if key is Vector2i:
			return key
	return cell


## Создаёт тело вида по карточке catalog.gd и ставит его в мир проверки.
func _make(kind: StringName, at: Vector3) -> CharacterBody3D:
	var row: Dictionary = Catalog.enemies()[kind]
	var body := CharacterBody3D.new()
	body.set_script(row["script"])
	body.set(&"kind", kind)
	body.set(&"hp", int(row["hp"]))
	body.set(&"speed", float(row["speed"]))
	body.set(&"color", row["color"])
	if row.has("hunt_speed"):
		body.set(&"hunt_speed", float(row["hunt_speed"]))
	if row.has("behavior"):
		body.set(&"behavior", row["behavior"])
	if row.has("melee_damage"):
		body.set(&"melee_damage", int(row["melee_damage"]))
		body.set(&"melee_range", float(row["melee_range"]))
		body.set(&"melee_cooldown", float(row["melee_cooldown"]))
	if row.has("fire_interval"):
		body.set(&"fire_range", float(row["fire_range"]))
		body.set(&"fire_interval", float(row["fire_interval"]))
		body.set(&"shot_damage", int(row["shot_damage"]))
	body.set_meta(&"intercept_set", true)
	body.set(&"intercept", false)
	body.position = at
	_world.add_child(body)
	body.set_physics_process(false)
	_tactics.call(&"register_body", body)
	return body


## Удаляет узлы, созданные этой проверкой.
func _clear() -> void:
	if _world != null and is_instance_valid(_world):
		_world.free()
	_world = null
	_tactics = null
	_player = null
	_night = null
	_bodies.clear()
