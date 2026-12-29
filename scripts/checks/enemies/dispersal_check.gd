## Без знания шесть боевиков расходятся по комнате: не в углу, не кучей, ходят.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd, catalog.gd, layout.gd, room_shape.gd, room_bench.gd, tactics.gd, player.gd, steer.gd.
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
## Подключает steer.gd (ход и взгляд противника).
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")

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
## Тела противника.
var _bodies: Array = []
## Прошедшее время стенда.
var _elapsed := 0.0
## Насколько тела сдвинулись.
var _moved := 0.0
## Сколько тел ещё живо.
var _alive := 0.0
## Прошлые позиции тел.
var _last: Array = []
var _goals0: Array[Vector3] = []


## Ускоряет время стенда.
func _init() -> void:
	Engine.time_scale = 8.0


## Собирает сцену один раз и переходит к физическому прогону.
func _process(_delta: float) -> bool:
	if _phase != 0:
		return false
	_boot()
	_phase = 1
	return false


## 6 с тикает тела и считает ход; затем сверяет углы, зазор постов и долю движения.
func _physics_process(delta: float) -> bool:
	if _phase != 1:
		return false
	_elapsed += delta
	_tactics.call(&"_tick_sense", delta)
	_tactics.call(&"_tick_nav", delta)
	if Engine.get_physics_frames() % 4 == 0:
		_tactics.call(&"step")
	for i: int in _bodies.size():
		var body: CharacterBody3D = _bodies[i]
		if body.has_method(&"_physics_process"):
			body._physics_process(delta)
		_alive += delta
		var here := body.global_position
		if here.distance_to(_last[i] as Vector3) > 0.04:
			_moved += delta
		_last[i] = here
	if _elapsed < 6.0:
		return false
	var zone := -1
	if _bodies.size() > 0 and is_instance_valid(_bodies[0]):
		zone = int(_tactics.call(&"_zone_at", (_bodies[0] as Node3D).global_position))
	var raw: Array = _tactics.call(&"patrol_posts", zone)
	var goals: Array[Vector3] = []
	for item: Variant in raw:
		if item is Vector3:
			goals.append(item as Vector3)
	var corner := 0
	var know := 0
	for i: int in _bodies.size():
		var body: CharacterBody3D = _bodies[i]
		if bool(_tactics.call(&"heard_known", body)):
			know += 1
		if _in_corner(body):
			corner += 1
	var close := 0
	for i: int in goals.size():
		for j: int in range(i + 1, goals.size()):
			if goals[i].distance_to(goals[j]) + 0.001 < Config.MEM_POST_GAP:
				close += 1
	var move_share := 0.0
	if _alive > 0.01:
		move_share = _moved / _alive
	if corner > 0:
		push_error("в углу %d" % corner)
		_bad += 1
	if close > 2:
		push_error("посты ближе 3 м: %d пар" % close)
		_bad += 1
	if move_share < 0.15:
		push_error("не патрулируют move=%.2f" % move_share)
		_bad += 1
	print("DISPERSAL move=%.2f corner=%d close=%d know=%d" % [move_share, corner, close, know])
	_world.free()
	print("DISPERSAL bad=%d" % _bad)
	print("DISPERSAL_EXIT %d" % (1 if _bad > 0 else 0))
	quit(1 if _bad > 0 else 0)
	_phase = 2
	return true


## Собирает арену, игрока в дальней комнате и шесть боевиков без знания.
func _boot() -> void:
	var built := {}
	for code: int in 80:
		var rng := RandomNumberGenerator.new()
		rng.seed = 8 * 17 + 11 + code
		built = Layout.make_arena(rng, 0, Config.ARENA_SIZE_SMALL, 2)
		if (built.get("rooms", []) as Array).size() >= 3:
			break
	_world = Node3D.new()
	root.add_child(_world)
	current_scene = _world
	RoomBench.stamp(_world, built, false)
	_tactics = Node.new()
	_tactics.set_script(TacticsScript)
	_world.add_child(_tactics)
	_tactics.set_process(false)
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
	var rooms: Array = built.get("rooms", [])
	var halls: Array = built.get("corridors", [])
	var ia := 0
	var ib := mini(2, rooms.size() - 1)
	if not halls.is_empty():
		ia = clampi(int(halls[0].get("a", 0)), 0, rooms.size() - 1)
		var mid := clampi(int(halls[0].get("b", 1)), 0, rooms.size() - 1)
		ib = ia
		for hall: Dictionary in halls:
			var a := int(hall.get("a", -1))
			var b := int(hall.get("b", -1))
			if a != ia and a != mid and a >= 0:
				ib = a
				break
			if b != ia and b != mid and b >= 0:
				ib = b
				break
		if ib == ia:
			ib = mid
	_player = CharacterBody3D.new()
	_player.set_script(PlayerScript)
	_player.add_to_group(&"player")
	_world.add_child(_player)
	_player.set_physics_process(false)
	_player.set_process(false)
	_player.hp = 900
	_player.global_position = RoomShape.world_cell(_mid(built, rooms[ib]), 0.9)
	_tactics.call(&"set_player", _player)
	for i: int in 6:
		var at := RoomShape.world_cell(_mid(built, rooms[ia]), 0.9)
		at.x += float(i % 3) * 0.55
		at.z += float(i / 3) * 0.55
		_bodies.append(_make(at))
		_last.append(at)
	_tactics.call(&"step")


## Создаёт боевика в at и регистрирует его в тактике.
func _make(at: Vector3) -> CharacterBody3D:
	var row: Dictionary = Catalog.enemies()[&"runner"]
	var body := CharacterBody3D.new()
	body.set_script(row["script"])
	body.set(&"kind", &"runner")
	body.set(&"hp", 30)
	body.set(&"speed", float(row["speed"]))
	body.position = at
	_world.add_child(body)
	body.set_physics_process(false)
	_tactics.call(&"register_body", body)
	return body


## Клетка центра комнаты, если она в маске; иначе первая клетка маски.
func _mid(built: Dictionary, room: Dictionary) -> Vector2i:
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


## Тело в углу карты пути; в коридоре угол не считается.
func _in_corner(body: CharacterBody3D) -> bool:
	if Steer.in_corridor(body):
		return false
	var nav: Variant = _tactics.call(&"nav_field")
	if nav == null or not nav.has_method(&"is_corner"):
		return false
	return bool(nav.is_corner(body.global_position))
