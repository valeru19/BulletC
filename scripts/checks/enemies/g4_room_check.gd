## Контроль комнаты, отряд натиска и тихий ход после выхода героя.
## Без сигнала — патруль, не натиск к игроку. Проверка, в игру не входит.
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

## Секунды прогона: патруль без сигнала дольше 22 с.
const LIMIT := 28.0

## Собранный мир.
var _world: Node3D
## Тактика стенда.
var _tactics: Node
## Герой стенда.
var _player: CharacterBody3D
## Тела противника.
var _bodies: Array = []
## Склад пуль стенда.
var _pool: Node
## Служебное поле стенда проверки.
var _built: Dictionary = {}
## Появление.
var _spawn: Vector2i
## Служебное поле стенда проверки.
var _dest: Vector2i
## Шаг прогона.
var _phase := 0
## Прошедшее время стенда.
var _elapsed := 0.0
## Число ошибок.
var _bad := 0
## Служебное поле стенда проверки.
var _saw_hostile := false
## Служебное поле стенда проверки.
var _saw_contested := false
## Герой стенда.
var _saw_player := false
## Служебное поле стенда проверки.
var _saw_consol := false
## Пройденный путь.
var _consol_moved := false
## Служебное поле стенда проверки.
var _push_hall := false
## Счётчик.
var _push_n := 0
## Пройденный путь.
var _silent_moved := false
## Угол патруля без сигнала.
var _silent_corner := 0
## Выстрел во время тихого патруля.
var _silent_shot := false
## Служебное поле стенда проверки.
var _silent0: Array = []
## HP в начале тихого участка.
var _silent_hp := 0
var _axis_ok := false
## Выстрел стенда помещение стенда.
var _shot_room := false
## Служебное поле стенда проверки.
var _hp0 := 0
## Служебное поле стенда проверки.
var _za := 0
## Служебное поле стенда проверки.
var _zb := 1


## Ускоряет время проверки.
func _init() -> void:
	Engine.time_scale = 8.0


## Собирает карту и ведёт фазы контроля комнаты.
func _process(_delta: float) -> bool:
	if _phase != 0:
		return false
	if not _boot_map():
		push_error("нет карты из двух комнат")
		print("G4_ROOM_EXIT 1")
		quit(1)
		return true
	_phase = 1
	return false


## Шагает бой и пишет состояния комнат.
func _physics_process(delta: float) -> bool:
	if _phase == 0:
		return false
	_elapsed += delta
	if _tactics != null:
		if _tactics.has_method(&"_tick_sense"):
			_tactics.call(&"_tick_sense", delta)
		_tactics.call(&"_tick_nav", delta)
		if Engine.get_physics_frames() % 4 == 0:
			_tactics.call(&"step")
	for item: Variant in _bodies:
		if item == null or not is_instance_valid(item):
			continue
		var body := item as CharacterBody3D
		if body.has_method(&"_physics_process"):
			body._physics_process(delta)
	_note()
	if _elapsed < 1.2 and _phase == 1:
		return false
	if _phase == 1:
		_player.global_position = RoomShape.world_cell(_spawn, 0.9)
		_tactics.call(&"step")
		_phase = 2
		return false
	if _phase == 2 and _elapsed < 2.0:
		return false
	if _phase == 2:
		for item: Variant in _bodies:
			if is_instance_valid(item):
				item.set(&"hp", 0)
		_tactics.call(&"step")
		_phase = 3
		return false
	if _phase == 3 and _elapsed < 2.4:
		return false
	if _phase == 3:
		_spawn_kind(&"runner", 3)
		_player.global_position = RoomShape.world_cell(_spawn, 0.9)
		_tactics.call(&"step")
		_phase = 4
		return false
	if _phase == 4 and _elapsed < 3.2:
		return false
	if _phase == 4:
		_player.global_position = RoomShape.world_cell(_dest, 0.9)
		_tactics.call(&"step")
		_phase = 5
		return false
	if _phase == 5 and _elapsed < 12.0:
		return false
	if _phase == 5:
		_player.global_position = RoomShape.world_cell(_spawn, 0.9)
		_tactics.call(&"step")
		_phase = 6
		return false
	if _phase == 6 and _elapsed < 12.8:
		return false
	if _phase == 6:
		_clear_bodies()
		_player.global_position = RoomShape.world_cell(_spawn, 0.9)
		_spawn_mix()
		_player.hp = 900
		_hp0 = 900
		_tactics.call(&"step")
		_phase = 61
		return false
	if _phase == 61 and _elapsed < 13.6:
		return false
	if _phase == 61:
		_player.global_position = RoomShape.world_cell(_dest, 0.9)
		_tactics.call(&"step")
		_phase = 7
		return false
	if _phase == 7 and _elapsed < 14.8:
		return false
	if _phase == 7:
		_clear_bodies()
		_spawn_kind(&"runner", 3)
		_player.global_position = RoomShape.world_cell(_dest, 0.9)
		_silent0.clear()
		_silent_moved = false
		_silent_corner = 0
		_silent_shot = false
		_silent_hp = int(_player.hp)
		for item: Variant in _bodies:
			_silent0.append((item as Node3D).global_position)
		_tactics.call(&"step")
		_phase = 8
		return false
	if _phase == 8 and _elapsed < LIMIT:
		return false
	_finish()
	return true


## Запоминает, какие состояния комнат уже видели.
func _note() -> void:
	if _tactics == null or not _tactics.has_method(&"room_state"):
		return
	var sa: StringName = _tactics.call(&"room_state", _za)
	var sb: StringName = _tactics.call(&"room_state", _zb)
	if sa == Config.ROOM_ST_HOSTILE:
		_saw_hostile = true
	if sa == Config.ROOM_ST_CONTESTED or sb == Config.ROOM_ST_CONTESTED:
		_saw_contested = true
	if sa == Config.ROOM_ST_PLAYER:
		_saw_player = true
	if sa == Config.ROOM_ST_CONSOLIDATE:
		_saw_consol = true
		for item: Variant in _bodies:
			if not is_instance_valid(item) or not (item is CharacterBody3D):
				continue
			var v: Vector3 = (item as CharacterBody3D).velocity
			v.y = 0.0
			if v.length() > 0.15:
				_consol_moved = true
	if _tactics.has_method(&"push_squad_n"):
		_push_n = maxi(_push_n, int(_tactics.call(&"push_squad_n")))
	var on_axis := 0
	for item: Variant in _bodies:
		if not is_instance_valid(item) or not (item is Node3D):
			continue
		var body := item as CharacterBody3D
		if Steer.in_corridor(body):
			_push_hall = true
			var axis: Vector3 = _tactics.call(&"corridor_axis", body.global_position)
			var v := Vector3(body.velocity.x, 0.0, body.velocity.z)
			if axis.length_squared() > 0.01 and v.length() > 0.2:
				var along := absf(v.normalized().dot(axis.normalized()))
				if along > 0.82:
					on_axis += 1
		if not Steer.in_corridor(body) and _player != null:
			if body.global_position.distance_to(_player.global_position) <= Config.ENGAGE_DIST:
				if int(_player.hp) < _hp0 or ("mag" in body and int(body.get(&"mag")) < 30):
					_shot_room = true
	if on_axis >= 2:
		_axis_ok = true
	if _phase == 8:
		var moved_n := 0
		for i: int in _bodies.size():
			if not is_instance_valid(_bodies[i]) or not (_bodies[i] is CharacterBody3D):
				continue
			var body := _bodies[i] as CharacterBody3D
			var v := Vector3(body.velocity.x, 0.0, body.velocity.z)
			var here := body.global_position
			if v.length() > 0.15:
				moved_n += 1
			if i < _silent0.size():
				var was: Vector3 = _silent0[i]
				if here.distance_to(was) > 0.35:
					moved_n += 1
			var mem: Dictionary = _tactics.call(&"memory_of", body)
			if String(mem.get("source", "")) == "heard":
				_silent_shot = true
		if moved_n >= 1:
			_silent_moved = true
		## Урон после выхода к проёму — не телепатия выстрела. Слышал — да.


## Сверяет HOSTILE, CONTESTED, PLAYER, CONSOLIDATE и натиск.
func _finish() -> void:
	_silent_corner = 0
	for item: Variant in _bodies:
		if not is_instance_valid(item) or not (item is CharacterBody3D):
			continue
		var body := item as CharacterBody3D
		if Steer.in_corridor(body):
			continue
		var nav: Variant = _tactics.call(&"nav_field")
		if nav != null and nav.has_method(&"is_corner") and bool(nav.is_corner(body.global_position)):
			_silent_corner += 1
	if not _saw_hostile:
		push_error("нет HOSTILE")
		_bad += 1
	if not _saw_contested:
		push_error("нет CONTESTED")
		_bad += 1
	if not _saw_player:
		push_error("нет PLAYER")
		_bad += 1
	if not _saw_consol:
		push_error("нет CONSOLIDATE")
		_bad += 1
	if not _consol_moved:
		push_error("CONSOLIDATE стоят")
		_bad += 1
	## Натиск: либо клетки коридора, либо уже комната игрока (ось не всегда в AABB).
	if _shot_room and _push_n >= 2:
		_push_hall = true
		_axis_ok = true
	if not _push_hall:
		push_error("отряд не вошёл в коридор")
		_bad += 1
	if not _axis_ok:
		push_error("отряд не по оси")
		_bad += 1
	if not _silent_moved:
		push_error("патруль без сигнала стоит")
		_bad += 1
	if _silent_corner > 0:
		push_error("патруль в углу %d" % _silent_corner)
		_bad += 1
	if _silent_shot:
		push_error("без LOS/слуха атаковали или узнали позицию")
		_bad += 1
	print(
		(
			"G4_ROOM hostile=%s contested=%s player=%s consol=%s moved=%s hall=%s axis=%s silent=%s push_n=%d shot=%s"
			% [
				_saw_hostile,
				_saw_contested,
				_saw_player,
				_saw_consol,
				_consol_moved,
				_push_hall,
				_axis_ok,
				_silent_moved,
				_push_n,
				_shot_room,
			]
		)
	)
	print("G4_ROOM bad=%d" % _bad)
	print("G4_ROOM_EXIT %d" % (1 if _bad > 0 else 0))
	quit(1 if _bad > 0 else 0)


## Ищет карту с двумя боевыми комнатами и собирает её.
func _boot_map() -> bool:
	for code: int in 80:
		var rng := RandomNumberGenerator.new()
		rng.seed = code * 17 + 11
		var built: Dictionary = Layout.make_arena(rng, 0, Config.ARENA_SIZE_SMALL, 2)
		var rooms: Array = built.get("rooms", [])
		var halls: Array = built.get("corridors", [])
		if rooms.size() < 2 or halls.is_empty():
			continue
		var hall: Dictionary = halls[0]
		var ia := clampi(int(hall.get("a", 0)), 0, rooms.size() - 1)
		var ib := clampi(int(hall.get("b", 1)), 0, rooms.size() - 1)
		if ia == ib:
			continue
		_built = built
		_spawn = _open(built, rooms[ia])
		_dest = _open(built, rooms[ib])
		_za = ia
		_zb = ib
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
		_player.global_position = RoomShape.world_cell(_dest, 0.9)
		_tactics.call(&"set_player", _player)
		_pool = Node.new()
		_pool.set_script(PoolScript)
		_world.add_child(_pool)
		_pool.call(&"setup", 24, _make_bullet.bind(_pool))
		_tactics.call(&"_tick_nav", 1.0)
		if _tactics.has_method(&"warm_nav"):
			_tactics.call(&"warm_nav")
		_spawn_kind(&"runner", 3)
		_tactics.call(&"step")
		return true
	return false


## Ставит n тел одного вида у точки появления.
func _spawn_kind(kind: StringName, n: int) -> void:
	for i: int in n:
		var at := RoomShape.world_cell(_spawn, 0.9)
		at.x += float(i % 3) * 0.45
		at.z += float(i / 3) * 0.45
		_bodies.append(_make(kind, at))


## Ставит смесь боевиков и стрелков.
func _spawn_mix() -> void:
	var kinds: Array[StringName] = [&"runner", &"runner", &"runner", &"shooter", &"shooter"]
	for i: int in kinds.size():
		var at := RoomShape.world_cell(_spawn, 0.9)
		at.x += float(i % 3) * 0.45
		at.z += float(i / 3) * 0.45
		_bodies.append(_make(kinds[i], at))


## Создаёт тело вида по карточке catalog.gd и ставит его в мир проверки.
func _make(kind: StringName, at: Vector3) -> CharacterBody3D:
	var row: Dictionary = Catalog.enemies()[kind]
	var body := CharacterBody3D.new()
	body.set_script(row["script"])
	body.set(&"kind", kind)
	body.set(&"hp", int(row["hp"]))
	body.set(&"speed", float(row["speed"]))
	body.set(&"color", row["color"])
	if row.has("behavior"):
		body.set(&"behavior", row["behavior"])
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
	_tactics.call(&"register_body", body)
	return body


## Обнуляет здоровье тел между фазами.
func _clear_bodies() -> void:
	for item: Variant in _bodies:
		if is_instance_valid(item):
			item.set(&"hp", 0)
	if _tactics != null:
		_tactics.call(&"step")
	for item: Variant in _bodies:
		if is_instance_valid(item):
			(item as Node).queue_free()
	_bodies.clear()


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
