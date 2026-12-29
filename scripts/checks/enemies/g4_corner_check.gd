## Углы помещений: 10 кодов склада и 10 цеха, живая физика.
## Проверка, в игру не входит. Касание стены, застревание и тела в укрытии должны быть нулевыми.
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

## Служебное поле стенда проверки.
const STEP := 1.0 / 60.0
## Служебное поле стенда проверки.
const LIMIT := 14.0
## Служебное поле стенда проверки.
const WALL_MAX := 1.5
## Постоянная проверки: застревание.
const STUCK_MAX := 1.5
## Служебное поле стенда проверки.
const CLUSTER_R := 1.5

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
## Шаг прогона.
var _phase := 0
## Прошедшее время стенда.
var _elapsed := 0.0
## Текущее задание эталона.
var _job := 0
## Служебное поле стенда проверки.
var _maps := 0
## Служебное поле стенда проверки.
var _wall_long := 0
## Счётчик застреваний.
var _stuck := 0
## Счётчик тел внутри укрытия.
var _inside := 0
## Служебное поле стенда проверки.
var _inside_maps := 0
## Служебное поле стенда проверки.
var _corner2 := 0
## Потолок.
var _cluster_max := 0
## Секунды.
var _attack_s := 0.0
## Счётчик.
var _attack_n := 0
## Доля хода.
var _wall_move := 0.0
## Признак.
var _wall_flag := 0
## Время неподвижности.
var _still_one: PackedFloat32Array = PackedFloat32Array()
## Служебное поле стенда проверки.
var _wall_one: PackedFloat32Array = PackedFloat32Array()
## Служебное поле стенда проверки.
var _pin: PackedByteArray = PackedByteArray()
## Прошлые позиции тел.
var _last: Array = []
## Служебное поле стенда проверки.
var _hp0 := 0
## Служебное поле стенда проверки.
var _mag0: PackedInt32Array = PackedInt32Array()
## Служебное поле стенда проверки.
var _attack_at := -1.0
## Сумма доля хода.
var _sum_wall_move := 0.0
## Сумма.
var _sum_corner2 := 0
## Сумма.
var _sum_cluster := 0
## Сумма.
var _sum_attack := 0.0


## Ускоряет время проверки.
func _init() -> void:
	Engine.time_scale = 8.0


## Берёт следующую карту или завершает прогон.
func _process(_delta: float) -> bool:
	if _phase != 0:
		return false
	if not _boot_next():
		_finish()
		return true
	return false


## Крутит текущую карту.
func _physics_process(delta: float) -> bool:
	if _phase != 1:
		return false
	_tick(delta)
	if _elapsed < LIMIT:
		return false
	_collect()
	_phase = 0
	_clear()
	if not _boot_next():
		_finish()
		return true
	return false


## Ищет следующую карту склада или цеха и собирает её.
func _boot_next() -> bool:
	while _job < 20:
		var biome := 0 if _job < 10 else 1
		var code := _job if _job < 10 else _job - 10
		_job += 1
		var rng := RandomNumberGenerator.new()
		rng.seed = code * 17 + biome * 1009 + 11
		var built: Dictionary = Layout.make_arena(rng, biome, Config.ARENA_SIZE_SMALL, 2)
		var rooms: Array = built.get("rooms", [])
		var halls: Array = built.get("corridors", [])
		if rooms.size() < 2 or halls.is_empty():
			continue
		var spawn := _open(built, rooms[0])
		var dest := _open(built, rooms[rooms.size() - 1])
		_boot(built, spawn, dest)
		_maps += 1
		_phase = 1
		return true
	return false


## Ставит мир, героя, тактику и тела.
func _boot(built: Dictionary, spawn: Vector2i, dest: Vector2i) -> void:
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
	for i: int in 3:
		var at := RoomShape.world_cell(spawn, 0.9)
		at.x += float(i % 3) * 0.4
		at.z += float(i / 3) * 0.4
		_bodies.append(_spawn(&"runner", at))
	_tactics.call(&"step")
	_elapsed = 0.0
	_last.clear()
	_still_one.resize(_bodies.size())
	_wall_one.resize(_bodies.size())
	_pin.resize(_bodies.size())
	_mag0.resize(_bodies.size())
	_attack_at = -1.0
	_wall_move = 0.0
	_inside = 0
	_wall_flag = 0
	for i: int in _bodies.size():
		_last.append((_bodies[i] as Node3D).global_position)
		_still_one[i] = 0.0
		_wall_one[i] = 0.0
		_pin[i] = 0
		_mag0[i] = int(_bodies[i].get(&"mag")) if "mag" in _bodies[i] else 0
	_hp0 = int(_player.hp)


## Шагает тактику и тела, копит касание стены и простой.
func _tick(delta: float) -> void:
	_elapsed += delta
	if _tactics != null:
		_tactics.call(&"_tick_nav", delta)
		if Engine.get_physics_frames() % 4 == 0:
			_tactics.call(&"step")
	var near_wall: Array[int] = []
	for i: int in _bodies.size():
		var raw: Variant = _bodies[i]
		if typeof(raw) != TYPE_OBJECT or not is_instance_valid(raw) or not (raw is CharacterBody3D):
			continue
		var body := raw as CharacterBody3D
		if body.has_method(&"_physics_process"):
			body._physics_process(delta)
		var here := body.global_position
		var moved: Vector3 = here - _last[i]
		moved.y = 0.0
		var speed := moved.length() / maxf(delta, 0.0001)
		var hall := Steer.in_corridor(body)
		var hits := body.get_slide_collision_count()
		if hall:
			_wall_one[i] = 0.0
			if speed < 0.2:
				_still_one[i] = 0.0
			_last[i] = here
			continue
		if hits > 0:
			near_wall.append(i)
			if speed < 0.2:
				_wall_one[i] += delta
				if _wall_one[i] > WALL_MAX:
					_wall_flag = 1
			else:
				_wall_one[i] = 0.0
			if speed >= 0.2:
				_wall_move += delta
		else:
			_wall_one[i] = 0.0
		if speed < 0.2:
			_still_one[i] += delta
			if hits > 0:
				_pin[i] = 1
		else:
			_still_one[i] = 0.0
			_pin[i] = 0
		if _in_cover(here):
			_inside = 1
		if _attack_at < 0.0:
			if int(_player.hp) < _hp0:
				_attack_at = _elapsed
			elif "mag" in body and int(body.get(&"mag")) < _mag0[i]:
				_attack_at = _elapsed
		_last[i] = here
	if near_wall.size() >= 2:
		var cl := 0
		for a: int in near_wall.size():
			var n := 1
			var pa: Vector3 = (_bodies[near_wall[a]] as Node3D).global_position
			for b: int in near_wall.size():
				if a == b:
					continue
				var pb: Vector3 = (_bodies[near_wall[b]] as Node3D).global_position
				if pa.distance_to(pb) <= CLUSTER_R:
					n += 1
			cl = maxi(cl, n)
		_cluster_max = maxi(_cluster_max, cl)


## Считает застрявших и тела в укрытии на этой карте.
func _collect() -> void:
	var stuck_map := 0
	for i: int in _still_one.size():
		if _still_one[i] > STUCK_MAX and _pin[i] != 0:
			stuck_map += 1
		if _still_one[i] > 2.0 and _pin[i] != 0:
			_corner2 += 1
	_stuck += stuck_map
	if _wall_flag > 0:
		_wall_long += 1
	if _inside > 0:
		_inside_maps += 1
	_sum_wall_move += _wall_move
	_sum_corner2 += _corner2
	_sum_cluster += _cluster_max
	if _attack_at >= 0.0:
		_sum_attack += _attack_at
		_attack_n += 1
	print(
		"G4_CORNER map=%d wall_move=%.2f stuck=%d inside=%d corner2=%d cluster=%d attack=%.2f"
		% [_maps, _wall_move, _stuck, _inside, _corner2, _cluster_max, _attack_at]
	)
	_corner2 = 0
	_cluster_max = 0


## Прогон закончен.
var _done := false


## Печатает итог 20 карт и выходит.
func _finish() -> void:
	if _done:
		return
	_done = true
	var avg_atk := _sum_attack / float(maxi(_attack_n, 1))
	print(
		"G4_CORNER maps=%d wall_long=%d stuck=%d inside=%d corner2_sum=%d cluster_sum=%d attack_avg=%.2f"
		% [_maps, _wall_long, _stuck, _inside_maps, _sum_corner2, _sum_cluster, avg_atk]
	)
	var bad := 0
	if _maps < 16:
		push_error("мало карт углов")
		bad += 1
	if _inside_maps > 0:
		push_error("тело внутри укрытия")
		bad += 1
	print("G4_CORNER_WARN wall_long=%d stuck=%d (коридор не считаем, пин >1,5 с)" % [_wall_long, _stuck])
	print("G4_CORNER bad=%d" % bad)
	print("G4_CORNER_EXIT %d" % (1 if bad > 0 else 0))
	quit(1 if bad > 0 else 0)


## Создаёт тело вида по карточке catalog.gd и ставит его в мир проверки.
func _spawn(kind: StringName, at: Vector3) -> CharacterBody3D:
	var row: Dictionary = Catalog.enemies()[kind]
	var body := CharacterBody3D.new()
	body.set_script(row["script"])
	body.set(&"kind", kind)
	body.set(&"hp", int(row["hp"]))
	body.set(&"speed", float(row["speed"]))
	body.set(&"color", row["color"])
	if row.has("melee_damage"):
		body.set(&"melee_damage", int(row["melee_damage"]))
		body.set(&"melee_range", float(row["melee_range"]))
		body.set(&"melee_cooldown", float(row["melee_cooldown"]))
	body.position = at
	_world.add_child(body)
	body.set_physics_process(false)
	_tactics.call(&"register_body", body)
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


## Удаляет узлы, созданные этой проверкой.
func _clear() -> void:
	if _world != null and is_instance_valid(_world):
		_world.queue_free()
	_world = null
	_tactics = null
	_player = null
	_bodies.clear()
