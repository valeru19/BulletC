## Генерация особых опасностей: зона, пул архетипа, путь карты до командира, повтор кода.
## Проверка, в игру не входит. Зовётся без окна. Читает scripts/world/room/layout.gd, scripts/data/archetypes.gd, scripts/data/config.gd, scripts/world/cover/cover_stamp.gd.
## Док: docs/ARCHETYPES.md
extends SceneTree

## Подключает layout.gd.
const Layout := preload("res://scripts/world/room/layout.gd")
## Подключает archetypes.gd (планы помещений).
const Archetypes := preload("res://scripts/data/archetypes.gd")
## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает cover_stamp.gd.
const CoverStamp := preload("res://scripts/world/cover/cover_stamp.gd")


## 1000 кодов × 3 объекта: повтор раскладки, зона опасностей, затем пути карты; каждый вид опасности должен встретиться.
func _init() -> void:
	var bad := 0
	var names := ["Склад", "Цех", "Двор"]
	var counts: Array = [
		{ "plate": 0, "fire": 0, "gas": 0, "debris": 0, "turret": 0 },
		{ "plate": 0, "fire": 0, "gas": 0, "debris": 0, "turret": 0 },
		{ "plate": 0, "fire": 0, "gas": 0, "debris": 0, "turret": 0 },
	]
	var samples := { &"plate": "", &"fire": "", &"gas": "", &"debris": "", &"turret": "" }
	for biome: int in 3:
		for code: int in 1000:
			var rng := RandomNumberGenerator.new()
			rng.seed = code * 17 + biome * 1009 + 3
			var built: Dictionary = Layout.make_arena(rng, biome, Config.ARENA_SIZE_SMALL, 2)
			var rng2 := RandomNumberGenerator.new()
			rng2.seed = code * 17 + biome * 1009 + 3
			var copy: Dictionary = Layout.make_arena(rng2, biome, Config.ARENA_SIZE_SMALL, 2)
			if _sig(built) != _sig(copy):
				bad += _fail("повтор кода %d объект %d" % [code, biome])
			bad += _arena(built, biome, code, counts[biome], samples)
	for code: int in 1000:
		var rng := RandomNumberGenerator.new()
		rng.seed = code
		var map: Dictionary = Layout.make_map(rng)
		bad += _map_paths(map, code)
	print("HAZARD_GEN Склад plate=%d fire=%d gas=%d debris=%d turret=%d" % [
		counts[0]["plate"], counts[0]["fire"], counts[0]["gas"], counts[0]["debris"], counts[0]["turret"],
	])
	print("HAZARD_GEN Цех plate=%d fire=%d gas=%d debris=%d turret=%d" % [
		counts[1]["plate"], counts[1]["fire"], counts[1]["gas"], counts[1]["debris"], counts[1]["turret"],
	])
	print("HAZARD_GEN Двор plate=%d fire=%d gas=%d debris=%d turret=%d" % [
		counts[2]["plate"], counts[2]["fire"], counts[2]["gas"], counts[2]["debris"], counts[2]["turret"],
	])
	for kind: StringName in samples.keys():
		print("HAZARD_GEN sample %s %s" % [String(kind), String(samples[kind])])
		if String(samples[kind]) == "":
			bad += _fail("нет вида %s" % String(kind))
	print("HAZARD_GEN bad=%d" % bad)
	if bad != 0:
		quit(1)
		return
	print("HAZARD_GEN_EXIT 0")
	quit(0)


## Если want_hazard — роль зоны, 1–2 единицы из пула на полу зоны, турель с рубильником, проход и двери свободны; иначе опасностей нет.
func _arena(built: Dictionary, biome: int, code: int, counts: Dictionary, samples: Dictionary) -> int:
	var want := bool(built.get("want_hazard", false))
	var rid := _hazard_room(built)
	var units := _units(built)
	var id := StringName(built.get("archetype", &""))
	var pool: Array = Archetypes.hazard_pool(id)
	var zone_of: Dictionary = built.get("zone_of", { })
	if want:
		if rid < 0:
			return _fail("нет роли опасной зоны %d/%d" % [code, biome])
		if units < 1 or units > 2:
			return _fail("единиц %d в зоне %d/%d" % [units, code, biome])
	else:
		if rid >= 0:
			return _fail("лишняя опасная зона %d/%d" % [code, biome])
		if units != 0:
			return _fail("опасности вне зоны %d/%d" % [code, biome])
		return 0
	var saw_debris := false
	for row: Dictionary in built.get("hazards", []):
		var kind := StringName(row.get("kind", &""))
		if not pool.has(kind) and not (kind == &"debris" and pool.has(&"debris")):
			return _fail("%s не из пула %s" % [String(kind), String(id)])
		var cell := Vector2i(int(row.get("x", 0)), int(row.get("z", 0)))
		if int(zone_of.get(cell, -1)) != rid:
			return _fail("опасность вне комнаты зоны")
		if not (built.get("mask", { }) as Dictionary).has(cell):
			return _fail("опасность не на полу")
		if kind == &"debris":
			saw_debris = true
		else:
			_note(kind, biome, code, rid, counts, samples)
	if saw_debris:
		_note(&"debris", biome, code, rid, counts, samples)
	if not (built.get("turret", { }) as Dictionary).is_empty():
		if not pool.has(&"turret"):
			return _fail("турель не из пула")
		var t: Dictionary = built["turret"]
		var s: Dictionary = built.get("switch", { })
		if s.is_empty():
			return _fail("турель без рубильника")
		var tc := Vector2i(int(t.get("x", 0)), int(t.get("z", 0)))
		var sc := Vector2i(int(s.get("x", 0)), int(s.get("z", 0)))
		if int(zone_of.get(tc, -1)) != rid or int(zone_of.get(sc, -1)) != rid:
			return _fail("пара турели не в зоне")
		_note(&"turret", biome, code, rid, counts, samples)
	var mouths := _mouths(built)
	if not CoverStamp.aisle_ok(built.get("mask", { }), built.get("blocked", { }), mouths):
		return _fail("проход 2,4 м перекрыт")
	for door: Dictionary in (
		built.get("player_doors", [])
		+ built.get("enemy_doors", [])
		+ ([built.get("entry_door", { })] if not (built.get("entry_door", { }) as Dictionary).is_empty() else [])
	):
		if (built.get("blocked", { }) as Dictionary).has(
			Vector2i(int(door.get("x", 0)), int(door.get("z", 0)))
		):
			return _fail("дверь закрыта опасностью")
	return 0


## На каждом пути карты от старта до последнего узла есть помещение с want_hazard.
func _map_paths(map: Dictionary, code: int) -> int:
	for floor_row: Dictionary in map.get("floors", []):
		var nodes: Array = floor_row.get("nodes", [])
		if nodes.is_empty():
			return _fail("пустой объект кода %d" % code)
		var paths := _paths(nodes)
		for path: Array in paths:
			var ok := false
			for idx: Variant in path:
				if bool(nodes[int(idx)].get("want_hazard", false)):
					ok = true
					break
			if not ok:
				return _fail("путь без опасной зоны код %d" % code)
	return 0


## Все пути без циклов от узла 0 до последнего узла объекта.
func _paths(nodes: Array) -> Array:
	var last := nodes.size() - 1
	var out: Array = []
	var stack: Array = [[0]]
	while not stack.is_empty():
		var path: Array = stack.pop_back()
		var cur := int(path.back())
		if cur == last:
			out.append(path)
			continue
		for nxt: Variant in nodes[cur]["next"]:
			var i := int(nxt)
			if path.has(i):
				continue
			var copy: Array = path.duplicate()
			copy.append(i)
			stack.append(copy)
	return out


## Id комнаты с ролью hazard или −1.
func _hazard_room(built: Dictionary) -> int:
	var roles: Dictionary = built.get("room_roles", { })
	for rid: Variant in roles.keys():
		if (roles[rid] as Array).has(&"hazard"):
			return int(rid)
	return -1


## Число единиц опасности: каждая не-debris, группа debris как одна, турель как одна.
func _units(built: Dictionary) -> int:
	var n := 0
	var debris := 0
	for row: Dictionary in built.get("hazards", []):
		if StringName(row.get("kind", &"")) == &"debris":
			debris += 1
		else:
			n += 1
	if debris > 0:
		n += 1
	if not (built.get("turret", { }) as Dictionary).is_empty():
		n += 1
	return n


## Увеличивает счётчик вида на объекте и запоминает первый пример кода.
func _note(
	kind: StringName,
	biome: int,
	code: int,
	rid: int,
	counts: Dictionary,
	samples: Dictionary,
) -> void:
	var key := "plate"
	if kind == &"fire":
		key = "fire"
	elif kind == &"gas":
		key = "gas"
	elif kind == &"debris":
		key = "debris"
	elif kind == &"turret":
		key = "turret"
	counts[key] = int(counts[key]) + 1
	if String(samples.get(kind, "")) == "":
		samples[kind] = "код %d объект %d комната %d" % [code, biome, rid]


## Клетки коридоров и дверей, которые проход не должен закрывать.
func _mouths(built: Dictionary) -> Dictionary:
	var out: Dictionary = { }
	for hall: Dictionary in built.get("corridors", []):
		for cell: Vector2i in (hall.get("cells", { }) as Dictionary).keys():
			out[cell] = true
	for door: Dictionary in (
		built.get("player_doors", [])
		+ built.get("enemy_doors", [])
		+ ([built.get("entry_door", { })] if not (built.get("entry_door", { }) as Dictionary).is_empty() else [])
	):
		out[Vector2i(int(door.get("x", 0)), int(door.get("z", 0)))] = true
	return out


## Отпечаток want_hazard, списка опасностей, турели и рубильника.
func _sig(built: Dictionary) -> String:
	return "%s|%s|%s|%s" % [
		str(built.get("want_hazard", false)),
		str(built.get("hazards", [])),
		str(built.get("turret", { })),
		str(built.get("switch", { })),
	]


## Пишет причину в журнал ошибок и возвращает 1.
func _fail(text: String) -> int:
	push_error(text)
	return 1
