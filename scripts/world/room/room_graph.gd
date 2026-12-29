## Граф комнат и коридоров одного помещения: маска, двери, зоны.
## Зовут arena_stamp.gd (оркестр штампа). extends Object. Внутренних перегородок нет.
## Док: docs/ARCHETYPES.md
extends Object

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает archetypes.gd (планы помещений).
const Archetypes := preload("res://scripts/data/archetypes.gd")
## Подключает room_shape.gd.
const RoomShape := preload("res://scripts/world/room/room_shape.gd")
## Подключает cover_stamp.gd.
const CoverStamp := preload("res://scripts/world/cover/cover_stamp.gd")

## Типы помещений снабжения: одна комната без коридоров.
const SERVICE: Dictionary = {
	&"shop": true,
	&"chest": true,
	&"cache": true,
	&"rest": true,
}

## Схемы графа: узлы на решётке и рёбра между соседними комнатами.
const GRAPHS: Dictionary = {
	&"row": {
		"nodes": [[0, 0], [1, 0], [2, 0], [3, 0], [4, 0], [5, 0]],
		"edges": [[0, 1], [1, 2], [2, 3], [3, 4], [4, 5]],
	},
	&"L": {
		"nodes": [[0, 0], [1, 0], [2, 0], [2, 1], [2, 2]],
		"edges": [[0, 1], [1, 2], [2, 3], [3, 4]],
	},
	&"T": {
		"nodes": [[1, 0], [0, 1], [1, 1], [2, 1], [1, 2]],
		"edges": [[0, 2], [1, 2], [2, 3], [2, 4]],
	},
	&"U": {
		"nodes": [[0, 0], [0, 1], [0, 2], [1, 2], [2, 2], [2, 1]],
		"edges": [[0, 1], [1, 2], [2, 3], [3, 4], [4, 5]],
	},
	&"Z": {
		"nodes": [[0, 0], [1, 0], [1, 1], [2, 1], [2, 2]],
		"edges": [[0, 1], [1, 2], [2, 3], [3, 4]],
	},
	&"cross": {
		"nodes": [[1, 0], [0, 1], [1, 1], [2, 1], [1, 2], [1, 3]],
		"edges": [[0, 2], [1, 2], [2, 3], [2, 4], [4, 5]],
	},
	&"ring": {
		"nodes": [[0, 0], [1, 0], [2, 0], [2, 1], [1, 1], [0, 1]],
		"edges": [[0, 1], [1, 2], [2, 3], [3, 4], [4, 5], [5, 0]],
	},
	&"grid_loops": {
		"nodes": [[0, 0], [1, 0], [2, 0], [0, 1], [1, 1], [2, 1]],
		"edges": [[0, 1], [1, 2], [0, 3], [1, 4], [2, 5], [3, 4], [4, 5], [3, 0]],
	},
	&"L_loop": {
		"nodes": [[0, 0], [1, 0], [2, 0], [2, 1], [1, 1], [0, 1]],
		"edges": [[0, 1], [1, 2], [2, 3], [3, 4], [4, 5], [5, 0], [1, 4]],
	},
	&"center_sides": {
		"nodes": [[1, 1], [0, 1], [2, 1], [1, 0], [1, 2]],
		"edges": [[0, 1], [0, 2], [0, 3], [0, 4]],
	},
	&"irregular_loops": {
		"nodes": [[0, 0], [1, 0], [2, 0], [2, 1], [0, 1], [1, 1]],
		"edges": [[0, 1], [1, 2], [2, 3], [3, 5], [5, 4], [4, 0], [1, 5]],
	},
}


## Собирает маску, коридоры, зоны, двери, укрытия и стены коридоров.
static func apply(built: Dictionary, rng: RandomNumberGenerator, room_type: StringName) -> void:
	built["layout_ver"] = Config.LAYOUT_VER
	built["partitions"] = []
	built["cores"] = { }
	var service := SERVICE.has(room_type)
	if service:
		_one_room(built, rng)
	elif room_type == &"boss" or room_type == &"miniboss" or room_type == &"elite":
		_one_arena(built, rng)
	else:
		_combat(built, rng, room_type)
	_center(built)
	_zones(built)
	_doors(built, rng, room_type)
	_covers(built, rng, room_type)
	_hazards(built, room_type)
	built["corridor_walls"] = corridor_walls(built)


## Переводит метры в клетки сетки, не меньше нижней границы.
static func _m_to_cells(meters: float) -> int:
	return maxi(5, int(round(meters / Config.GRID_STEP)))


## Случайный размер из списка метров.
static func _pick_m(pool: Array[float], rng: RandomNumberGenerator) -> float:
	return pool[rng.randi() % pool.size()]


## Одна комната снабжения, тайника, медпункта или ящика. Коридоров нет.
static func _one_room(built: Dictionary, rng: RandomNumberGenerator) -> void:
	var side := _m_to_cells(_pick_m(Config.ROOM_SERVICE_M, rng))
	var other := _m_to_cells(_pick_m(Config.ROOM_SERVICE_M, rng))
	var room := _make_room(0, 0, 0, side, other, &"small", rng)
	built["rooms"] = [room]
	built["corridors"] = []
	built["scheme"] = &"single"
	built["shape_kind"] = &"single"
	_paint(built)
	built["lane_cells"] = Config.CORRIDOR_WIDE_CELLS


## Одна крупная комната: командир объекта, командир группы, элита.
static func _one_arena(built: Dictionary, rng: RandomNumberGenerator) -> void:
	var side := _m_to_cells(_pick_m(Config.ROOM_ARENA_M, rng))
	var other := _m_to_cells(_pick_m(Config.ROOM_ARENA_M, rng))
	var room := _make_room(0, 0, 0, side, other, &"large", rng)
	room["shape"] = &"rect"
	built["rooms"] = [room]
	built["corridors"] = []
	built["scheme"] = &"arena"
	built["shape_kind"] = &"arena"
	_paint(built)
	built["lane_cells"] = Config.CORRIDOR_WIDE_CELLS


## Боевое помещение: несколько комнат по схеме архетипа и прямые коридоры.
static func _combat(built: Dictionary, rng: RandomNumberGenerator, room_type: StringName) -> void:
	var spec: Dictionary = Archetypes.room_spec(StringName(built.get("archetype", &"")))
	var nmin := int(spec.get("rooms_min", 3))
	var nmax := int(spec.get("rooms_max", 4))
	var n := clampi(rng.randi_range(nmin, nmax), 3, 4)
	var schemes: Array = spec.get("schemes", [&"row"])
	var scheme: StringName = schemes[rng.randi() % schemes.size()]
	var graph: Dictionary = GRAPHS.get(scheme, GRAPHS[&"row"])
	var nodes: Array = graph["nodes"]
	var edges: Array = []
	for e: Variant in graph["edges"]:
		var a := int((e as Array)[0])
		var b := int((e as Array)[1])
		if a < n and b < n:
			edges.append([a, b])
	var sizes: Array[Vector2i] = []
	var large_n := clampi(rng.randi_range(Config.ROOM_LARGE_MIN, Config.ROOM_LARGE_MAX), 1, mini(2, n - 1))
	var large_ids: Dictionary = { }
	while large_ids.size() < large_n:
		large_ids[rng.randi() % n] = true
	if room_type == &"boss" or room_type == &"miniboss":
		large_ids[0] = true
	for i: int in n:
		var pool: Array[float] = Config.ROOM_SMALL_M
		if large_ids.has(i):
			pool = Config.ROOM_LARGE_M
		sizes.append(
			Vector2i(_m_to_cells(_pick_m(pool, rng)), _m_to_cells(_pick_m(pool, rng)))
		)
	var tech := false
	var gap_short := clampi(
		int(round(rng.randf_range(Config.CORRIDOR_LEN_M.x, Config.CORRIDOR_LEN_M.y) / Config.GRID_STEP)),
		2,
		5
	)
	var origin: Array[Vector2i] = []
	origin.resize(n)
	origin[0] = Vector2i.ZERO
	var seen: Dictionary = { 0: true }
	var q: Array[int] = [0]
	var tree: Array = []
	while not q.is_empty():
		var u: int = q.pop_front()
		for e: Variant in edges:
			var a := int((e as Array)[0])
			var b := int((e as Array)[1])
			var v := b if a == u else (a if b == u else -1)
			if v < 0 or seen.has(v):
				continue
			var dx := int((nodes[v] as Array)[0]) - int((nodes[u] as Array)[0])
			var dz := int((nodes[v] as Array)[1]) - int((nodes[u] as Array)[1])
			if absi(dx) + absi(dz) != 1:
				continue
			origin[v] = _offset(origin[u], sizes[u], sizes[v], dx, dz, gap_short, rng)
			seen[v] = true
			tree.append([u, v, dx, dz, gap_short])
			q.append(v)
	var guard := 0
	while seen.size() < n and guard < 16:
		guard += 1
		var progressed := false
		for i: int in n:
			if seen.has(i):
				continue
			for j: int in n:
				if not seen.has(j):
					continue
				var dx2 := int((nodes[i] as Array)[0]) - int((nodes[j] as Array)[0])
				var dz2 := int((nodes[i] as Array)[1]) - int((nodes[j] as Array)[1])
				if absi(dx2) + absi(dz2) != 1:
					continue
				origin[i] = _offset(origin[j], sizes[j], sizes[i], dx2, dz2, gap_short, rng)
				seen[i] = true
				tree.append([j, i, dx2, dz2, gap_short])
				progressed = true
				break
			if progressed:
				break
		if progressed:
			continue
		for i: int in n:
			if seen.has(i):
				continue
			origin[i] = _offset(origin[0], sizes[0], sizes[i], 1, 0, gap_short, rng)
			seen[i] = true
			tree.append([0, i, 1, 0, gap_short])
			break
	var rooms: Array = []
	for i: int in n:
		var kind := &"large" if large_ids.has(i) else &"small"
		rooms.append(_make_room(i, origin[i].x, origin[i].y, sizes[i].x, sizes[i].y, kind, rng))
	built["rooms"] = rooms
	built["scheme"] = scheme
	built["shape_kind"] = scheme
	var halls: Array = []
	var cw := Config.CORRIDOR_WIDE_CELLS
	for row: Variant in tree:
		var t: Array = row
		halls.append(_link(rooms[int(t[0])], rooms[int(t[1])], int(t[2]), int(t[3]), cw, tech))
	for e: Variant in edges:
		var a := int((e as Array)[0])
		var b := int((e as Array)[1])
		if a >= n or b >= n:
			continue
		var skip := false
		for row: Variant in tree:
			if int((row as Array)[0]) == a and int((row as Array)[1]) == b:
				skip = true
			if int((row as Array)[0]) == b and int((row as Array)[1]) == a:
				skip = true
		if skip:
			continue
		var dx := int((nodes[b] as Array)[0]) - int((nodes[a] as Array)[0])
		var dz := int((nodes[b] as Array)[1]) - int((nodes[a] as Array)[1])
		if absi(dx) + absi(dz) != 1:
			continue
		var hall: Dictionary = _link(rooms[a], rooms[b], dx, dz, cw, tech)
		var ncells: int = (hall.get("cells", { }) as Dictionary).size()
		var length := ncells / maxi(1, cw)
		if length >= 2 and length <= 5:
			halls.append(hall)
	built["corridors"] = halls
	built["lane_cells"] = cw
	_paint(built)


## Ставит соседнюю комнату на той же оси сетки, коридор без поперечного сдвига.
static func _offset(
	from: Vector2i,
	su: Vector2i,
	sv: Vector2i,
	dx: int,
	dz: int,
	gap: int,
	rng: RandomNumberGenerator,
) -> Vector2i:
	# Комнаты на одной оси сетки: коридор прямой, устья без поперечного сдвига.
	var shift := 0
	if rng == null:
		shift = 0
	if dx > 0:
		return Vector2i(from.x + su.x + gap, from.y + (su.y - sv.y) / 2 + shift)
	if dx < 0:
		return Vector2i(from.x - gap - sv.x, from.y + (su.y - sv.y) / 2 + shift)
	if dz > 0:
		return Vector2i(from.x + (su.x - sv.x) / 2 + shift, from.y + su.y + gap)
	return Vector2i(from.x + (su.x - sv.x) / 2 + shift, from.y - gap - sv.y)


## Карточка комнаты: место, размер, крупная или малая, иногда срез угла или ниша.
static func _make_room(
	id: int,
	x: int,
	z: int,
	w: int,
	h: int,
	kind: StringName,
	rng: RandomNumberGenerator,
) -> Dictionary:
	var shape := &"rect"
	var roll := rng.randf()
	if roll < 0.18:
		shape = &"chamfer"
	elif roll < 0.32:
		shape = &"niche"
	return { "id": id, "x": x, "z": z, "w": w, "h": h, "kind": kind, "shape": shape }


## Среди коридоров есть длинный проход.
static func _has_long(halls: Array, cw: int) -> bool:
	for hall: Dictionary in halls:
		var ncells: int = (hall.get("cells", { }) as Dictionary).size()
		var length := ncells / maxi(1, cw)
		if length >= 13:
			return true
	return false


## Прямой коридор между двумя комнатами по оси сетки.
static func _link(
	a: Dictionary,
	b: Dictionary,
	dx: int,
	dz: int,
	cw: int,
	tech: bool,
) -> Dictionary:
	var cells: Dictionary = { }
	var axis := &"x"
	if absi(dx) >= absi(dz):
		var x0 := mini(int(a["x"]) + int(a["w"]), int(b["x"]) + int(b["w"]))
		var x1 := maxi(int(a["x"]), int(b["x"]))
		if int(a["x"]) < int(b["x"]):
			x0 = int(a["x"]) + int(a["w"])
			x1 = int(b["x"])
		else:
			x0 = int(b["x"]) + int(b["w"])
			x1 = int(a["x"])
		var zmid := (
			(
				int(a["z"])
				+ int(a["h"]) / 2
				+ int(b["z"])
				+ int(b["h"]) / 2
			)
			/ 2
		)
		var z0 := zmid - cw / 2
		for x: int in range(mini(x0, x1), maxi(x0, x1)):
			for t: int in cw:
				cells[Vector2i(x, z0 + t)] = true
	else:
		axis = &"z"
		var z0 := 0
		var z1 := 0
		if int(a["z"]) < int(b["z"]):
			z0 = int(a["z"]) + int(a["h"])
			z1 = int(b["z"])
		else:
			z0 = int(b["z"]) + int(b["h"])
			z1 = int(a["z"])
		var xmid := (
			(
				int(a["x"])
				+ int(a["w"]) / 2
				+ int(b["x"])
				+ int(b["w"]) / 2
			)
			/ 2
		)
		var x0 := xmid - cw / 2
		for z: int in range(mini(z0, z1), maxi(z0, z1)):
			for t: int in cw:
				cells[Vector2i(x0 + t, z)] = true
	return {
		"a": int(a["id"]),
		"b": int(b["id"]),
		"tech": tech,
		"axis": axis,
		"cells": cells,
		"clear_m": Config.CORRIDOR_CLEAR_M,
		"inset_m": Config.CORRIDOR_WIDE_INSET_M,
		"outset": false,
	}


## Заливает клетки комнаты в маску. Срез угла снимает углы, ниша добавляет выступ.
static func _fill_room(room: Dictionary, mask: Dictionary) -> void:
	var x0 := int(room["x"])
	var z0 := int(room["z"])
	var w := int(room["w"])
	var h := int(room["h"])
	for z: int in range(z0, z0 + h):
		for x: int in range(x0, x0 + w):
			mask[Vector2i(x, z)] = true
	if StringName(room.get("shape", &"rect")) == &"chamfer" and w >= 6 and h >= 6:
		mask.erase(Vector2i(x0, z0))
		mask.erase(Vector2i(x0 + w - 1, z0))
		mask.erase(Vector2i(x0, z0 + h - 1))
		mask.erase(Vector2i(x0 + w - 1, z0 + h - 1))
	if StringName(room.get("shape", &"rect")) == &"niche":
		var nx := x0 + w / 2 - 1
		var nz := z0 - 2
		for z: int in range(nz, z0):
			for x: int in range(nx, nx + 2):
				mask[Vector2i(x, z)] = true


## Собирает маску из комнат и коридоров. Разрыв связности — комнаты снова прямоугольные.
static func _paint(built: Dictionary) -> void:
	var mask: Dictionary = { }
	for room: Dictionary in built.get("rooms", []):
		_fill_room(room, mask)
	for hall: Dictionary in built.get("corridors", []):
		for cell: Vector2i in (hall.get("cells", { }) as Dictionary).keys():
			mask[cell] = true
	if not RoomShape.connected(mask) and not mask.is_empty():
		mask.clear()
		for room: Dictionary in built.get("rooms", []):
			room["shape"] = &"rect"
			_fill_room(room, mask)
		for hall: Dictionary in built.get("corridors", []):
			for cell: Vector2i in (hall.get("cells", { }) as Dictionary).keys():
				mask[cell] = true
	built["mask"] = mask
	var b := RoomShape.bounds_of(mask)
	built["shape_bounds"] = b
	built["span"] = maxi(
		maxi(absi(b.position.x), absi(b.end.x - 1)),
		maxi(absi(b.position.y), absi(b.end.y - 1)),
	)
	built["radius"] = int(built["span"])


## Сдвигает маску, комнаты и коридоры так, чтобы центр рамки был в нуле сетки.
static func _center(built: Dictionary) -> void:
	var mask: Dictionary = built.get("mask", { })
	if mask.is_empty():
		return
	var b: Rect2i = built.get("shape_bounds", RoomShape.bounds_of(mask))
	var ox := b.position.x + b.size.x / 2
	var oz := b.position.y + b.size.y / 2
	if ox == 0 and oz == 0:
		return
	var nxt: Dictionary = { }
	for cell: Vector2i in mask.keys():
		nxt[Vector2i(cell.x - ox, cell.y - oz)] = true
	built["mask"] = nxt
	for room: Dictionary in built.get("rooms", []):
		room["x"] = int(room["x"]) - ox
		room["z"] = int(room["z"]) - oz
	for hall: Dictionary in built.get("corridors", []):
		var cells: Dictionary = { }
		for cell: Vector2i in (hall.get("cells", { }) as Dictionary).keys():
			cells[Vector2i(cell.x - ox, cell.y - oz)] = true
		hall["cells"] = cells
	var nb := RoomShape.bounds_of(nxt)
	built["shape_bounds"] = nb
	built["span"] = maxi(
		maxi(absi(nb.position.x), absi(nb.end.x - 1)),
		maxi(absi(nb.position.y), absi(nb.end.y - 1)),
	)
	built["radius"] = int(built["span"])


## Номер комнаты на клетках пола. Коридор в zone_of получает −1.
static func _zones(built: Dictionary) -> void:
	var rooms: Array = built.get("rooms", [])
	var zone_of: Dictionary = { }
	var zones: Array = []
	var mask: Dictionary = built.get("mask", { })
	for i: int in rooms.size():
		var room: Dictionary = rooms[i]
		var cells: Array = []
		for z: int in range(int(room["z"]), int(room["z"]) + int(room["h"])):
			for x: int in range(int(room["x"]), int(room["x"]) + int(room["w"])):
				var cell := Vector2i(x, z)
				if mask.has(cell):
					zone_of[cell] = i
					cells.append(cell)
		zones.append(
			{
				"id": i,
				"type": &"dense" if StringName(room.get("kind", &"")) == &"large" else &"sparse",
				"cells": cells.size(),
				"w": int(room["w"]),
				"h": int(room["h"]),
				"index": i + 1,
			}
		)
	for hall: Dictionary in built.get("corridors", []):
		for cell: Vector2i in (hall.get("cells", { }) as Dictionary).keys():
			if not zone_of.has(cell):
				zone_of[cell] = -1
	built["zone_of"] = zone_of
	built["zones"] = zones
	built["entry_zone"] = 0
	built["exit_zone"] = maxi(0, rooms.size() - 1)
	_fog_ids(built)


## Каждая комната и каждый коридор — свой id для затемнения. zone_of коридоров остаётся −1.
static func _fog_ids(built: Dictionary) -> void:
	var fog: Dictionary = (built.get("zone_of", { }) as Dictionary).duplicate()
	var hid := -1
	for hall: Dictionary in built.get("corridors", []):
		var used := false
		for cell: Vector2i in (hall.get("cells", { }) as Dictionary).keys():
			if int(fog.get(cell, 0)) < 0:
				fog[cell] = hid
				used = true
		if used:
			hid -= 1
	built["fog_id"] = fog


## Клетка внутри прямоугольника комнаты.
static func _cell_in_room(room: Dictionary, cell: Vector2i) -> bool:
	return (
		cell.x >= int(room["x"])
		and cell.x < int(room["x"]) + int(room["w"])
		and cell.y >= int(room["z"])
		and cell.y < int(room["z"]) + int(room["h"])
	)


## Клетки комнаты на границе пола: кандидаты дверей с стороной стены.
static func _outer(mask: Dictionary, room: Dictionary) -> Array:
	var out: Array = []
	for z: int in range(int(room["z"]), int(room["z"]) + int(room["h"])):
		for x: int in range(int(room["x"]), int(room["x"]) + int(room["w"])):
			var cell := Vector2i(x, z)
			if not mask.has(cell):
				continue
			for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if not mask.has(cell + step):
					var wall := &"e"
					if step == Vector2i(-1, 0):
						wall = &"w"
					elif step == Vector2i(0, 1):
						wall = &"s"
					elif step == Vector2i(0, -1):
						wall = &"n"
					out.append({ "x": cell.x, "z": cell.y, "wall": wall })
					break
	return out


## Вход в стартовой комнате, выход в дальней, двери противника без прямой линии до входа.
static func _doors(built: Dictionary, rng: RandomNumberGenerator, room_type: StringName) -> void:
	var rooms: Array = built.get("rooms", [])
	var mask: Dictionary = built.get("mask", { })
	if rooms.is_empty() or mask.is_empty():
		built["entry_door"] = { }
		built["player_doors"] = []
		built["enemy_doors"] = []
		return
	var start_i := _start_index(built)
	_number_from(built, start_i)
	if rooms.size() == 1:
		_doors_arena(built, rng, rooms[0], room_type)
		return
	var start: Dictionary = rooms[start_i]
	var entry := _pick_outer(mask, start, &"s", rng)
	if entry.is_empty():
		entry = _pick_outer(mask, start, &"", rng)
	entry["role"] = &"entry"
	entry["slot"] = 0
	var far_i := _farthest(built, start_i)
	var opp := &"n"
	match StringName(entry.get("wall", &"s")):
		&"n":
			opp = &"s"
		&"e":
			opp = &"w"
		&"w":
			opp = &"e"
		_:
			opp = &"n"
	var exit_d := _pick_outer(mask, rooms[far_i], opp, rng)
	if StringName(exit_d.get("wall", &"")) == StringName(entry.get("wall", &"")):
		exit_d = _pick_outer(mask, rooms[far_i], &"", rng)
	exit_d["role"] = &"player"
	exit_d["slot"] = 0
	var enemy: Array = []
	var used: Dictionary = { start_i: true }
	for i: int in rooms.size():
		if i == start_i:
			continue
		if enemy.size() >= 4:
			break
		var door := _pick_outer(mask, rooms[i], &"", rng)
		if door.is_empty():
			continue
		door["role"] = &"enemy"
		door["slot"] = enemy.size()
		if _line_open(mask, _inward(door), _inward(entry)):
			continue
		enemy.append(door)
		used[i] = true
	if enemy.size() < 2 and rooms.size() >= 2:
		for i: int in rooms.size():
			if i == start_i:
				continue
			for wall: StringName in [&"e", &"w", &"n", &"s"]:
				var door2 := _pick_outer(mask, rooms[i], wall, rng)
				if door2.is_empty():
					continue
				if _line_open(mask, _inward(door2), _inward(entry)):
					continue
				door2["role"] = &"enemy"
				door2["slot"] = enemy.size()
				enemy.append(door2)
				if enemy.size() >= 2:
					break
			if enemy.size() >= 2:
				break
	if enemy.size() < 2:
		for i: int in rooms.size():
			if i == start_i:
				continue
			var door3 := _pick_outer(mask, rooms[i], &"", rng)
			if door3.is_empty():
				continue
			door3["role"] = &"enemy"
			door3["slot"] = enemy.size()
			enemy.append(door3)
			if enemy.size() >= 2:
				break
	built["entry_door"] = entry
	built["player_doors"] = [exit_d]
	built["enemy_doors"] = enemy
	built["doors"] = built["player_doors"]
	built["entry_zone"] = int(start.get("index", 1)) - 1
	built["exit_zone"] = int((rooms[far_i] as Dictionary).get("index", rooms.size())) - 1
	built["start_room"] = start_i
	var player := _inward(entry)
	built["player"] = { "x": player.x, "z": player.y }
	var reward := Vector2i(int(rooms[far_i]["x"]) + int(rooms[far_i]["w"]) / 2, int(rooms[far_i]["z"]) + int(rooms[far_i]["h"]) / 2)
	built["reward"] = { "x": reward.x, "z": reward.y }
	if room_type == &"boss" or room_type == &"miniboss":
		var big := start_i
		for i: int in rooms.size():
			if StringName(rooms[i].get("kind", &"")) == &"large":
				big = i
				break
		var rc: Dictionary = rooms[big]
		built["boss_cell"] = {
			"x": int(rc["x"]) + int(rc["w"]) / 2,
			"z": int(rc["z"]) + int(rc["h"]) / 2,
		}
	var spawns: Array = []
	for door: Dictionary in enemy:
		var inner := _inward(door)
		spawns.append({ "x": inner.x, "z": inner.y, "via": &"door" })
	if bool(built.get("rope", false)):
		var cell := _room_floor_spot(mask, start, 2)
		spawns.append({ "x": cell.x, "z": cell.y, "via": &"rope" })
	built["spawns"] = spawns
	_kit_crate(built, room_type)


## Двери одной арены: вход с одной стены, свита с других.
static func _doors_arena(
	built: Dictionary,
	rng: RandomNumberGenerator,
	room: Dictionary,
	room_type: StringName,
) -> void:
	var mask: Dictionary = built.get("mask", { })
	var entry := _pick_outer(mask, room, &"s", rng)
	if entry.is_empty():
		entry = _pick_outer(mask, room, &"", rng)
	entry["role"] = &"entry"
	entry["slot"] = 0
	var opp := &"n"
	match StringName(entry.get("wall", &"s")):
		&"n":
			opp = &"s"
		&"e":
			opp = &"w"
		&"w":
			opp = &"e"
		_:
			opp = &"n"
	var exit_d := _pick_outer(mask, room, opp, rng)
	exit_d["role"] = &"player"
	exit_d["slot"] = 0
	var enemy: Array = []
	var used: Dictionary = { StringName(entry.get("wall", &"s")): true, opp: true }
	for wall: StringName in [&"e", &"w", &"n", &"s"]:
		if used.has(wall):
			continue
		var door := _pick_outer(mask, room, wall, rng)
		if door.is_empty():
			continue
		if StringName(door.get("wall", &"")) == StringName(entry.get("wall", &"")):
			continue
		door["role"] = &"enemy"
		door["slot"] = enemy.size()
		enemy.append(door)
		used[StringName(door.get("wall", wall))] = true
		if enemy.size() >= 2:
			break
	if enemy.size() < 2:
		for wall2: StringName in [&"e", &"w", &"n", &"s"]:
			if used.has(wall2):
				continue
			var door2 := _pick_outer(mask, room, wall2, rng)
			if door2.is_empty():
				continue
			door2["role"] = &"enemy"
			door2["slot"] = enemy.size()
			enemy.append(door2)
			if enemy.size() >= 2:
				break
	built["entry_door"] = entry
	built["player_doors"] = [exit_d]
	built["enemy_doors"] = enemy
	built["doors"] = built["player_doors"]
	built["entry_zone"] = 0
	built["exit_zone"] = 0
	built["start_room"] = 0
	var player := _inward(entry)
	built["player"] = { "x": player.x, "z": player.y }
	built["reward"] = {
		"x": int(room["x"]) + int(room["w"]) / 2,
		"z": int(room["z"]) + int(room["h"]) / 2,
	}
	if room_type == &"boss" or room_type == &"miniboss":
		built["boss_cell"] = {
			"x": int(room["x"]) + int(room["w"]) / 2,
			"z": int(room["z"]) + int(room["h"]) / 2,
		}
	var spawns: Array = []
	for door3: Dictionary in enemy:
		var inner := _inward(door3)
		spawns.append({ "x": inner.x, "z": inner.y, "via": &"door" })
	built["spawns"] = spawns
	_kit_crate(built, room_type)


## Ящик с двумя аптечками у входа игрока. Только командир объекта.
static func _kit_crate(built: Dictionary, room_type: StringName) -> void:
	built["kit_crate"] = { }
	if room_type != &"boss":
		return
	var entry: Dictionary = built.get("entry_door", { })
	if entry.is_empty():
		return
	var cell := _inward(entry)
	var mask: Dictionary = built.get("mask", { })
	if not mask.has(cell):
		return
	built["kit_crate"] = { "x": cell.x, "z": cell.y, "n": Config.BOSS_KIT_N }


## Комната с наименьшим z — стартовая до нумерации.
static func _start_index(built: Dictionary) -> int:
	var rooms: Array = built.get("rooms", [])
	var best := 0
	var best_z := 999
	for i: int in rooms.size():
		var z := int(rooms[i]["z"])
		if z < best_z:
			best_z = z
			best = i
	return best


## Нумерует комнаты по шагам коридоров от старта.
static func _number_from(built: Dictionary, start_i: int) -> void:
	var rooms: Array = built.get("rooms", [])
	var dist: Dictionary = { start_i: 0 }
	var q: Array[int] = [start_i]
	while not q.is_empty():
		var u: int = q.pop_front()
		for hall: Dictionary in built.get("corridors", []):
			var a := int(hall.get("a", -1))
			var b := int(hall.get("b", -1))
			var v := b if a == u else (a if b == u else -1)
			if v < 0 or dist.has(v):
				continue
			dist[v] = int(dist[u]) + 1
			q.append(v)
	var order: Array = []
	for i: int in rooms.size():
		order.append(i)
	order.sort_custom(
		func(a: int, b: int) -> bool:
			return int(dist.get(a, 99)) < int(dist.get(b, 99))
	)
	for k: int in order.size():
		rooms[int(order[k])]["index"] = k + 1


## Комната с наибольшим номером после нумерации от старта.
static func _farthest(built: Dictionary, start_i: int) -> int:
	var best := start_i
	var best_i := 0
	for room: Dictionary in built.get("rooms", []):
		var idx := int(room.get("index", 1))
		if idx > best_i:
			best_i = idx
			best = int(room.get("id", 0))
	return best


## Случайная внешняя клетка комнаты, лучше на заданной стене и не в углу.
static func _pick_outer(
	mask: Dictionary,
	room: Dictionary,
	prefer: StringName,
	rng: RandomNumberGenerator,
) -> Dictionary:
	var all: Array = _outer(mask, room)
	if all.is_empty():
		return { }
	var pool: Array = []
	for row: Dictionary in all:
		if prefer != &"" and StringName(row.get("wall", &"")) != prefer:
			continue
		var cell := Vector2i(int(row["x"]), int(row["z"]))
		var along := Vector2i(1, 0) if StringName(row.get("wall", &"n")) == &"n" or StringName(row.get("wall", &"")) == &"s" else Vector2i(0, 1)
		if not mask.has(cell + along) or not mask.has(cell - along):
			continue
		pool.append(row)
	if pool.is_empty():
		for row: Dictionary in all:
			if prefer == &"" or StringName(row.get("wall", &"")) == prefer:
				pool.append(row)
	if pool.is_empty():
		pool = all
	return (pool[rng.randi() % pool.size()] as Dictionary).duplicate()


## Клетка сразу внутри от двери.
static func door_inward(door: Dictionary) -> Vector2i:
	return _inward(door)


## Между двумя клетками на одной оси все клетки — пол.
static func straight_open(mask: Dictionary, a: Vector2i, b: Vector2i) -> bool:
	return _line_open(mask, a, b)


## Клетка на шаг внутрь от двери по стороне стены.
static func _inward(door: Dictionary) -> Vector2i:
	var cell := Vector2i(int(door.get("x", 0)), int(door.get("z", 0)))
	match StringName(door.get("wall", &"n")):
		&"s":
			return cell + Vector2i(0, -1)
		&"e":
			return cell + Vector2i(-1, 0)
		&"w":
			return cell + Vector2i(1, 0)
		_:
			return cell + Vector2i(0, 1)


## Прямая по оси сетки от одной клетки до другой целиком на полу.
static func _line_open(mask: Dictionary, a: Vector2i, b: Vector2i) -> bool:
	if a.x != b.x and a.y != b.y:
		return false
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y))
	if n <= 1:
		return true
	for i: int in n + 1:
		var t := float(i) / float(n)
		var cell := Vector2i(
			int(round(lerpf(float(a.x), float(b.x), t))),
			int(round(lerpf(float(a.y), float(b.y), t))),
		)
		if not mask.has(cell):
			return false
	return true


## Клетка пола внутри комнаты со сдвигом от угла.
static func _room_floor_spot(mask: Dictionary, room: Dictionary, inset: int) -> Vector2i:
	var x := int(room["x"]) + clampi(inset, 1, int(room["w"]) / 2)
	var z := int(room["z"]) + clampi(inset, 1, int(room["h"]) / 2)
	var cell := Vector2i(x, z)
	if mask.has(cell):
		return cell
	return Vector2i(int(room["x"]) + 1, int(room["z"]) + 1)


## Ставит укрытия через cover_stamp.gd (расстановка укрытий).
static func _covers(built: Dictionary, rng: RandomNumberGenerator, room_type: StringName) -> void:
	CoverStamp.apply(built, rng, room_type)


## Клетки коридоров и дверей.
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
	return out


## После добавления клетки все устья ещё связаны по полу.
static func _aisle_ok(mask: Dictionary, blocked: Dictionary, add: Vector2i, mouths: Dictionary) -> bool:
	var trial := blocked.duplicate()
	trial[add] = true
	var keys: Array = mouths.keys()
	if keys.size() < 2:
		return true
	var from: Vector2i = keys[0]
	var seen: Dictionary = { from: true }
	var q: Array[Vector2i] = [from]
	while not q.is_empty():
		var cur: Vector2i = q.pop_front()
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nxt := cur + step
			if seen.has(nxt) or not mask.has(nxt) or trial.has(nxt):
				continue
			seen[nxt] = true
			q.append(nxt)
	for key: Vector2i in keys:
		if not seen.has(key):
			return false
	return true


## Подменяет вид укрытий по объекту: колонна, ящик, дерево.
static func _biome_materials(covers: Array, biome: int, room_type: StringName) -> void:
	var elite := room_type == &"elite" or room_type == &"boss" or room_type == &"miniboss"
	var metal := 0
	for row: Dictionary in covers:
		var kind := StringName(row.get("kind", &"wood"))
		if biome == 1 and kind == &"column":
			row["kind"] = &"box"
			kind = &"box"
		if biome == 0 and kind == &"column" and not elite:
			row["kind"] = &"wood"
			kind = &"wood"
		if biome == 0 and kind == &"box":
			metal += 1
			if metal > 1:
				row["kind"] = &"wood"


## На текущей версии штампа очищает опасности. Старый путь кладёт их в центр комнат.
static func _hazards(built: Dictionary, _room_type: StringName) -> void:
	if int(built.get("layout_ver", 0)) >= 2:
		built["hazards"] = []
		built["gate"] = { }
		built["switch"] = { }
		built["turret"] = { }
		return
	var id := StringName(built.get("archetype", &""))
	var list: Array = Archetypes.plan(id).get("hazards", [])
	var start := int(built.get("start_room", 0))
	var rooms: Array = built.get("rooms", [])
	var mask: Dictionary = built.get("mask", { })
	var mouths := _mouths(built)
	var roles: Dictionary = built.get("room_roles", { })
	var out: Array = []
	var ri := 0
	for hz: Variant in list:
		for _try: int in rooms.size():
			ri = (ri + 1) % maxi(1, rooms.size())
			if ri == start:
				continue
			var tagged: Array = roles.get(ri, [])
			if tagged.has(&"rest"):
				continue
			var room: Dictionary = rooms[ri]
			var cell := Vector2i(
				int(room["x"]) + int(room["w"]) / 2,
				int(room["z"]) + int(room["h"]) / 2,
			)
			if mask.has(cell) and not mouths.has(cell):
				out.append({ "kind": StringName(hz), "x": cell.x, "z": cell.y })
				break
	built["hazards"] = out


## Стены коридора по сетке, без выступов.
static func corridor_walls(built: Dictionary) -> Array:
	var out: Array = []
	var step := Config.GRID_STEP
	for hall: Dictionary in built.get("corridors", []):
		var cells: Array = (hall.get("cells", { }) as Dictionary).keys()
		if cells.is_empty():
			continue
		var min_x := 99
		var max_x := -99
		var min_z := 99
		var max_z := -99
		for cell: Vector2i in cells:
			min_x = mini(min_x, cell.x)
			max_x = maxi(max_x, cell.x)
			min_z = mini(min_z, cell.y)
			max_z = maxi(max_z, cell.y)
		var inset := float(hall.get("inset_m", Config.CORRIDOR_WIDE_INSET_M))
		var outset := bool(hall.get("outset", false))
		var axis := StringName(hall.get("axis", &"x"))
		var thick := Config.WALL_THICKNESS
		var h := Config.WALL_HEIGHT
		if axis == &"x":
			var z0 := float(min_z) * step - step * 0.5
			var z1 := float(max_z) * step + step * 0.5
			if outset:
				z0 -= inset
				z1 += inset
			else:
				z0 += inset
				z1 -= inset
			var x0 := float(min_x) * step - step * 0.5
			var x1 := float(max_x) * step + step * 0.5
			out.append({ "min": Vector2(x0, z0 - thick * 0.5), "max": Vector2(x1, z0 + thick * 0.5) })
			out.append({ "min": Vector2(x0, z1 - thick * 0.5), "max": Vector2(x1, z1 + thick * 0.5) })
		else:
			var x0 := float(min_x) * step - step * 0.5
			var x1 := float(max_x) * step + step * 0.5
			if outset:
				x0 -= inset
				x1 += inset
			else:
				x0 += inset
				x1 -= inset
			var z0 := float(min_z) * step - step * 0.5
			var z1 := float(max_z) * step + step * 0.5
			out.append({ "min": Vector2(x0 - thick * 0.5, z0), "max": Vector2(x0 + thick * 0.5, z1) })
			out.append({ "min": Vector2(x1 - thick * 0.5, z0), "max": Vector2(x1 + thick * 0.5, z1) })
		var _h := h
	return out


## Зажим в просвете коридора: стены, не клетки.
static func clamp_inside(built: Dictionary, at: Vector3, pad: float) -> Vector3:
	var cell := RoomShape.cell_of(at)
	for hall: Dictionary in built.get("corridors", []):
		if not (hall.get("cells", { }) as Dictionary).has(cell):
			continue
		var clear := float(hall.get("clear_m", Config.CORRIDOR_CLEAR_M)) * 0.5 - pad
		if StringName(hall.get("axis", &"x")) == &"x":
			var zs: Array = []
			for c: Vector2i in (hall.get("cells", { }) as Dictionary).keys():
				zs.append(float(c.y) * Config.GRID_STEP)
			if zs.is_empty():
				return at
			zs.sort()
			var midz: float = (float(zs[0]) + float(zs[zs.size() - 1])) * 0.5
			at.z = clampf(at.z, midz - clear, midz + clear)
		else:
			var xs: Array = []
			for c: Vector2i in (hall.get("cells", { }) as Dictionary).keys():
				xs.append(float(c.x) * Config.GRID_STEP)
			if xs.is_empty():
				return at
			xs.sort()
			var midx: float = (float(xs[0]) + float(xs[xs.size() - 1])) * 0.5
			at.x = clampf(at.x, midx - clear, midx + clear)
		return at
	return at
