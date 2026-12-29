## Слух выстрела: порог в комнате и за стеной, за двумя стенами тишина, цель с ошибкой spread.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd, catalog.gd, layout.gd, room_shape.gd, room_bench.gd, tactics.gd, player.gd.
## Док: docs/ENEMIES.md.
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

## Число ошибок.
var _bad := 0


## Откладывает прогон на кадр после входа в дерево.
func _init() -> void:
	call_deferred(&"_run")


## Собирает арену, ставит тела в двух комнатах, стреляет и сверяет слух с порогом.
func _run() -> void:
	var built := _map()
	if built.is_empty():
		push_error("нет карты для слуха")
		_bad += 1
		_done()
		return
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	RoomBench.stamp(world, built, false)
	var tactics := Node.new()
	tactics.set_script(TacticsScript)
	world.add_child(tactics)
	tactics.set_process(true)
	var span := maxi(14, int(built.get("span", 14)))
	tactics.call(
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
	var rooms: Array = built.get("rooms", [])
	var halls: Array = built.get("corridors", [])
	var hall: Dictionary = halls[0]
	var ia := clampi(int(hall.get("a", 0)), 0, rooms.size() - 1)
	var ib := clampi(int(hall.get("b", 1)), 0, rooms.size() - 1)
	var player := CharacterBody3D.new()
	player.set_script(PlayerScript)
	player.add_to_group(&"player")
	world.add_child(player)
	player.set_physics_process(false)
	player.set_process(false)
	player.hp = 900
	player.global_position = RoomShape.world_cell(_open(built, rooms[ib]), 0.9)
	tactics.call(&"set_player", player)
	var near: Array = []
	var far: Array = []
	for i: int in 3:
		var at := RoomShape.world_cell(_open(built, rooms[ib]), 0.9)
		at.x += float(i) * 0.5
		near.append(_make(tactics, world, at))
	for i: int in 3:
		var at := RoomShape.world_cell(_open(built, rooms[ia]), 0.9)
		at.x += float(i) * 0.5
		far.append(_make(tactics, world, at))
	tactics.call(&"step")
	var shot := player.global_position
	tactics.call(&"note_player_shot", shot)
	var wall2 := 0
	if rooms.size() >= 3:
		var ic := 0
		for r: int in rooms.size():
			if r != ia and r != ib:
				ic = r
				break
		var extra := _make(tactics, world, RoomShape.world_cell(_open(built, rooms[ic]), 0.9))
		tactics.call(&"note_player_shot", shot)
		var hits: Vector2i = tactics.call(&"_hear_hits", shot, extra.global_position)
		if hits.x + hits.y > Config.HEAR_MAX_HITS:
			if bool(tactics.call(&"heard_known", extra)):
				push_error("за двумя стенами услышали")
				_bad += 1
			wall2 += 1
		extra.queue_free()
	var near_h := 0
	for body: Node3D in near:
		if not bool(tactics.call(&"heard_known", body)):
			push_error("в той же комнате не услышали")
			_bad += 1
			continue
		near_h += 1
		_check_spread(tactics, body, shot)
	var far_h := 0
	var far_quiet := 0
	for body: Node3D in far:
		var can: bool = tactics.call(&"hear_can", shot, body.global_position, Config.HEAR_SHOT_AIR)
		var know: bool = tactics.call(&"heard_known", body)
		if can != know:
			push_error("слух соседней комнаты не совпал с порогом")
			_bad += 1
		if know:
			far_h += 1
			_check_spread(tactics, body, shot)
		else:
			far_quiet += 1
	if near_h < 1:
		push_error("никто в комнате выстрела не услышал")
		_bad += 1
	print(
		"HEARING near=%d far_h=%d far_quiet=%d wall2=%d"
		% [near_h, far_h, far_quiet, wall2]
	)
	world.free()
	_done()


## Точка слуха не дальше spread от выстрела и не совпадает с игроком при большом spread.
func _check_spread(tactics: Node, body: Node3D, shot: Vector3) -> void:
	var mem: Dictionary = tactics.call(&"memory_of", body)
	var heard: Vector3 = mem.get("pos", Vector3.ZERO)
	var spr := float(mem.get("spread", 0.0))
	if heard.distance_to(shot) > spr + 0.35:
		push_error("ошибка слуха больше spread")
		_bad += 1
	if spr >= 0.5 and heard.distance_to(shot) < 0.02:
		push_error("цель слуха совпала с игроком")
		_bad += 1


## Ищет арену склада с двумя комнатами и коридором среди 80 кодов.
func _map() -> Dictionary:
	for code: int in 80:
		var rng := RandomNumberGenerator.new()
		rng.seed = code * 17 + 11
		var built: Dictionary = Layout.make_arena(rng, 0, Config.ARENA_SIZE_SMALL, 2)
		var rooms: Array = built.get("rooms", [])
		var halls: Array = built.get("corridors", [])
		if rooms.size() < 2 or halls.is_empty():
			continue
		return built
	return {}


## Клетка центра комнаты, если она в маске; иначе первая клетка маски.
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


## Создаёт боевика в at и регистрирует его в тактике.
func _make(tactics: Node, world: Node3D, at: Vector3) -> CharacterBody3D:
	var row: Dictionary = Catalog.enemies()[&"runner"]
	var body := CharacterBody3D.new()
	body.set_script(row["script"])
	body.set(&"kind", &"runner")
	body.set(&"hp", 30)
	body.set(&"speed", float(row["speed"]))
	body.position = at
	world.add_child(body)
	body.set_physics_process(false)
	tactics.call(&"register_body", body)
	return body


## Печатает HEARING bad и выходит с кодом по числу ошибок.
func _done() -> void:
	print("HEARING bad=%d" % _bad)
	print("HEARING_EXIT %d" % (1 if _bad > 0 else 0))
	quit(1 if _bad > 0 else 0)
