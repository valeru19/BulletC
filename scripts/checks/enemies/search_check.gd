## F3: без знания контактные обходят соседние комнаты; дальние остаются и ходят сектором.
## Проверка, в игру не входит. Читает tactics.gd, layout.gd. Эталон fsm_trace не трогает.
## Док: docs/ENEMIES.md
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает catalog.gd (карточки противника).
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
## Подключает steer.gd.
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")

## Число ошибок.
var _bad := 0
## Шаг прогона.
var _phase := 0
## Мир стенда.
var _world: Node3D
## Тактика стенда.
var _tactics: Node
## Герой в дальней комнате, не смежной со спавном.
var _player: CharacterBody3D
## Два боевика и стрелок.
var _runners: Array = []
## Стрелок остаётся в своей комнате.
var _shooter: CharacterBody3D
## Прошедшее время.
var _elapsed := 0.0
## Зона спавна.
var _home := -1
## Зона соседа.
var _next := -1
## Боевик побывал в соседней комнате.
var _visited := false
## Стрелок вышел из своей комнаты.
var _shot_left := false
## Прошлые позиции для покоя.
var _last: Array = []
## Сколько времени почти стояли.
var _still := 0.0


func _init() -> void:
	Engine.time_scale = 8.0


func _process(_delta: float) -> bool:
	if _phase != 0:
		return false
	if not _boot():
		print("SEARCH_EXIT 1")
		quit(1)
		return true
	_phase = 1
	return false


func _physics_process(delta: float) -> bool:
	if _phase != 1:
		return false
	_elapsed += delta
	_tactics.call(&"_tick_sense", delta)
	_tactics.call(&"_tick_nav", delta)
	if Engine.get_physics_frames() % 4 == 0:
		_tactics.call(&"step")
	var bodies: Array = _runners.duplicate()
	bodies.append(_shooter)
	for i: int in bodies.size():
		var body: CharacterBody3D = bodies[i]
		if body.has_method(&"_physics_process"):
			body._physics_process(delta)
		if i < _last.size() and body.global_position.distance_to(_last[i] as Vector3) < 0.04:
			_still += delta
		if i < _last.size():
			_last[i] = body.global_position
	for body: Variant in _runners:
		var z := int(_tactics.call(&"_zone_at", (body as Node3D).global_position))
		if z == _next:
			_visited = true
	var sz := int(_tactics.call(&"_zone_at", _shooter.global_position))
	if sz == int(_tactics.call(&"_zone_at", _player.global_position)) and not Steer.in_corridor(_shooter):
		_shot_left = true
	if _elapsed < 16.0:
		return false
	if not _visited:
		push_error("контактные не зашли в соседнюю комнату")
		_bad += 1
	if _shot_left:
		push_error("стрелок дошёл до комнаты игрока без знания")
		_bad += 1
	if _still > 40.0:
		push_error("слишком долго стоят still=%.2f" % _still)
		_bad += 1
	print("SEARCH visited=%s shot_left=%s still=%.2f" % [str(_visited), str(_shot_left), _still])
	_world.free()
	print("SEARCH bad=%d" % _bad)
	print("SEARCH_EXIT %d" % (1 if _bad > 0 else 0))
	quit(1 if _bad > 0 else 0)
	_phase = 2
	return true


## Три комнаты: игрок в C, свои в A. Смежности нет, сигнала нет.
func _boot() -> bool:
	var built := _map()
	if built.is_empty():
		push_error("нет карты A–B–C для поиска")
		_bad += 1
		return false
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
	var chain: PackedInt32Array = built.get("chain", PackedInt32Array())
	var rooms: Array = built.get("rooms", [])
	var ia := chain[0]
	var ib := chain[1]
	var ic := chain[2]
	_player = CharacterBody3D.new()
	_player.set_script(PlayerScript)
	_player.add_to_group(&"player")
	_world.add_child(_player)
	_player.set_physics_process(false)
	_player.set_process(false)
	_player.hp = 900
	_player.global_position = RoomShape.world_cell(_open(built, rooms[ic]), 0.9)
	_tactics.call(&"set_player", _player)
	var home_at := RoomShape.world_cell(_open(built, rooms[ia]), 0.9)
	_home = int(_tactics.call(&"_zone_at", home_at))
	_next = int(_tactics.call(&"_zone_at", RoomShape.world_cell(_open(built, rooms[ib]), 0.9)))
	_runners.append(_make(&"runner", home_at + Vector3(0.5, 0.0, 0.0)))
	_runners.append(_make(&"runner", home_at + Vector3(-0.5, 0.0, 0.4)))
	_shooter = _make(&"shooter", home_at + Vector3(0.0, 0.0, -0.6))
	_last.append(_runners[0].global_position)
	_last.append(_runners[1].global_position)
	_last.append(_shooter.global_position)
	_tactics.call(&"step")
	if bool(_tactics.call(&"knows_player", _runners[0])):
		push_error("дальняя комната не должна знать позицию")
		_bad += 1
		return false
	return true


func _make(kind: StringName, at: Vector3) -> CharacterBody3D:
	var row: Dictionary = Catalog.enemies()[kind]
	var body := CharacterBody3D.new()
	body.set_script(row["script"])
	body.set(&"kind", kind)
	body.set(&"hp", int(row["hp"]))
	body.set(&"speed", float(row["speed"]))
	if row.has("fire_interval"):
		body.set(&"fire_range", float(row["fire_range"]))
		body.set(&"fire_interval", float(row["fire_interval"]))
		body.set(&"hunt_interval", float(row["hunt_interval"]))
		body.set(&"shot_damage", int(row["shot_damage"]))
		body.set(&"retarget_interval", float(row["retarget_interval"]))
	body.position = at
	_world.add_child(body)
	body.set_physics_process(false)
	_tactics.call(&"register_body", body)
	return body


func _map() -> Dictionary:
	for code: int in 120:
		var rng := RandomNumberGenerator.new()
		rng.seed = code * 19 + 3
		var built: Dictionary = Layout.make_arena(rng, 0, Config.ARENA_SIZE_SMALL, 2)
		var rooms: Array = built.get("rooms", [])
		var halls: Array = built.get("corridors", [])
		if rooms.size() < 3 or halls.size() < 2:
			continue
		var chain := _line(rooms.size(), halls)
		if chain.size() < 3:
			continue
		built["chain"] = chain
		return built
	return {}


func _line(n: int, halls: Array) -> PackedInt32Array:
	var adj: Dictionary = {}
	for i: int in n:
		adj[i] = []
	for hall: Dictionary in halls:
		var a := int(hall.get("a", -1))
		var b := int(hall.get("b", -1))
		if a < 0 or b < 0 or a >= n or b >= n:
			continue
		(adj[a] as Array).append(b)
		(adj[b] as Array).append(a)
	for start: int in n:
		if (adj[start] as Array).is_empty():
			continue
		var prev := -1
		var cur := start
		var walk: PackedInt32Array = PackedInt32Array()
		walk.append(cur)
		while walk.size() < 3:
			var nxt := -1
			for hop: Variant in adj[cur]:
				var h := int(hop)
				if h == prev:
					continue
				nxt = h
				break
			if nxt < 0:
				break
			walk.append(nxt)
			prev = cur
			cur = nxt
		if walk.size() >= 3:
			return walk
	return PackedInt32Array()


func _open(built: Dictionary, room: Dictionary) -> Vector2i:
	var mask: Dictionary = built.get("mask", { })
	var cell := Vector2i(
		int(room.get("x", 0)) + int(room.get("w", 4)) / 2,
		int(room.get("y", 0)) + int(room.get("h", 4)) / 2
	)
	if mask.has(cell):
		return cell
	for key: Variant in mask.keys():
		if key is Vector2i:
			return key
	return cell
