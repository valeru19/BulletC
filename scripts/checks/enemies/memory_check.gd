## После выстрела тело идёт к точке слуха; через 10 с уверенность ниже MEM_CONF_MIN и патруль.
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

## Шаг физики стенда.
const STEP := 1.0 / 60.0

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
## Тело.
var _body: CharacterBody3D
## Прошедшее время стенда.
var _elapsed := 0.0
## Служебное поле стенда проверки.
var _went := false
## Сколько услышали.
var _heard: Vector3 = Vector3.ZERO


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


## 10,2 с тикает слух, путь и тело; сверяет ход к точке слуха и спад уверенности.
func _physics_process(delta: float) -> bool:
	if _phase != 1:
		return false
	_elapsed += delta
	if _tactics != null:
		_tactics.call(&"_tick_sense", delta)
		_tactics.call(&"_tick_nav", delta)
		if Engine.get_physics_frames() % 4 == 0:
			_tactics.call(&"step")
	if _body != null and _body.has_method(&"_physics_process"):
		_body._physics_process(delta)
	if _elapsed > 0.4 and _elapsed < 6.0:
		if _heard.y < 9000.0:
			var posted: Variant = _tactics.call(&"goal", _body)
			if posted is Vector3:
				var g := posted as Vector3
				if g.distance_to(_heard) < g.distance_to(_player.global_position):
					_went = true
			if _body.global_position.distance_to(_heard) + 0.4 < _body.global_position.distance_to(_player.global_position):
				_went = true
	if _elapsed < 10.2:
		return false
	var mem: Dictionary = _tactics.call(&"memory_of", _body)
	var conf := float(mem.get("confidence", 1.0))
	if conf >= Config.MEM_CONF_MIN:
		push_error("уверенность после 10 с %.2f" % conf)
		_bad += 1
	if bool(_tactics.call(&"heard_known", _body)):
		push_error("через 10 с всё ещё идёт к last_known")
		_bad += 1
	if not _went:
		push_error("после выстрела не шёл к точке слуха")
		_bad += 1
	print("MEMORY conf=%.2f went=%s" % [conf, str(_went)])
	if _world != null:
		_world.free()
	print("MEMORY bad=%d" % _bad)
	print("MEMORY_EXIT %d" % (1 if _bad > 0 else 0))
	quit(1 if _bad > 0 else 0)
	_phase = 2
	return true


## Собирает арену, игрока и боевика, затем отмечает выстрел игрока.
func _boot() -> void:
	var built := {}
	for code: int in 40:
		var rng := RandomNumberGenerator.new()
		rng.seed = 31 + code * 9
		built = Layout.make_arena(rng, 0, Config.ARENA_SIZE_SMALL, 2)
		if (built.get("rooms", []) as Array).size() >= 2:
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
	_player = CharacterBody3D.new()
	_player.set_script(PlayerScript)
	_player.add_to_group(&"player")
	_world.add_child(_player)
	_player.set_physics_process(false)
	_player.set_process(false)
	_player.hp = 900
	var ib := 1 if rooms.size() > 1 else 0
	_player.global_position = RoomShape.world_cell(_mid(built, rooms[ib]), 0.9)
	_tactics.call(&"set_player", _player)
	var row: Dictionary = Catalog.enemies()[&"runner"]
	_body = CharacterBody3D.new()
	_body.set_script(row["script"])
	_body.set(&"kind", &"runner")
	_body.set(&"hp", 30)
	_body.set(&"speed", float(row["speed"]))
	_body.position = RoomShape.world_cell(_mid(built, rooms[0]), 0.9) + Vector3(1.2, 0, 0)
	_world.add_child(_body)
	_body.set_physics_process(false)
	_tactics.call(&"register_body", _body)
	_tactics.call(&"step")
	var shot_at := _player.global_position
	_tactics.call(&"note_player_shot", shot_at)
	_heard = _tactics.call(&"heard_at", _body) as Vector3
	## Игрок уходит: иначе LOS каждый кадр держит confidence=1.
	_player.global_position = Vector3(80.0, 0.9, 80.0)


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
