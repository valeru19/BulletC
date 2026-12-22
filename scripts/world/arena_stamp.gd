## Клетки одной помещения: укрытия, двери, точки выхода врагов.
## Док: docs/IMPLEMENTED.md › Мир и состояния

extends RefCounted

const Config := preload("res://scripts/data/config.gd")
const Biomes := preload("res://scripts/data/biomes.gd")
const Archetypes := preload("res://scripts/data/archetypes.gd")
const RoomShape := preload("res://scripts/world/room_shape.gd")
const RoomZones := preload("res://scripts/world/room_zones.gd")

const _TEMPLATES: Array = [
	[[-6, 0], [-4, 0], [4, 0], [6, 0], [-6, 2], [6, 2]],
	[[-5, -3], [-5, -1], [-5, 1], [-5, 3], [-3, 3], [-3, -3]],
	[[5, -3], [5, -1], [5, 1], [5, 3], [3, -3], [3, 3]],
	[[-4, -4], [-4, -2], [-2, -4], [4, -4], [4, -2], [2, -4]],
	[[-4, 2], [-4, 4], [-2, 4], [4, 2], [4, 4], [2, 4]],
	[[-6, -4], [-4, -2], [-2, 0], [2, 0], [4, -2], [6, -4]],
	[[-6, 4], [-4, 2], [-2, 2], [2, 2], [4, 2], [6, 4]],
	[[-7, -2], [-7, 0], [-7, 2], [7, -2], [7, 0], [7, 2]],
	[[-3, -5], [-5, -5], [3, -5], [5, -5], [-3, -3], [3, -3]],
	[[-3, 3], [-5, 5], [3, 3], [5, 5], [-5, 3], [5, 3]],
	[[-4, -1], [-4, 1], [-6, -1], [-6, 1], [4, -1], [4, 1]],
	[[-2, -4], [-2, -6], [2, -4], [2, -6], [-2, 4], [2, 4]],
]

const _KINDS: Array[StringName] = [&"column", &"box", &"wood"]

## План дверей текущего сбора. Клетки проёмов и спавна, пока штамп кладёт укрытия.
static var _plan: Dictionary = {}


## Собирает одну помещение: маска формы, укрытия, двери на контуре.
static func make_arena(
	rng: RandomNumberGenerator,
	biome: int,
	radius: int,
	exits: int,
	room_type: StringName = &"combat",
	map_rng: RandomNumberGenerator = null,
) -> Dictionary:
	var map_stream: RandomNumberGenerator = map_rng if map_rng != null else rng
	var built := {
		"biome": biome,
		"radius": radius,
		"covers": [],
		"blocked": {},
		"player": { "x": 0, "z": 0 },
		"doors": [],
		"spawns": [],
		"reward": { "x": 0, "z": 0 },
		"names": PackedStringArray(["форма"]),
		"ok": false,
		"attempts": 1,
		"first_why": "",
		"room_type": room_type,
		"mask": {},
		"cores": {},
	}
	Archetypes.apply(built, biome, room_type, map_stream)
	RoomShape.place_doors(built, rng, exits)
	RoomShape.snap_covers(built)
	var all_doors: Array = (built.get("player_doors", []) as Array) + (built.get("enemy_doors", []) as Array)
	var entry: Dictionary = built.get("entry_door", { })
	if not entry.is_empty():
		all_doors.append(entry)
	_plan = {
		"player_doors": built.get("player_doors", []),
		"enemy_doors": built.get("enemy_doors", []),
		"entry_door": entry,
		"all": all_doors,
		"player": built.get("player", { "x": 0, "z": 0 }),
	}
	_tag_doors(built, int(built.get("radius", radius)), exits)
	_spread(built, rng)
	_place_on_mask(built)
	RoomZones.apply(built, rng, room_type)
	RoomShape.snap_covers(built)
	_place_on_mask(built)
	built["ok"] = _shape_ok(built)
	if not bool(built["ok"]):
		built["attempts"] = 2
	return built


## Берёт план дверей потока арены: стены и сдвиг вдоль стены каждый раз свои.
static func _tag_doors(built: Dictionary, radius: int, exits: int) -> void:
	if _plan.is_empty():
		_plan = _plan_doors(RandomNumberGenerator.new(), radius, exits)
	var player_doors: Array = _plan.get("player_doors", [])
	var enemy: Array = _plan.get("enemy_doors", [])
	built["player_doors"] = player_doors
	built["enemy_doors"] = enemy
	built["doors"] = player_doors
	var spawns: Array = []
	for door: Dictionary in enemy:
		var inner := _inward_cell(door, radius)
		spawns.append({ "x": inner.x, "z": inner.z, "via": &"door" })
	if bool(built.get("rope", false)):
		var mask: Dictionary = built.get("mask", { })
		for extra: Vector2i in [Vector2i(-3, -2), Vector2i(3, -2)]:
			if mask.is_empty() or mask.has(extra):
				spawns.append({ "x": extra.x, "z": extra.y, "via": &"rope" })
			if exits <= 1:
				break
	built["spawns"] = spawns
	if (built.get("mask", { }) as Dictionary).is_empty():
		_strip_pads(built, radius)


static func _place_player(built: Dictionary, radius: int) -> void:
	_place_on_mask(built)
	var _r := radius


static func _place_on_mask(built: Dictionary) -> void:
	var mask: Dictionary = built.get("mask", { })
	if mask.is_empty():
		return
	var entry: Dictionary = built.get("entry_door", { })
	if entry.is_empty():
		var player_doors: Array = built.get("player_doors", [])
		if not player_doors.is_empty():
			entry = player_doors[0]
	if not entry.is_empty():
		var blocked: Dictionary = {}
		for door: Dictionary in built.get("player_doors", []) + built.get("enemy_doors", []):
			blocked[Vector2i(int(door.get("x", 0)), int(door.get("z", 0)))] = true
		var placed := false
		var at := _inward_cell(entry, 99)
		for _i: int in 8:
			var cell := Vector2i(int(at.get("x", 0)), int(at.get("z", 0)))
			if mask.has(cell) and not blocked.has(cell):
				built["player"] = { "x": cell.x, "z": cell.y }
				placed = true
				break
			at = _inward_cell({ "x": cell.x, "z": cell.y, "wall": entry.get("wall", &"n") }, 99)
		if not placed:
			var start := Vector2i(int(entry.get("x", 0)), int(entry.get("z", 0)))
			built["player"] = _nearest_open(mask, blocked, start)
	var reward := Vector2i.ZERO
	if mask.has(reward):
		built["reward"] = { "x": 0, "z": 0 }
	else:
		var key: Vector2i = mask.keys()[0]
		built["reward"] = { "x": key.x, "z": key.y }


static func _shape_ok(built: Dictionary) -> bool:
	var mask: Dictionary = built.get("mask", { })
	if mask.is_empty() or not RoomShape.connected(mask):
		built["why"] = "маска"
		return false
	var lane := int(built.get("lane_cells", Config.LANE_CELLS))
	if not RoomShape.lane_ok(mask, lane):
		built["why"] = "проход"
		return false
	for cover: Dictionary in built.get("covers", []):
		var cell := Vector2i(int(cover.get("x", 0)), int(cover.get("z", 0)))
		if not mask.has(cell):
			built["why"] = "укрытие"
			return false
	for door: Dictionary in (
		built.get("player_doors", [])
		+ built.get("enemy_doors", [])
		+ ([built.get("entry_door", {})] if not (built.get("entry_door", {}) as Dictionary).is_empty() else [])
	):
		var cell := Vector2i(int(door.get("x", 0)), int(door.get("z", 0)))
		if not mask.has(cell):
			built["why"] = "дверь"
			return false
	return true


## Стены и сдвиги проёмов из генератора арены. Игрок напротив первой двери выхода.
static func _plan_doors(rng: RandomNumberGenerator, radius: int, exits: int) -> Dictionary:
	var player_walls: Array[StringName] = [&"n", &"e", &"s", &"w"]
	for index: int in range(player_walls.size() - 1, 0, -1):
		var swap := rng.randi_range(0, index)
		var hold := player_walls[index]
		player_walls[index] = player_walls[swap]
		player_walls[swap] = hold
	var enemy_walls: Array[StringName] = [&"n", &"e", &"w"]
	for index: int in range(enemy_walls.size() - 1, 0, -1):
		var swap := rng.randi_range(0, index)
		var hold := enemy_walls[index]
		enemy_walls[index] = enemy_walls[swap]
		enemy_walls[swap] = hold
	var player_n := maxi(1, exits)
	var enemy_n := 2 if exits > 1 else 1
	var taken: Dictionary = {}
	var player_doors: Array = []
	var enemy: Array = []
	for slot: int in player_n:
		var wall: StringName = player_walls[slot % player_walls.size()]
		var offset := _free_offset(rng, wall, taken, radius)
		var row := _edge_cell(wall, offset, radius)
		row["role"] = &"player"
		row["slot"] = slot
		player_doors.append(row)
	for index: int in enemy_n:
		var wall: StringName = enemy_walls[index % enemy_walls.size()]
		var offset := _free_offset(rng, wall, taken, radius)
		var row := _edge_cell(wall, offset, radius)
		row["role"] = &"enemy"
		enemy.append(row)
	var first: Dictionary = player_doors[0]
	return {
		"player_doors": player_doors,
		"enemy_doors": enemy,
		"all": player_doors + enemy,
		"player": _spawn_across(first, radius),
	}


static func _offsets(radius: int) -> Array[int]:
	var out: Array[int] = []
	var span := mini(2, maxi(0, radius - 2))
	for value: int in range(-span, span + 1):
		if value % 2 == 0:
			out.append(value)
	if out.is_empty():
		out.append(0)
	return out


static func _free_offset(
	rng: RandomNumberGenerator,
	wall: StringName,
	taken: Dictionary,
	radius: int,
) -> int:
	var used: Array = taken.get(wall, [])
	var free: Array[int] = []
	for offset: int in _offsets(radius):
		var ok := true
		for other: int in used:
			if absi(offset - other) < 4:
				ok = false
				break
		if ok:
			free.append(offset)
	var pick := 0
	if free.is_empty():
		var all_off: Array[int] = _offsets(radius)
		pick = all_off[rng.randi() % all_off.size()]
	else:
		pick = free[rng.randi() % free.size()]
	var row: Array = taken.get(wall, [])
	row.append(pick)
	taken[wall] = row
	return pick


static func _edge_cell(wall: StringName, offset: int, radius: int) -> Dictionary:
	match wall:
		&"s":
			return { "x": offset, "z": radius, "wall": wall }
		&"e":
			return { "x": radius, "z": offset, "wall": wall }
		&"w":
			return { "x": -radius, "z": offset, "wall": wall }
		_:
			return { "x": offset, "z": -radius, "wall": wall }


static func _nearest_open(mask: Dictionary, blocked: Dictionary, start: Vector2i) -> Dictionary:
	var seen: Dictionary = { start: true }
	var q: Array = [start]
	while not q.is_empty():
		var cell: Vector2i = q.pop_front()
		if mask.has(cell) and not blocked.has(cell) and cell != start:
			return { "x": cell.x, "z": cell.y }
		for step: Vector2i in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
			var nxt: Vector2i = cell + step
			if seen.has(nxt) or not mask.has(nxt):
				continue
			seen[nxt] = true
			q.append(nxt)
	return { "x": start.x, "z": start.y }


static func _inward_cell(door: Dictionary, radius: int) -> Dictionary:
	var x := int(door.get("x", 0))
	var z := int(door.get("z", 0))
	match StringName(door.get("wall", &"n")):
		&"s":
			z = mini(z - 1, radius - 1)
		&"e":
			x = mini(x - 1, radius - 1)
		&"w":
			x = maxi(x + 1, -radius + 1)
		_:
			z = maxi(z + 1, -radius + 1)
	return { "x": x, "z": z }


static func _spawn_across(door: Dictionary, radius: int) -> Dictionary:
	match StringName(door.get("wall", &"n")):
		&"s":
			return { "x": 0, "z": -radius + 1 }
		&"e":
			return { "x": -radius + 1, "z": 0 }
		&"w":
			return { "x": radius - 1, "z": 0 }
		_:
			return { "x": 0, "z": radius - 1 }


## Укрытие на пороге двери снимается после архетипа.
static func _strip_pads(built: Dictionary, radius: int) -> void:
	var blocked: Dictionary = built.get("blocked", { }).duplicate()
	var kept: Array = []
	var doors: Array = _plan.get("all", [])
	for cover: Dictionary in built.get("covers", []):
		var x := int(cover.get("x", 0))
		var z := int(cover.get("z", 0))
		var on_door := false
		for door: Dictionary in doors:
			if _pad_cell(x, z, int(door.get("x", 0)), int(door.get("z", 0)), radius):
				on_door = true
				break
		if on_door or _near_player(x, z, radius):
			blocked.erase(Vector2i(x, z))
			continue
		kept.append(cover)
	built["blocked"] = blocked
	built["covers"] = kept


## Ставит клетки шаблона архетипа, если проход и плотность держатся.
static func _overlay(built: Dictionary, biome: int, radius: int, exits: int) -> void:
	if bool(built.get("cover_plan", false)):
		built["ok"] = _valid(built, radius)
		return
	var extra: Dictionary = Archetypes.template_blocked(StringName(built.get("archetype", &"")))
	if extra.is_empty():
		return
	var blocked: Dictionary = built.get("blocked", { }).duplicate()
	var saved_blocked: Dictionary = built.get("blocked", { })
	var saved_covers: Array = built.get("covers", [])
	var names: PackedStringArray = built.get("names", PackedStringArray())
	var room_type := StringName(built.get("room_type", &"combat"))
	for cell: Vector2i in extra.keys():
		var kind := Archetypes.fit_kind(StringName(extra[cell]), biome, room_type)
		if blocked.has(cell):
			blocked[cell] = kind
			continue
		if _reserved(cell.x, cell.y, radius) or _spawn_cell(cell.x, cell.y, radius):
			continue
		var trial: Dictionary = blocked.duplicate()
		trial[cell] = kind
		if _accepts(trial, biome, radius, exits, names):
			blocked = trial
	var marked: Dictionary = { }
	for cover: Dictionary in built.get("covers", []):
		if bool(cover.get("foreign", false)):
			marked[Vector2i(int(cover["x"]), int(cover["z"]))] = cover
	var covers: Array = []
	for key: Vector2i in blocked.keys():
		var row := { "x": key.x, "z": key.y, "kind": blocked[key] }
		if StringName(built.get("shape", &"")) == &"maze" and StringName(blocked[key]) == &"wood":
			row["is_column"] = true
		if marked.has(key):
			row["foreign"] = true
			row["foreign_from"] = marked[key].get("foreign_from", &"")
		covers.append(row)
	built["blocked"] = blocked
	built["covers"] = covers
	if not _valid(built, radius):
		built["blocked"] = saved_blocked
		built["covers"] = saved_covers
		built["ok"] = true
		return
	built["ok"] = true


## Выбирает шаблон укрытий. Объект чаще берёт свой набор.
static func _pick_template(rng: RandomNumberGenerator, biome: int) -> int:
	var prefer: Array = Biomes.templates(biome)
	if not prefer.is_empty() and rng.randf() < 0.8:
		return int(prefer[rng.randi() % prefer.size()])
	return rng.randi() % _TEMPLATES.size()


## Раскладывает ловушки, рубильник и турель по свободным клеткам.
static func _spread(built: Dictionary, rng: RandomNumberGenerator) -> void:
	var biome := int(built.get("biome", 0))
	var radius := int(built.get("radius", 6))
	var blocked: Dictionary = built.get("blocked", { })
	var open: Array[Vector2i] = []
	var mask: Dictionary = built.get("mask", { })
	var cells: Array = mask.keys() if not mask.is_empty() else []
	if cells.is_empty():
		for z: int in range(-radius + 2, radius - 1):
			for x: int in range(-radius + 2, radius - 1):
				cells.append(Vector2i(x, z))
	for cell: Vector2i in cells:
		var x := cell.x
		var z := cell.y
		if blocked.has(cell) or _reserved(x, z, radius):
			continue
		if _near_player(x, z, radius):
			continue
		if not mask.is_empty() and not mask.has(cell):
			continue
		open.append(cell)
	var kinds: Array = Archetypes.plan(StringName(built.get("archetype", &""))).get("hazards", [])
	var hazards: Array = []
	for kind: StringName in kinds:
		if open.is_empty():
			break
		var spot: Vector2i = open[rng.randi() % open.size()]
		open.erase(spot)
		hazards.append({ "x": spot.x, "z": spot.y, "kind": kind })
	var want_turret := bool(Archetypes.plan(StringName(built.get("archetype", &""))).get("turret", false))
	built["hazards"] = hazards
	built["gate"] = { }
	built["switch"] = { }
	built["turret"] = { }
	if want_turret:
		var gate_z := -radius + 2
		var switch_cell := Vector2i(3, gate_z + 2)
		var turret_cell := Vector2i(radius - 2, 1)
		var best_switch := 99
		var best_turret := 99
		for cell: Vector2i in open:
			var switch_distance := absi(cell.x - 3) + absi(cell.y - (gate_z + 2))
			if switch_distance < best_switch:
				best_switch = switch_distance
				switch_cell = cell
			var turret_distance := absi(cell.x - (radius - 2)) + absi(cell.y - 1)
			if turret_distance < best_turret:
				best_turret = turret_distance
				turret_cell = cell
		built["gate"] = { "x": 0, "z": gate_z }
		built["switch"] = { "x": switch_cell.x, "z": switch_cell.y }
		built["turret"] = { "x": turret_cell.x, "z": turret_cell.y }


## Накладывает шаблоны, зеркало и бочку, пока помещение принимается.
static func _compose(rng: RandomNumberGenerator, biome: int, radius: int, exits: int) -> Dictionary:
	var blocked: Dictionary = { }
	var names := PackedStringArray()
	var band: int = [-2, 0, 2][rng.randi() % 3]
	var shift: int = rng.randi() % _KINDS.size()
	for z: int in [band - 2, band, band + 2]:
		for x: int in [-7, -5, -3, 3, 5, 7]:
			_put(blocked, x, z, radius, _KINDS[(absi(x) + shift) % _KINDS.size()])
	_put(blocked, -2, band, radius, &"column")
	_put(blocked, 3, band, radius, &"column")
	names.append("каркас-%d" % band)
	var anchor: int = _pick_template(rng, biome)
	var anchored: Dictionary = blocked.duplicate()
	_stamp(
		anchored,
		_TEMPLATES[anchor],
		rng.randi() % 4,
		rng.randf() < 0.5,
		Vector2i(-4, band),
		radius,
	)
	if _accepts(anchored, biome, radius, exits, names):
		blocked = anchored
		names.append("якорь-%d" % anchor)
	var extra: int = rng.randi() % 3
	for piece: int in extra:
		var index: int = _pick_template(rng, biome)
		var spot := Vector2i(-5 + piece * 5, band - 2 + piece * 2)
		var trial: Dictionary = blocked.duplicate()
		_stamp(trial, _TEMPLATES[index], rng.randi() % 4, false, spot, radius)
		if _accepts(trial, biome, radius, exits, names):
			blocked = trial
			names.append("часть-%d" % index)
	if rng.randf() < 0.7:
		var mirrored: Dictionary = blocked.duplicate()
		_mirror(mirrored, radius)
		if _accepts(mirrored, biome, radius, exits, names):
			blocked = mirrored
			names.append("зеркало")
	if rng.randf() < 0.8 and not blocked.is_empty():
		var keys: Array = blocked.keys()
		var trial: Dictionary = blocked.duplicate()
		trial.erase(keys[rng.randi() % keys.size()])
		if _accepts(trial, biome, radius, exits, names):
			blocked = trial
			names.append("сбой")
	var with_barrel: Dictionary = blocked.duplicate()
	if _barrel(with_barrel, radius, rng) and _accepts(with_barrel, biome, radius, exits, names):
		blocked = with_barrel
	return _pack(blocked, biome, radius, exits, names)


## Простая помещение, если ни один шаблон не прошёл проверку.
static func _fallback(biome: int, radius: int, exits: int) -> Dictionary:
	var blocked: Dictionary = { }
	for z: int in [-2, 0, 2]:
		for x: int in [-7, -5, -3, 3, 5, 7]:
			if _reserved(x, z, radius) or absi(x) > radius or absi(z) > radius:
				continue
			blocked[Vector2i(x, z)] = &"box"
	_barrel(blocked, radius, null)
	return _pack(blocked, biome, radius, exits, PackedStringArray(["запасной"]))


## Ставит клетки шаблона со сдвигом и поворотом.
static func _stamp(
	blocked: Dictionary,
	cells: Array,
	turns: int,
	mirror: bool,
	origin: Vector2i,
	radius: int,
) -> void:
	for cell: Array in cells:
		var point := _rot(int(cell[0]), int(cell[1]), turns)
		if mirror:
			point.x = -point.x
		var placed := Vector2i(origin.x + point.x, origin.y + point.y)
		_put(blocked, placed.x, placed.y, radius, _KINDS[absi(placed.x + placed.y) % _KINDS.size()])


## Отражает укрытия на другую сторону, не залезая в проходы.
static func _mirror(blocked: Dictionary, radius: int) -> void:
	var copies: Array[Vector2i] = []
	var kinds: Array[StringName] = []
	for key: Vector2i in blocked.keys():
		var twin := Vector2i(-key.x, key.y)
		if twin == key or blocked.has(twin):
			continue
		if absi(twin.x) > radius or absi(twin.y) > radius:
			continue
		if _reserved(twin.x, twin.y, radius) or _spawn_cell(twin.x, twin.y, radius):
			continue
		copies.append(twin)
		kinds.append(blocked[key])
	for index: int in copies.size():
		blocked[copies[index]] = kinds[index]


## Ставит одну клетку укрытия, если она не в двери и не в спавне.
static func _put(blocked: Dictionary, x: int, z: int, radius: int, kind: StringName) -> void:
	if absi(x) > radius or absi(z) > radius:
		return
	if _reserved(x, z, radius) or _spawn_cell(x, z, radius):
		return
	var cell := Vector2i(x, z)
	if blocked.has(cell):
		return
	blocked[cell] = kind


## Эта клетка занята точкой выхода врагов.
static func _spawn_cell(x: int, z: int, radius: int) -> bool:
	return (
		Vector2i(x, z) == Vector2i(-radius + 2, -radius + 2)
		or Vector2i(x, z) == Vector2i(radius - 2, -radius + 2)
		or Vector2i(x, z) == Vector2i(-radius + 2, -radius + 4)
	)


## Шаблон проходит проверку прохода, плотности и видимости.
static func _accepts(
	blocked: Dictionary,
	biome: int,
	radius: int,
	exits: int,
	names: PackedStringArray,
) -> bool:
	return _valid(_pack(blocked, biome, radius, exits, names), radius)


## Ставит одну бочку рядом с уже стоящим укрытием.
static func _barrel(blocked: Dictionary, radius: int, rng: RandomNumberGenerator) -> bool:
	var keys: Array = blocked.keys()
	if keys.is_empty():
		return false
	var start: int = 0 if rng == null else rng.randi() % keys.size()
	for step: int in keys.size():
		var key: Vector2i = keys[(start + step) % keys.size()]
		for offset: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var spot := key + offset
			if absi(spot.x) > radius or absi(spot.y) > radius:
				continue
			if (
				blocked.has(spot) or _reserved(spot.x, spot.y, radius)
				or _spawn_cell(spot.x, spot.y, radius)
			):
				continue
			if _near_player(spot.x, spot.y, radius):
				continue
			blocked[spot] = &"barrel"
			return true
	return false


## Складывает клетки в словарь, который читает main: укрытия, двери, игрок, спавн.
static func _pack(
	blocked: Dictionary,
	biome: int,
	radius: int,
	exits: int,
	names: PackedStringArray,
) -> Dictionary:
	var covers: Array = []
	for key: Vector2i in blocked.keys():
		covers.append({ "x": key.x, "z": key.y, "kind": blocked[key] })
	var player := Vector2i(0, radius - 1)
	var doors: Array = [{ "x": 0, "z": -radius, "slot": 0 }]
	if exits > 1:
		doors.append({ "x": radius, "z": 0, "slot": 1 })
	if exits > 2:
		doors.append({ "x": -radius, "z": 0, "slot": 2 })
	var spawns: Array = [
		{ "x": -radius + 2, "z": -radius + 2 },
		{ "x": radius - 2, "z": -radius + 2 },
		{ "x": -radius + 2, "z": -radius + 4 },
	]
	return {
		"biome": biome,
		"radius": radius,
		"covers": covers,
		"blocked": blocked,
		"player": { "x": player.x, "z": player.y },
		"doors": doors,
		"spawns": spawns,
		"reward": { "x": 0, "z": 0 },
		"names": names,
		"ok": false,
		"attempts": 1,
		"room_type": &"combat",
	}


## Клетка занята порогом двери или точкой игрока. Квадратные поля — ещё коридор.
static func _reserved(x: int, z: int, radius: int) -> bool:
	if _near_player(x, z, radius):
		return true
	for door: Dictionary in _plan.get("all", []):
		if x == int(door.get("x", 0)) and z == int(door.get("z", 0)):
			return true
	if not _plan.get("player_doors", []).is_empty():
		return false
	if x == 0 or x == 1:
		return true
	if z >= radius - 2 and absi(x) <= 2:
		return true
	if z <= -radius + 1 and absi(x) <= 2:
		return true
	if x >= radius - 1 and absi(z) <= 2:
		return true
	if x <= -radius + 1 and absi(z) <= 2:
		return true
	return false


static func _near_player(x: int, z: int, radius: int) -> bool:
	var spawn: Dictionary = _plan.get("player", { "x": 0, "z": radius - 1 })
	return absi(x - int(spawn.get("x", 0))) <= 2 and absi(z - int(spawn.get("z", radius - 1))) <= 1


static func _pad_cell(x: int, z: int, dx: int, dz: int, radius: int) -> bool:
	if absi(x) > radius or absi(z) > radius:
		return false
	return absi(x - dx) <= 1 and absi(z - dz) <= 1


## Поворачивает клетку шаблона на четверти круга.
static func _rot(x: int, z: int, turns: int) -> Vector2i:
	var rx := x
	var rz := z
	for _turn: int in turns:
		var next_x := rz
		var next_z := -rx
		rx = next_x
		rz = next_z
	return Vector2i(rx, rz)


## Комната связана, двери открыты, спавн не виден напрямую и плотность в допуске.
static func _valid(built: Dictionary, radius: int) -> bool:
	var blocked: Dictionary = built["blocked"]
	var width := radius * 2 + 1
	var area := width * width
	var density := float(blocked.size()) / float(area)
	for z: int in range(-radius, radius + 1):
		if blocked.has(Vector2i(0, z)) or blocked.has(Vector2i(1, z)):
			built["why"] = "коридор"
			return false
	var planned := bool(built.get("cover_plan", false))
	if (
		not planned
		and (density < Config.COVER_DENSITY_MIN or density > Config.COVER_DENSITY_MAX)
	):
		built["why"] = "плотность %.3f" % density
		return false
	var player: Dictionary = built["player"]
	var reached := _flood(blocked, radius, int(player["x"]), int(player["z"]))
	var open_count := 0
	for z: int in range(-radius, radius + 1):
		for x: int in range(-radius, radius + 1):
			if not blocked.has(Vector2i(x, z)):
				open_count += 1
	if reached.size() != open_count:
		built["why"] = "карман"
		return false
	for door: Dictionary in built["doors"]:
		if not reached.has(Vector2i(int(door["x"]), int(door["z"]))):
			built["why"] = "дверь"
			return false
		if not _pad_clear(blocked, int(door["x"]), int(door["z"]), radius):
			built["why"] = "порог"
			return false
	var reward: Dictionary = built["reward"]
	if not reached.has(Vector2i(int(reward["x"]), int(reward["z"]))):
		built["why"] = "награда"
		return false
	var hidden := 0
	for spawn: Dictionary in built["spawns"]:
		var cell := Vector2i(int(spawn["x"]), int(spawn["z"]))
		if not reached.has(cell):
			built["why"] = "спавн"
			return false
		var dx := cell.x - int(player["x"])
		var dz := cell.y - int(player["z"])
		var world := Vector2(dx, dz) * Config.GRID_STEP
		if world.length() < Config.SPAWN_MIN_PLAYER_DISTANCE:
			built["why"] = "близко"
			return false
		if not _sees(blocked, int(player["x"]), int(player["z"]), cell.x, cell.y):
			hidden += 1
	if not planned:
		if hidden == 0:
			built["why"] = "видно"
			return false
		if _clusters(blocked) < 1:
			built["why"] = "пусто"
			return false
		var score := float(_clusters(blocked)) + _symmetry(blocked)
		if score < Config.ARENA_SCORE_MIN:
			built["why"] = "счёт %.2f" % score
			return false
	return true


## Порог двери свободен от укрытий.
static func _pad_clear(blocked: Dictionary, x: int, z: int, radius: int) -> bool:
	for dz: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var cell := Vector2i(x + dx, z + dz)
			if absi(cell.x) > radius or absi(cell.y) > radius:
				continue
			if blocked.has(cell):
				return false
	return true


## Какие клетки достижимы от игрока.
static func _flood(blocked: Dictionary, radius: int, sx: int, sz: int) -> Dictionary:
	var seen: Dictionary = { }
	var queue: Array[Vector2i] = [Vector2i(sx, sz)]
	seen[queue[0]] = true
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nxt := cell + step
			if absi(nxt.x) > radius or absi(nxt.y) > radius:
				continue
			if blocked.has(nxt) or seen.has(nxt):
				continue
			seen[nxt] = true
			queue.append(nxt)
	return seen


## Прямая по клеткам не упирается в укрытие.
static func _sees(blocked: Dictionary, x0: int, z0: int, x1: int, z1: int) -> bool:
	var dx := absi(x1 - x0)
	var dz := absi(z1 - z0)
	var sx := 1 if x0 < x1 else -1
	var sz := 1 if z0 < z1 else -1
	var err := dx - dz
	var x := x0
	var z := z0
	while true:
		if Vector2i(x, z) != Vector2i(x0, z0) and Vector2i(x, z) != Vector2i(x1, z1):
			if blocked.has(Vector2i(x, z)):
				return false
		if x == x1 and z == z1:
			return true
		var doubled := err * 2
		if doubled > -dz:
			err -= dz
			x += sx
		if doubled < dx:
			err += dx
			z += sz
	return true


## Сколько отдельных куч укрытий.
static func _clusters(blocked: Dictionary) -> int:
	var seen: Dictionary = { }
	var count := 0
	for key: Vector2i in blocked.keys():
		if seen.has(key):
			continue
		count += 1
		var queue: Array[Vector2i] = [key]
		seen[key] = true
		while not queue.is_empty():
			var cell: Vector2i = queue.pop_front()
			var dirs: Array[Vector2i] = [
				Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)
			]
			for step: Vector2i in dirs:
				var nxt := cell + step
				if blocked.has(nxt) and not seen.has(nxt):
					seen[nxt] = true
					queue.append(nxt)
	return count


## Какая доля укрытий имеет пару на другой стороне.
static func _symmetry(blocked: Dictionary) -> float:
	if blocked.is_empty():
		return 0.0
	var pairs := 0
	for key: Vector2i in blocked.keys():
		if blocked.has(Vector2i(-key.x, key.y)):
			pairs += 1
	return float(pairs) / float(blocked.size())
