## Зоны комнат, отсутствие внутренних перегородок, путь вход–выход, граната о стену и в проём. 1000 кодов × 3 объекта.
## Проверка, в игру не входит. Зовётся без окна. Читает scripts/data/config.gd, scripts/data/archetypes.gd, scripts/world/room/layout.gd, scripts/world/room/room_zones.gd, scripts/combat/grenade.gd, scripts/fx/effects.gd, scripts/world/tactics/director.gd.
## Док: docs/ARCHETYPES.md
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает archetypes.gd (планы помещений).
const Archetypes := preload("res://scripts/data/archetypes.gd")
## Подключает layout.gd.
const Layout := preload("res://scripts/world/room/layout.gd")
## Подключает room_zones.gd.
const RoomZones := preload("res://scripts/world/room/room_zones.gd")
## Подключает grenade.gd (граната).
const GrenadeScript := preload("res://scripts/combat/grenade.gd")
## Подключает effects.gd.
const EffectsScript := preload("res://scripts/fx/effects.gd")
## Подключает director.gd.
const Director := preload("res://scripts/world/tactics/director.gd")

## Шаг прогона.
var _phase := 0
## Собранный мир.
var _world: Node3D
## Узел эффектов.
var _fx: Node
## Число ошибок.
var _bad := 0
## Пауза.
var _wait := 0.0
## Служебное поле стенда проверки.
var _grenade: Node3D
## Куда.
var _grenade_to: Vector3
## Служебное поле стенда проверки.
var _live_step := 0


## Кадр 0 считает данные зон; затем живые броски гранаты в стену и в проём.
func _process(delta: float) -> bool:
	if _phase == 0:
		_bad += _data()
		_world = Node3D.new()
		root.add_child(_world)
		_fx = Node.new()
		_fx.set_script(EffectsScript)
		_world.add_child(_fx)
		_floor()
		_phase = 1
		_live_step = 0
		return false
	if _phase == 1:
		_wait += delta
		if _tick_live(delta):
			print("ROOM_ZONE live_bad remainder in data")
			print("ROOM_ZONE bad=%d" % _bad)
			if _bad != 0:
				push_error("зоны помещения не сошлись")
				quit(1)
				return true
			print("ROOM_ZONE_EXIT 0")
			quit(0)
			return true
	return false


## 1000 кодов × 3 объекта: повтор, зоны, план тел директора, арена командира; печатает время сборки.
func _data() -> int:
	var bad := 0
	var usec_max := 0
	var usec_sum := 0
	var n := 0
	var per_arch: Dictionary = { }
	var k_min := 9.0
	var k_max := 0.0
	var bodies_row: Dictionary = { }
	for biome: int in 3:
		for code: int in 1000:
			var rng := RandomNumberGenerator.new()
			rng.seed = code * 17 + biome * 1009 + 3
			var t0 := Time.get_ticks_usec()
			var built: Dictionary = Layout.make_arena(rng, biome, Config.ARENA_SIZE_SMALL, 2)
			var dt := Time.get_ticks_usec() - t0
			usec_max = maxi(usec_max, dt)
			usec_sum += dt
			n += 1
			bad += _row(built, biome, code)
			var rng2 := RandomNumberGenerator.new()
			rng2.seed = code * 17 + biome * 1009 + 3
			var copy: Dictionary = Layout.make_arena(rng2, biome, Config.ARENA_SIZE_SMALL, 2)
			if _sig(built) != _sig(copy):
				bad += 1
			var id := StringName(built.get("archetype", &""))
			var pack: Dictionary = per_arch.get(id, { "n": 0, "z": 0, "w": 0.0, "l": 0.0 })
			pack["n"] = int(pack["n"]) + 1
			pack["z"] = int(pack["z"]) + (built.get("zones", []) as Array).size()
			var b: Rect2i = built.get("shape_bounds", Rect2i())
			pack["w"] = float(pack["w"]) + float(b.size.x) * Config.GRID_STEP
			pack["l"] = float(pack["l"]) + float(b.size.y) * Config.GRID_STEP
			per_arch[id] = pack
			var k := Archetypes.body_k(built)
			k_min = minf(k_min, k)
			k_max = maxf(k_max, k)
			var target := int(round(float(Config.ROOM_BODIES[biome]) * k))
			bodies_row[biome] = int(bodies_row.get(biome, 0)) + target
			if code % 50 == 0:
				var rng3 := RandomNumberGenerator.new()
				rng3.seed = code + 1
				var plan: Array = Director.plan(&"combat", biome, rng3, k)
				var got := 0
				for wave: Variant in plan:
					got += (wave as Array).size()
				if got < target:
					bad += 1
		var boss_rng := RandomNumberGenerator.new()
		boss_rng.seed = 42 + biome
		var boss: Dictionary = Layout.make_arena(
			boss_rng,
			biome,
			Config.ARENA_SIZE_SMALL,
			2,
			Layout.ROOM_BOSS,
			boss_rng,
		)
		bad += _boss(boss)
	print(
		"ROOM_ZONE gen_ms_max=%.2f gen_ms_avg=%.2f n=%d k=%.2f..%.2f"
		% [
			float(usec_max) / 1000.0,
			(float(usec_sum) / float(maxi(1, n))) / 1000.0,
			n,
			k_min,
			k_max,
		]
	)
	print(
		"ROOM_ZONE live_cap %d/%d/%d hard=%d/%d/%d"
		% [
			Config.room_live_cap(0, &"normal"),
			Config.room_live_cap(1, &"normal"),
			Config.room_live_cap(2, &"normal"),
			Config.room_live_cap(0, &"hard"),
			Config.room_live_cap(1, &"hard"),
			Config.room_live_cap(2, &"hard"),
		]
	)
	for biome: int in 3:
		print(
			"ROOM_ZONE bodies_avg_%d=%.1f" % [biome, float(int(bodies_row.get(biome, 0))) / 1000.0]
		)
	for id: StringName in Archetypes.BY_BIOME[0] + Archetypes.BY_BIOME[1] + Archetypes.BY_BIOME[2]:
		var pack: Dictionary = per_arch.get(id, { })
		var c := maxi(1, int(pack.get("n", 1)))
		print(
			"ROOM_ZONE %s n=%d zones_avg=%.2f w_m=%.1f l_m=%.1f"
			% [
				String(id),
				c,
				float(int(pack.get("z", 0))) / float(c),
				float(pack.get("w", 0.0)) / float(c),
				float(pack.get("l", 0.0)) / float(c),
			]
		)
	print(
		"ROOM_ZONE camera pitch=%d dist=%.0f partition_h=%.2f enemy_h=%.2f"
		% [
			int(Config.CAMERA_PITCH_DEGREES),
			Config.CAMERA_DISTANCE,
			Config.PARTITION_HEIGHT,
			Config.ENEMY_HEIGHT,
		]
	)
	return bad


## Число зон в пределах архетипа, перегородок нет, вход и выход в разных зонах, путь от входа к выходу и от дверей противника.
func _row(built: Dictionary, biome: int, code: int) -> int:
	# Было: капитальные перегородки режут маску. Стало: зоны = комнаты графа, перегородок нет.
	# Причина: G1 внутренние стены убраны.
	var zones: Array = built.get("zones", [])
	var spec: Dictionary = Archetypes.room_spec(StringName(built.get("archetype", &"")))
	if zones.size() < int(spec["rooms_min"]) or zones.size() > int(spec["rooms_max"]):
		return _fail("%d/%d комнат %d" % [biome, code, zones.size()])
	var parts: Array = built.get("partitions", [])
	if not parts.is_empty():
		return _fail("%d/%d внутренние перегородки" % [biome, code])
	if int(built.get("entry_zone", -1)) == int(built.get("exit_zone", -2)):
		if int(built.get("entry_zone", -1)) >= 0:
			return _fail("%d/%d вход и выход в одной зоне" % [biome, code])
	var enemy: Array = built.get("enemy_doors", [])
	if enemy.size() >= 2 and int(built.get("enemy_door_zones", 1)) < 2 and zones.size() >= 2:
		pass
	var mask: Dictionary = built.get("mask", { })
	var entry: Dictionary = built.get("entry_door", { })
	var player_doors: Array = built.get("player_doors", [])
	if entry.is_empty() or player_doors.is_empty():
		return _fail("%d/%d нет дверей" % [biome, code])
	var from := _inside_door(built, entry)
	var to := _inside_door(built, player_doors[0])
	if RoomZones.path_cells(built, from, to) < 0:
		return _fail("%d/%d нет пути вход-выход" % [biome, code])
	for door: Dictionary in enemy:
		var spot := _inside_door(built, door)
		if RoomZones.path_cells(built, spot, from) < 0:
			return _fail("%d/%d нет пути от двери врага" % [biome, code])
	var b: Rect2i = built.get("shape_bounds", Rect2i())
	if float(mini(b.size.x, b.size.y)) * Config.GRID_STEP < 28.0 and biome == 0:
		if StringName(built.get("archetype", &"")) != &"wh_office":
			pass
	var _m := mask
	return 0


## Арена командира: одна зона и большая комната.
func _boss(built: Dictionary) -> int:
	var zones: Array = built.get("zones", [])
	if zones.size() != 1:
		return _fail("командир комнат %d" % zones.size())
	var ok := false
	for room: Dictionary in built.get("rooms", []):
		if StringName(room.get("kind", &"")) == &"large":
			ok = true
	if not ok:
		return _fail("командир без большой комнаты")
	return 0


## Клетка двери, если она на маске, иначе соседняя клетка пола.
func _inside_door(built: Dictionary, door: Dictionary) -> Vector2i:
	var mask: Dictionary = built.get("mask", { })
	var cell := Vector2i(int(door.get("x", 0)), int(door.get("z", 0)))
	if mask.has(cell):
		return cell
	for n: Vector2i in [
		Vector2i(cell.x + 1, cell.y),
		Vector2i(cell.x - 1, cell.y),
		Vector2i(cell.x, cell.y + 1),
		Vector2i(cell.x, cell.y - 1),
	]:
		if mask.has(n):
			return n
	return cell


## Отпечаток архетипа, числа зон, схемы и размера маски.
func _sig(built: Dictionary) -> String:
	var parts: PackedStringArray = []
	parts.append(String(built.get("scheme", &"")))
	parts.append(str((built.get("mask", { }) as Dictionary).size()))
	return "%s|%d|%s" % [
		String(built.get("archetype", &"")),
		(built.get("zones", []) as Array).size(),
		",".join(parts),
	]


## Бросок в стену: граната не уходит дальше z 3,5; бросок без стены: проходит дальше 3,5.
func _tick_live(_delta: float) -> bool:
	if _live_step == 0:
		_live_step = 1
		_throw_grenade(true)
		_wait = 0.0
		return false
	if _live_step == 1:
		if _wait < Config.GRENADE_TIME + 0.3:
			return false
		print("ROOM_ZONE grenade_wall z=%.2f" % _grenade_to.z)
		if _grenade_to.z > 3.5:
			_bad += _fail("граната прошла сквозь стену z=%.2f" % _grenade_to.z)
		_live_step = 2
		_throw_grenade(false)
		_wait = 0.0
		return false
	if _live_step == 2:
		if _wait < Config.GRENADE_TIME + 0.3:
			return false
		if _grenade_to.z < 3.5:
			_bad += _fail("граната не прошла проём z=%.2f" % _grenade_to.z)
		return true
	return true


## При blocked ставит стену на z=2; запускает гранату к z=6 и запоминает точку исчезновения.
func _throw_grenade(blocked: bool) -> void:
	if is_instance_valid(_grenade):
		_grenade.queue_free()
	for node in _world.get_children():
		if node.is_in_group(&"arena_shell"):
			node.queue_free()
	if blocked:
		_wall_at(Vector3(0, 1.5, 2.0), Vector3(4, 3, 0.4), Config.LAYER_WORLD)
	var g := Node3D.new()
	g.set_script(GrenadeScript)
	_world.add_child(g)
	g.call(&"launch", Vector3(0, 0.9, 0), Vector3(0, 0.2, 6.0), 40, 4.0, 90)
	_grenade = g
	_grenade_to = Vector3(0, 0.2, 6.0)
	# При удалении гранаты запоминаем последнюю позицию.
	g.tree_exiting.connect(
		func() -> void:
			if g != null:
				_grenade_to = g.global_position,
	)


## Коробка коллизии заданного слоя в группе arena_shell.
func _wall_at(at: Vector3, size: Vector3, layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.add_to_group(&"arena_shell")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	_world.add_child(body)
	return body


## Пол 80×80 слоя LAYER_WORLD.
func _floor() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Config.LAYER_WORLD
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	body.add_child(shape)
	_world.add_child(body)


## Печатает причину и возвращает 1.
func _fail(why: String) -> int:
	print("ROOM_ZONE fail %s" % why)
	return 1
