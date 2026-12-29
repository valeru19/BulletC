## Особые опасности в комнате с ролью опасной зоны. Бочки не ставит.
## Зовут arena_stamp.gd (оркестр штампа). extends RefCounted. Старый путь — _legacy.
## Док: docs/ARCHETYPES.md
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает archetypes.gd (планы помещений).
const Archetypes := preload("res://scripts/data/archetypes.gd")
## Подключает stamp_cover.gd.
const StampCover := preload("res://scripts/world/room/stamp_cover.gd")
## Подключает cover_stamp.gd.
const CoverStamp := preload("res://scripts/world/cover/cover_stamp.gd")


## На текущей версии штампа кладёт опасности в зону, иначе идёт старый путь.
static func spread(built: Dictionary, rng: RandomNumberGenerator, plan: Dictionary) -> void:
	if int(built.get("layout_ver", 0)) >= 2:
		place_zone(built, rng)
		return
	_legacy(built, rng, plan)


## Особые опасности только в комнате с ролью hazard, если карта дала флаг.
static func place_zone(built: Dictionary, rng: RandomNumberGenerator) -> void:
	built["hazards"] = []
	built["gate"] = { }
	built["switch"] = { }
	built["turret"] = { }
	built["hazard_units"] = 0
	if not bool(built.get("want_hazard", false)):
		return
	var rid := _hazard_room(built)
	if rid < 0:
		return
	var id := StringName(built.get("archetype", &""))
	var pool: Array = Archetypes.hazard_pool(id).duplicate()
	if pool.is_empty():
		return
	_shuffle(rng, pool)
	var want := Config.HAZARD_ZONE_MIN
	if pool.size() > 1:
		want = rng.randi_range(Config.HAZARD_ZONE_MIN, mini(Config.HAZARD_ZONE_MAX, pool.size()))
	var units := 0
	for kind: StringName in pool:
		if units >= want:
			break
		if kind == &"turret":
			if _place_turret(built, rng, rid):
				units += 1
		elif kind == &"debris":
			if _place_debris(built, rng, rid):
				units += 1
		else:
			if _place_one(built, rng, rid, kind):
				units += 1
	if units == 0:
		for kind: StringName in pool:
			if kind == &"turret" or kind == &"debris":
				continue
			if _place_one(built, rng, rid, kind):
				units = 1
				break
	built["hazard_units"] = units


## Сколько особых опасностей стоит. Обломки считаются одной единицей.
static func unit_count(built: Dictionary) -> int:
	if int(built.get("hazard_units", -1)) >= 0 and built.has("hazard_units"):
		var stored := int(built.get("hazard_units", 0))
		if stored > 0 or not bool(built.get("want_hazard", false)):
			return stored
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


## Номер комнаты с ролью hazard. Нет такой — отрицательное значение.
static func _hazard_room(built: Dictionary) -> int:
	var roles: Dictionary = built.get("room_roles", { })
	for rid: Variant in roles.keys():
		if (roles[rid] as Array).has(&"hazard"):
			return int(rid)
	return -1


## Одна опасность выбранного вида на свободной клетке комнаты.
static func _place_one(built: Dictionary, rng: RandomNumberGenerator, rid: int, kind: StringName) -> bool:
	var solid := kind == &"gas"
	var cells := _candidates(built, rid, solid)
	if cells.is_empty():
		return false
	var spot: Vector2i = cells[rng.randi() % cells.size()]
	(built["hazards"] as Array).append(
		{ "kind": kind, "x": spot.x, "z": spot.y, "room": rid },
	)
	if solid:
		(built["blocked"] as Dictionary)[spot] = true
	return true


## Несколько точек обломков в той же комнате. Мало точек — постановка не удалась.
static func _place_debris(built: Dictionary, rng: RandomNumberGenerator, rid: int) -> bool:
	var n := rng.randi_range(Config.HAZARD_DEBRIS_POINTS_MIN, Config.HAZARD_DEBRIS_POINTS_MAX)
	var cells := _candidates(built, rid, false)
	if cells.is_empty():
		return false
	_shuffle(rng, cells)
	var put := 0
	for cell: Vector2i in cells:
		if put >= n:
			break
		(built["hazards"] as Array).append(
			{ "kind": &"debris", "x": cell.x, "z": cell.y, "room": rid },
		)
		put += 1
	return put >= Config.HAZARD_DEBRIS_POINTS_MIN


## Турель и рубильник в одной комнате, с проходом между устьями и до рубильника.
static func _place_turret(built: Dictionary, rng: RandomNumberGenerator, rid: int) -> bool:
	if not (built.get("turret", { }) as Dictionary).is_empty():
		return false
	var cells := _candidates(built, rid, true)
	if cells.size() < 2:
		return false
	_shuffle(rng, cells)
	var mouths := _mouths(built)
	for t: Vector2i in cells:
		for s: Vector2i in cells:
			if t == s:
				continue
			var meters := _cell_m(t, s)
			if meters < Config.TURRET_SWITCH_MIN_M or meters > Config.TURRET_SWITCH_MAX_M:
				continue
			var blocked: Dictionary = built.get("blocked", { })
			if not CoverStamp.aisle_ok(built.get("mask", { }), _with(blocked, t), mouths):
				continue
			if not CoverStamp.aisle_ok(built.get("mask", { }), _with(_with(blocked, t), s), mouths):
				continue
			if not _reach(built, rid, s):
				continue
			built["turret"] = { "x": t.x, "z": t.y, "room": rid }
			built["switch"] = { "x": s.x, "z": s.y, "room": rid }
			blocked[t] = true
			blocked[s] = true
			built["blocked"] = blocked
			return true
	return false


## Свободные клетки комнаты: не устье, не запрет, на арене не центр.
static func _candidates(built: Dictionary, rid: int, solid: bool) -> Array:
	var mask: Dictionary = built.get("mask", { })
	var blocked: Dictionary = built.get("blocked", { })
	var cores: Dictionary = built.get("cores", { })
	var zone_of: Dictionary = built.get("zone_of", { })
	var mouths := _mouths(built)
	var keep: Dictionary = CoverStamp.keepout(built)
	var room := _room_row(built, rid)
	var arena := _arena_layout(built)
	var out: Array = []
	for cell: Vector2i in mask.keys():
		if int(zone_of.get(cell, -1)) != rid:
			continue
		if blocked.has(cell) or cores.has(cell) or mouths.has(cell):
			continue
		if keep.has(cell):
			continue
		if arena and not room.is_empty() and CoverStamp.center_cell(room, cell):
			continue
		if solid and not CoverStamp.aisle_ok(mask, _with(blocked, cell), mouths):
			continue
		out.append(cell)
	return out


## Строка комнаты по номеру id, иначе по месту в списке.
static func _room_row(built: Dictionary, rid: int) -> Dictionary:
	for room: Dictionary in built.get("rooms", []):
		if int(room.get("id", -1)) == rid:
			return room
	var rooms: Array = built.get("rooms", [])
	if rid >= 0 and rid < rooms.size():
		return rooms[rid]
	return { }


## Штамп — одна арена командира или элиты, без графа комнат.
static func _arena_layout(built: Dictionary) -> bool:
	return StringName(built.get("scheme", &"")) == &"arena"


## Клетки коридоров, дверей и точек появления, куда опасность не ставится.
static func _mouths(built: Dictionary) -> Dictionary:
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
	for spawn: Dictionary in built.get("spawns", []):
		out[Vector2i(int(spawn.get("x", 0)), int(spawn.get("z", 0)))] = true
	return out


## От устьев коридоров можно дойти до клетки рубильника внутри комнаты.
static func _reach(built: Dictionary, rid: int, goal: Vector2i) -> bool:
	var mask: Dictionary = built.get("mask", { })
	var blocked: Dictionary = built.get("blocked", { })
	var zone_of: Dictionary = built.get("zone_of", { })
	var starts: Array[Vector2i] = []
	for hall: Dictionary in built.get("corridors", []):
		for cell: Vector2i in (hall.get("cells", { }) as Dictionary).keys():
			for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nxt := cell + step
				if int(zone_of.get(nxt, -1)) == rid and mask.has(nxt) and not blocked.has(nxt):
					starts.append(nxt)
	if starts.is_empty():
		var rooms: Array = built.get("rooms", [])
		if rid >= 0 and rid < rooms.size():
			var room: Dictionary = rooms[rid]
			starts.append(
				Vector2i(int(room["x"]) + int(room["w"]) / 2, int(room["z"]) + int(room["h"]) / 2)
			)
	var seen: Dictionary = { }
	var q: Array[Vector2i] = []
	for s: Vector2i in starts:
		if seen.has(s):
			continue
		seen[s] = true
		q.append(s)
	while not q.is_empty():
		var cur: Vector2i = q.pop_front()
		if cur == goal:
			return true
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nxt := cur + step
			if seen.has(nxt) or not mask.has(nxt) or blocked.has(nxt):
				continue
			if int(zone_of.get(nxt, -1)) != rid and nxt != goal:
				continue
			seen[nxt] = true
			q.append(nxt)
	return false


## Копия занятых клеток с одной добавленной клеткой.
static func _with(blocked: Dictionary, cell: Vector2i) -> Dictionary:
	var copy := blocked.duplicate()
	copy[cell] = true
	return copy


## Расстояние между клетками в метрах.
static func _cell_m(a: Vector2i, b: Vector2i) -> float:
	return Vector2(float(a.x - b.x), float(a.y - b.y)).length() * Config.GRID_STEP


## Перемешивает список потоком штампа.
static func _shuffle(rng: RandomNumberGenerator, arr: Array) -> void:
	for i: int in range(arr.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


## Старый путь: опасности архетипа на свободных клетках вне стартовой комнаты.
static func _legacy(built: Dictionary, rng: RandomNumberGenerator, plan: Dictionary) -> void:
	var radius: int = int(built.get("radius", 6))
	var blocked: Dictionary = built.get("blocked", { })
	var open: Array[Vector2i] = []
	var mask: Dictionary = built.get("mask", { })
	var cells: Array = mask.keys() if not mask.is_empty() else []
	if cells.is_empty():
		for z: int in range(-radius + 2, radius - 1):
			for x: int in range(-radius + 2, radius - 1):
				cells.append(Vector2i(x, z))
	var zone_of: Dictionary = built.get("zone_of", { })
	var start_room := int(built.get("start_room", -1))
	for cell: Vector2i in cells:
		var x: int = cell.x
		var z: int = cell.y
		if blocked.has(cell) or StampCover.reserved(x, z, radius, plan):
			continue
		if StampCover.near_player(x, z, radius, plan):
			continue
		if not mask.is_empty() and not mask.has(cell):
			continue
		if not zone_of.is_empty():
			if not zone_of.has(cell):
				continue
			var zi := int(zone_of[cell])
			if zi < 0 or zi == start_room:
				continue
		open.append(cell)
	var kinds: Array = Archetypes.plan(StringName(built.get("archetype", &""))).get("hazards", [])
	if open.size() < kinds.size():
		for cell: Vector2i in cells:
			if open.has(cell) or blocked.has(cell):
				continue
			if not mask.is_empty() and not mask.has(cell):
				continue
			if not zone_of.is_empty() and int(zone_of.get(cell, 0)) < 0:
				continue
			open.append(cell)
			if open.size() >= kinds.size() + 4:
				break
	var hazards: Array = []
	for kind: StringName in kinds:
		if open.is_empty():
			break
		var spot: Vector2i = open[rng.randi() % open.size()]
		open.erase(spot)
		hazards.append({ "x": spot.x, "z": spot.y, "kind": kind })
	var want_turret: bool = bool(Archetypes.plan(StringName(built.get("archetype", &""))).get(
			"turret",
			false,
		))
	built["hazards"] = hazards
	built["gate"] = { }
	built["switch"] = { }
	built["turret"] = { }
	if want_turret:
		var gate_z: int = -radius + 2
		var switch_cell: Vector2i = Vector2i(3, gate_z + 2)
		var turret_cell: Vector2i = Vector2i(radius - 2, 1)
		var best_switch: int = 99
		var best_turret: int = 99
		for cell: Vector2i in open:
			var switch_distance: int = absi(cell.x - 3) + absi(cell.y - (gate_z + 2))
			if switch_distance < best_switch:
				best_switch = switch_distance
				switch_cell = cell
			var turret_distance: int = absi(cell.x - (radius - 2)) + absi(cell.y - 1)
			if turret_distance < best_turret:
				best_turret = turret_distance
				turret_cell = cell
		built["gate"] = { "x": 0, "z": gate_z }
		built["switch"] = { "x": switch_cell.x, "z": switch_cell.y }
		built["turret"] = { "x": turret_cell.x, "z": turret_cell.y }
