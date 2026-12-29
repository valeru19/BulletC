## Дальние обходят стену; 10 кодов × 3 объекта и широкие роли в коридоре: стояния дольше 1,5 с нет.
## Проверка, в игру не входит. Зовётся без окна. Читает scripts/data/config.gd, scripts/world/tactics/tactics.gd, scripts/world/room/room_shape.gd, scripts/world/room/layout.gd.
## Док: docs/ENEMIES.md
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает tactics.gd.
const TacticsScript := preload("res://scripts/world/tactics/tactics.gd")
## Подключает room_shape.gd.
const RoomShape := preload("res://scripts/world/room/room_shape.gd")
## Подключает layout.gd.
const Layout := preload("res://scripts/world/room/layout.gd")

## Коды операции живого прогона.
const SEEDS := 10
## Служебное поле стенда проверки.
const FRAMES := 150
## Порог застревания, секунды.
const STUCK_S := 1.5

## Шаг прогона.
var _phase := 0
## Число ошибок.
var _bad := 0
## Тактика стенда.
var _tactics: Node
## Герой стенда.
var _player: Node3D
## Тела противника.
var _bodies: Array[Node3D] = []
## Служебное поле стенда проверки.
var _frames := 0


## Кадр 0 ставит стену; 80 кадров хода; затем комнаты и широкие роли.
func _process(_delta: float) -> bool:
	if _phase == 0:
		_boot_wall()
		_phase = 1
		return false
	if _phase == 1:
		_tick_wall()
		_frames += 1
		if _frames < 80:
			return false
		_score_wall()
		_phase = 2
		return false
	if _phase == 2:
		# Было: RoomShape.make старых форм. Стало: Layout.make_arena новой геометрии и широкие роли в коридоре.
		# Причина: геометрия комнат и просвет стен, не клеток.
		_bad += _rooms()
		_bad += _wide_kinds()
		print("OBSTACLE_NAV stuck=rooms bad=%d far=%s" % [_bad, str(Config.NAV_FAR)])
		print("OBSTACLE_NAV bad=%d" % _bad)
		if _bad != 0:
			quit(1)
		else:
			print("OBSTACLE_NAV_EXIT 0")
			quit(0)
		return true
	return true


## Шаг тактики и сдвиг тел к goal не больше 0,6 м.
func _tick_wall() -> void:
	_tactics.call(&"step")
	for body: Node3D in _bodies:
		_tactics.call(&"repath", body)
		var posted: Variant = _tactics.call(&"goal", body)
		if not (posted is Vector3):
			continue
		var dest: Vector3 = posted
		dest.y = 0.0
		var step := dest - body.global_position
		step.y = 0.0
		if step.length() > 0.05:
			body.global_position += step.limit_length(0.6)


## Доля тел с z меньше 2 после обхода стены; при доле от 0,01 увеличивает _bad.
func _score_wall() -> void:
	var stuck := 0
	for body: Node3D in _bodies:
		if body.global_position.z < 2.0:
			stuck += 1
	var rate := float(stuck) / 20.0
	print("OBSTACLE_NAV stuck=%.3f far=%s" % [rate, str(Config.NAV_FAR)])
	if rate >= 0.01:
		_bad += 1
		push_error("застряло слишком много: %.3f" % rate)


## Тактика, игрок на z=12, три клетки стены на z=4, 20 бегунов на z=−8.
func _boot_wall() -> void:
	_tactics = Node.new()
	_tactics.set_script(TacticsScript)
	root.add_child(_tactics)
	_tactics.set_process(false)
	_tactics.call(&"bind", {"radius": 16, "blocked": {}})
	_player = Node3D.new()
	root.add_child(_player)
	_player.global_position = Vector3(0.0, 0.0, 12.0)
	_tactics.call(&"set_player", _player)
	_tactics.call(&"block_at", Vector3(0.0, 0.0, 4.0))
	_tactics.call(&"block_at", Vector3(2.0, 0.0, 4.0))
	_tactics.call(&"block_at", Vector3(-2.0, 0.0, 4.0))
	for i: int in 20:
		var body := Node3D.new()
		body.set_meta(&"hp", 10)
		body.set_meta(&"kind", &"runner")
		root.add_child(body)
		body.global_position = Vector3(float(i % 5) * 1.2 - 2.4, 0.0, -8.0)
		_tactics.call(&"register_body", body)
		_bodies.append(body)


## 10 кодов × 3 объекта: бегуны из дверей противника не стоят дольше STUCK_S.
func _rooms() -> int:
	var bad := 0
	for biome: int in 3:
		for seed: int in SEEDS:
			var rng := RandomNumberGenerator.new()
			rng.seed = 11 + seed * 17 + biome * 1009
			var built: Dictionary = Layout.make_arena(rng, biome, Config.ARENA_SIZE_SMALL, 2)
			if _one_built(built, &"runner"):
				bad += 1
				push_error(
					"застревание %s seed=%d" % [String(built.get("archetype", &"")), seed]
				)
	print("OBSTACLE_NAV rooms_fail=%d" % bad)
	return bad


## Громила, щит, таран и командир на складе и в цехе проходят коридор без стояния STUCK_S.
func _wide_kinds() -> int:
	var bad := 0
	for kind: StringName in [&"brute", &"shield", &"ram", &"commander"]:
		for biome: int in [0, 1]:
			var rng := RandomNumberGenerator.new()
			rng.seed = 90 + biome * 13 + str(kind).hash()
			var built: Dictionary = Layout.make_arena(
				rng, biome, Config.ARENA_SIZE_SMALL, 2, Layout.ROOM_COMBAT, rng
			)
			if biome == 1:
				rng.seed = 91
				built = Layout.make_arena(rng, 1, Config.ARENA_SIZE_SMALL, 2)
			if _one_built(built, kind):
				bad += 1
				push_error("коридор %s biome=%d" % [String(kind), biome])
	return bad


## FRAMES шагов: тела вида kind идут к goal; стояние дальше 3 м от игрока дольше STUCK_S возвращает истину.
func _one_built(built: Dictionary, kind: StringName) -> bool:
	var mask: Dictionary = built.get("mask", { })
	var cores: Dictionary = built.get("cores", { })
	if mask.is_empty():
		return false
	var world := Node3D.new()
	root.add_child(world)
	var tactics := Node.new()
	tactics.set_script(TacticsScript)
	world.add_child(tactics)
	tactics.set_process(false)
	var span := maxi(14, int(built.get("span", 14)))
	tactics.call(
		&"bind",
		{
			"radius": span,
			"span": span,
			"mask": mask,
			"cores": cores,
			"corridor_walls": built.get("corridor_walls", []),
		}
	)
	var player := Node3D.new()
	world.add_child(player)
	var p: Dictionary = built.get("player", { "x": 0, "z": 0 })
	var pcell := Vector2i(int(p.get("x", 0)), int(p.get("z", 0)))
	if not mask.has(pcell):
		pcell = mask.keys()[0]
	player.global_position = RoomShape.world_cell(pcell, 0.9)
	tactics.call(&"set_player", player)
	var bodies: Array[Node3D] = []
	var still: PackedFloat32Array = PackedFloat32Array()
	for door: Dictionary in built.get("enemy_doors", []):
		var cell := Vector2i(int(door.get("x", 0)), int(door.get("z", 0)))
		match StringName(door.get("wall", &"n")):
			&"s":
				cell += Vector2i(0, -1)
			&"e":
				cell += Vector2i(-1, 0)
			&"w":
				cell += Vector2i(1, 0)
			_:
				cell += Vector2i(0, 1)
		if not mask.has(cell):
			continue
		var body := Node3D.new()
		body.set_meta(&"hp", 10)
		body.set_meta(&"kind", kind)
		world.add_child(body)
		body.global_position = RoomShape.world_cell(cell, 0.9)
		tactics.call(&"register_body", body)
		bodies.append(body)
		still.append(0.0)
	if bodies.is_empty():
		world.free()
		return false
	var origin := player.global_position
	for _f: int in FRAMES:
		tactics.call(&"step")
		for i: int in bodies.size():
			var body: Node3D = bodies[i]
			var posted: Variant = tactics.call(&"goal", body)
			if not (posted is Vector3):
				continue
			var dest: Vector3 = posted
			dest.y = body.global_position.y
			var before := body.global_position
			var step: Vector3 = dest - before
			step.y = 0.0
			if step.length() > 0.05:
				body.global_position += step.limit_length(0.55)
			var moved := body.global_position.distance_to(before)
			var far := body.global_position.distance_to(origin) > 3.0
			var at_post := dest.distance_to(before) < 0.75
			if at_post or not far:
				still[i] = 0.0
			elif moved < 0.08:
				still[i] += 1.0 / 60.0
			else:
				still[i] = 0.0
	var stuck := false
	for i: int in still.size():
		if still[i] >= STUCK_S:
			stuck = true
	world.free()
	return stuck
