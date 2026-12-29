## Маска клеток пола и контур стен помещения.
## Зовут room_graph.gd, room_shell.gd, room_fog.gd. extends Object. Форма не квадрат оболочки.
## Док: docs/ARCHETYPES.md
extends Object

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")

## Схемы графа, которые может взять архетип.
const FORMS: Dictionary = {
	&"wh_dock": [&"row", &"L"],
	&"wh_maze": [&"grid_loops", &"L_loop"],
	&"wh_office": [&"L", &"T"],
	&"wh_cold": [&"U", &"center_sides"],
	&"sh_line": [&"row", &"T"],
	&"sh_hall": [&"row", &"Z"],
	&"sh_booth": [&"L", &"T"],
	&"sh_tools": [&"cross", &"center_sides"],
	&"yd_load": [&"cross", &"ring"],
	&"yd_park": [&"U", &"ring"],
	&"yd_fence": [&"L", &"U"],
	&"yd_ruin": [&"irregular_loops", &"ring"],
}

## Формы одной комнаты элиты на старом пути.
const ELITE_FORMS: Array[StringName] = [&"ring_column", &"long_niches", &"irregular_pockets"]

## Формы, где ширина прохода берётся как у коридора.
const CORRIDOR_FORMS: Dictionary = {
	&"corridor": true,
	&"corridor_z": true,
	&"corridor_pockets": true,
	&"maze_rect": true,
	&"maze_L": true,
}


## Варианты схемы архетипа. Элита и командир — те же схемы объекта.
static func variants(arch_id: StringName, _room_type: StringName, _biome: int) -> Array:
	return FORMS.get(arch_id, [&"L", &"T"])


## Собирает маску пола и ядро стен по имени формы, затем поворачивает.
static func make(
	kind: StringName,
	width_m: Vector2,
	length_m: Vector2,
	rng: RandomNumberGenerator,
) -> Dictionary:
	var lane := Config.LANE_CELLS_CORRIDOR if CORRIDOR_FORMS.has(kind) else Config.LANE_CELLS
	var w := _span(rng.randf_range(width_m.x, width_m.y), lane)
	var l := _span(rng.randf_range(length_m.x, length_m.y), lane)
	if kind == &"rect_long" or kind == &"maze_rect" or kind == &"rect_wide":
		if w == l:
			l = w + 2
		if kind == &"rect_wide" and w < l:
			var swap := w
			w = l
			l = swap
		elif kind != &"rect_wide" and l < w:
			var hold := w
			w = l
			l = hold
	var mask: Dictionary = { }
	var cores: Dictionary = { }
	match kind:
		&"L", &"maze_L":
			_fill_l_form(mask, w, l, lane)
		&"T":
			_fill_t_form(mask, w, l, lane)
		&"U":
			_fill_u_form(mask, w, l, lane)
		&"cross":
			_fill_cross(mask, w, l, lane)
		&"octagon":
			_fill_octagon(mask, w, l)
		&"trap":
			_fill_trap(mask, w, l, rng)
		&"hall_niches", &"rect_niche", &"long_pockets", &"long_niches":
			_fill_rect(mask, w, l)
			_add_pockets(mask, w, l, lane, 1 if kind == &"rect_niche" else 2, rng)
		&"corridor":
			_fill_corridor(mask, w, l, lane)
		&"corridor_z":
			_fill_z(mask, w, l, lane)
		&"corridor_pockets":
			_fill_corridor(mask, w, l, lane)
			_add_pockets(mask, maxi(w, l), mini(w, l), lane, 2, rng)
		&"ring", &"island", &"ring_column":
			_fill_rect(mask, w, l)
			_cut_core(mask, cores, w, l, lane)
		&"guardhouse":
			_fill_rect(mask, w, l)
			_add_guard(mask, w, l, lane)
		&"irregular", &"irregular_pockets":
			_fill_rect(mask, w, l)
			_carve(mask, w, l, lane, rng)
			if kind == &"irregular_pockets":
				_add_pockets(mask, w, l, lane, 2, rng)
		_:
			_fill_rect(mask, w, l)
	var turns := rng.randi() % 4
	mask = _rotate(mask, turns)
	cores = _rotate(cores, turns)
	if not connected(mask):
		mask.clear()
		_fill_rect(mask, w + 2, l + 2)
		cores.clear()
	if is_square_fill(mask):
		var b0 := bounds_of(mask)
		mask.erase(Vector2i(b0.position.x, b0.position.y))
		if not connected(mask):
			mask[Vector2i(b0.position.x, b0.position.y)] = true
			l += 1
			_fill_rect(mask, w, l)
	var bounds := bounds_of(mask)
	return {
		"kind": kind,
		"mask": mask,
		"cores": cores,
		"lane": lane,
		"turns": turns,
		"width_cells": w,
		"length_cells": l,
		"bounds": bounds,
		"min_x": bounds.position.x,
		"max_x": bounds.end.x - 1,
		"min_z": bounds.position.y,
		"max_z": bounds.end.y - 1,
	}


## Метры в клетки, не уже прохода плюс запас.
static func _span(meters: float, lane: int) -> int:
	return maxi(lane + 4, int(round(meters / Config.GRID_STEP)))


## Прямоугольник пола вокруг нуля сетки.
static func _fill_rect(mask: Dictionary, w: int, l: int) -> void:
	var hx := int(floor(float(w - 1) * 0.5))
	var hz := int(floor(float(l - 1) * 0.5))
	for z: int in range(-hz, -hz + l):
		for x: int in range(-hx, -hx + w):
			mask[Vector2i(x, z)] = true


## Пол буквой Г.
static func _fill_l_form(mask: Dictionary, w: int, l: int, lane: int) -> void:
	var hx := int(floor(float(w - 1) * 0.5))
	var hz := int(floor(float(l - 1) * 0.5))
	var arm := maxi(lane, int(round(float(w) * 0.45)))
	for z: int in range(-hz, -hz + l):
		for x: int in range(-hx, -hx + arm):
			mask[Vector2i(x, z)] = true
	for z: int in range(-hz, -hz + arm):
		for x: int in range(-hx, -hx + w):
			mask[Vector2i(x, z)] = true


## Пол буквой Т.
static func _fill_t_form(mask: Dictionary, w: int, l: int, lane: int) -> void:
	var hx := int(floor(float(w - 1) * 0.5))
	var hz := int(floor(float(l - 1) * 0.5))
	var bar := maxi(lane, int(round(float(l) * 0.38)))
	var stem := maxi(lane, int(round(float(w) * 0.38)))
	for z: int in range(-hz, -hz + bar):
		for x: int in range(-hx, -hx + w):
			mask[Vector2i(x, z)] = true
	var sx := -int(floor(float(stem - 1) * 0.5))
	for z: int in range(-hz, -hz + l):
		for x: int in range(sx, sx + stem):
			mask[Vector2i(x, z)] = true


## Пол буквой П.
static func _fill_u_form(mask: Dictionary, w: int, l: int, lane: int) -> void:
	var hx := int(floor(float(w - 1) * 0.5))
	var hz := int(floor(float(l - 1) * 0.5))
	var arm := maxi(lane, int(round(float(w) * 0.32)))
	var base := maxi(lane, int(round(float(l) * 0.32)))
	for z: int in range(-hz, -hz + l):
		for x: int in range(-hx, -hx + arm):
			mask[Vector2i(x, z)] = true
		for x: int in range(-hx + w - arm, -hx + w):
			mask[Vector2i(x, z)] = true
	for z: int in range(-hz + l - base, -hz + l):
		for x: int in range(-hx, -hx + w):
			mask[Vector2i(x, z)] = true


## Пол крестом.
static func _fill_cross(mask: Dictionary, w: int, l: int, lane: int) -> void:
	var hx := int(floor(float(w - 1) * 0.5))
	var hz := int(floor(float(l - 1) * 0.5))
	var arm := maxi(lane, mini(w, l) / 3)
	var sx := -int(floor(float(arm - 1) * 0.5))
	var sz := -int(floor(float(arm - 1) * 0.5))
	for z: int in range(sz, sz + arm):
		for x: int in range(-hx, -hx + w):
			mask[Vector2i(x, z)] = true
	for z: int in range(-hz, -hz + l):
		for x: int in range(sx, sx + arm):
			mask[Vector2i(x, z)] = true


## Прямоугольник со срезанными углами.
static func _fill_octagon(mask: Dictionary, w: int, l: int) -> void:
	_fill_rect(mask, w, l)
	var cut := maxi(1, mini(w, l) / 4)
	var hx := int(floor(float(w - 1) * 0.5))
	var hz := int(floor(float(l - 1) * 0.5))
	var x0 := -hx
	var x1 := -hx + w - 1
	var z0 := -hz
	var z1 := -hz + l - 1
	for d: int in cut:
		for i: int in cut - d:
			mask.erase(Vector2i(x0 + d, z0 + i))
			mask.erase(Vector2i(x1 - d, z0 + i))
			mask.erase(Vector2i(x0 + d, z1 - i))
			mask.erase(Vector2i(x1 - d, z1 - i))


## Трапеция: ряды пола сужаются к одному краю.
static func _fill_trap(mask: Dictionary, w: int, l: int, rng: RandomNumberGenerator) -> void:
	var hz := int(floor(float(l - 1) * 0.5))
	var narrow := maxi(w / 2, 5)
	if rng.randf() < 0.5:
		narrow = maxi(w / 2 + 1, 6)
	for zi: int in l:
		var t := float(zi) / float(maxi(1, l - 1))
		var row := int(round(lerpf(float(narrow), float(w), t)))
		row = maxi(5, row)
		var x0 := -int(floor(float(row - 1) * 0.5))
		for x: int in range(x0, x0 + row):
			mask[Vector2i(x, -hz + zi)] = true


## Узкий прямой коридор.
static func _fill_corridor(mask: Dictionary, w: int, l: int, lane: int) -> void:
	var long := maxi(w, l)
	var hz := int(floor(float(long - 1) * 0.5))
	var sx := -int(floor(float(lane - 1) * 0.5))
	for z: int in range(-hz, -hz + long):
		for x: int in range(sx, sx + lane):
			mask[Vector2i(x, z)] = true


## Коридор буквой Z.
static func _fill_z(mask: Dictionary, w: int, l: int, lane: int) -> void:
	var long := maxi(w, l)
	var hz := int(floor(float(long - 1) * 0.5))
	var span := maxi(lane + 4, mini(w, l))
	var left := -int(floor(float(span - 1) * 0.5))
	var third := long / 3
	for z: int in range(-hz, -hz + third + lane):
		for x: int in range(left, left + lane):
			mask[Vector2i(x, z)] = true
	for z: int in range(-hz + third, -hz + third + lane):
		for x: int in range(left, left + span):
			mask[Vector2i(x, z)] = true
	for z: int in range(-hz + third, -hz + long):
		for x: int in range(left + span - lane, left + span):
			mask[Vector2i(x, z)] = true


## Ниши по сторонам прямоугольника.
static func _add_pockets(
	mask: Dictionary,
	w: int,
	l: int,
	lane: int,
	sides: int,
	rng: RandomNumberGenerator,
) -> void:
	var hx := int(floor(float(w - 1) * 0.5))
	var hz := int(floor(float(l - 1) * 0.5))
	var depth := maxi(lane, 2)
	var wide := maxi(lane + 1, 3)
	var places: Array[Vector2i] = [
		Vector2i(0, -hz - 1),
		Vector2i(0, hz + 1),
		Vector2i(-hx - 1, 0),
		Vector2i(hx + 1, 0),
	]
	var n := mini(sides, places.size())
	for i: int in n:
		var at: Vector2i = places[(rng.randi() + i) % places.size()]
		for dz: int in range(-wide / 2, wide / 2 + 1):
			for dx: int in range(-wide / 2, wide / 2 + 1):
				if at.y < -hz:
					if dz > 0:
						continue
					mask[Vector2i(at.x + dx, at.y + dz)] = true
				elif at.y > hz:
					if dz < 0:
						continue
					mask[Vector2i(at.x + dx, at.y + dz)] = true
				elif at.x < -hx:
					if dx > 0:
						continue
					mask[Vector2i(at.x + dx, at.y + dz)] = true
				else:
					if dx < 0:
						continue
					mask[Vector2i(at.x + dx, at.y + dz)] = true
	var _d := depth


## Выступ-караулка с одной стороны прямоугольника.
static func _add_guard(mask: Dictionary, w: int, l: int, lane: int) -> void:
	var hx := int(floor(float(w - 1) * 0.5))
	var hz := int(floor(float(l - 1) * 0.5))
	var s := maxi(lane, 3)
	for z: int in range(hz + 1, hz + 1 + s):
		for x: int in range(-s / 2, s / 2 + 1):
			mask[Vector2i(x, z)] = true
	var _hx := hx


## Вырезает ядро в центре: пол вокруг, клетки ядра — стены.
static func _cut_core(mask: Dictionary, cores: Dictionary, w: int, l: int, lane: int) -> void:
	var side := maxi(3, mini(w, l) - 2 * lane - 1)
	if side % 2 == 0:
		side -= 1
	side = maxi(3, side)
	var h := side / 2
	for z: int in range(-h, h + 1):
		for x: int in range(-h, h + 1):
			var cell := Vector2i(x, z)
			if mask.has(cell):
				mask.erase(cell)
				cores[cell] = true


## Срезает случайные углы, не сужая проход ниже ширины полосы.
static func _carve(mask: Dictionary, w: int, l: int, lane: int, rng: RandomNumberGenerator) -> void:
	var hx := int(floor(float(w - 1) * 0.5))
	var hz := int(floor(float(l - 1) * 0.5))
	var cuts := rng.randi_range(2, 4)
	for _i: int in cuts:
		var corner := rng.randi() % 4
		var depth := rng.randi_range(1, maxi(1, mini(w, l) / 5))
		for d: int in depth:
			for i: int in depth - d:
				var cell := Vector2i.ZERO
				match corner:
					0:
						cell = Vector2i(-hx + d, -hz + i)
					1:
						cell = Vector2i(hx - d, -hz + i)
					2:
						cell = Vector2i(-hx + d, hz - i)
					_:
						cell = Vector2i(hx - d, hz - i)
				if _width_at(mask, cell, lane):
					continue
				mask.erase(cell)
	var _lane := lane


## В этой клетке проход уже полосы и по X, и по Z.
static func _width_at(mask: Dictionary, cell: Vector2i, lane: int) -> bool:
	if not mask.has(cell):
		return false
	return _run(mask, cell, Vector2i(1, 0)) < lane and _run(mask, cell, Vector2i(0, 1)) < lane


## Длина непрерывного пола через клетку вдоль оси.
static func _run(mask: Dictionary, cell: Vector2i, dir: Vector2i) -> int:
	var n := 1
	var a := cell + dir
	while mask.has(a):
		n += 1
		a += dir
	var b := cell - dir
	while mask.has(b):
		n += 1
		b -= dir
	return n


## Поворот набора клеток на четверть оборота.
static func _rotate(src: Dictionary, turns: int) -> Dictionary:
	var out: Dictionary = { }
	for key: Vector2i in src.keys():
		var x := key.x
		var z := key.y
		for _t: int in posmod(turns, 4):
			var nx := z
			var nz := -x
			x = nx
			z = nz
		out[Vector2i(x, z)] = true
	return out


## Рамка клеток маски.
static func bounds_of(mask: Dictionary) -> Rect2i:
	if mask.is_empty():
		return Rect2i(-1, -1, 3, 3)
	var min_x := 99
	var max_x := -99
	var min_z := 99
	var max_z := -99
	for key: Vector2i in mask.keys():
		min_x = mini(min_x, key.x)
		max_x = maxi(max_x, key.x)
		min_z = mini(min_z, key.y)
		max_z = maxi(max_z, key.y)
	return Rect2i(min_x, min_z, max_x - min_x + 1, max_z - min_z + 1)


## Все клетки пола связаны шагом по стороне.
static func connected(mask: Dictionary) -> bool:
	if mask.is_empty():
		return false
	var start: Vector2i = mask.keys()[0]
	var seen: Dictionary = { }
	var queue: Array[Vector2i] = [start]
	seen[start] = true
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nxt := cell + step
			if not mask.has(nxt) or seen.has(nxt):
				continue
			seen[nxt] = true
			queue.append(nxt)
	return seen.size() == mask.size()


## В каждой клетке пола хотя бы одна ось не уже полосы.
static func lane_ok(mask: Dictionary, lane: int) -> bool:
	for key: Vector2i in mask.keys():
		var ew := _run(mask, key, Vector2i(1, 0))
		var ns := _run(mask, key, Vector2i(0, 1))
		if maxi(ew, ns) < lane:
			return false
	return true


## Маска — полный квадрат без вырезов.
static func is_square_fill(mask: Dictionary) -> bool:
	var b := bounds_of(mask)
	if b.size.x != b.size.y:
		return false
	return mask.size() == b.size.x * b.size.y


## Клетка сетки в мировые координаты.
static func world_cell(cell: Vector2i, y: float = 0.0) -> Vector3:
	return Vector3(float(cell.x) * Config.GRID_STEP, y, float(cell.y) * Config.GRID_STEP)


## Мировая точка в клетку сетки.
static func cell_of(at: Vector3) -> Vector2i:
	return Vector2i(int(round(at.x / Config.GRID_STEP)), int(round(at.z / Config.GRID_STEP)))


## Клетка есть в маске пола.
static func on_floor(mask: Dictionary, cell: Vector2i) -> bool:
	return mask.has(cell)


## По полу можно дойти от одной клетки до другой.
static func path_exists(mask: Dictionary, a: Vector2i, b: Vector2i) -> bool:
	if not mask.has(a) or not mask.has(b):
		return false
	var seen: Dictionary = { a: true }
	var queue: Array[Vector2i] = [a]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		if cell == b:
			return true
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nxt := cell + step
			if not mask.has(nxt) or seen.has(nxt):
				continue
			seen[nxt] = true
			queue.append(nxt)
	return false


## Клетки контура: пол, сосед — не пол. Не внутренний угол проёма.
static func contour_runs(mask: Dictionary) -> Array:
	var cells: Dictionary = { }
	for key: Vector2i in mask.keys():
		for pair: Array in [
			[&"n", Vector2i(0, -1)],
			[&"s", Vector2i(0, 1)],
			[&"e", Vector2i(1, 0)],
			[&"w", Vector2i(-1, 0)],
		]:
			var wall := StringName(pair[0])
			var step: Vector2i = pair[1]
			if mask.has(key + step):
				continue
			var id := "%s:%d:%d" % [String(wall), key.x, key.y]
			cells[id] = { "cell": key, "wall": wall }
	var used: Dictionary = { }
	var runs: Array = []
	for id: String in cells.keys():
		if used.has(id):
			continue
		var seed: Dictionary = cells[id]
		var wall: StringName = seed["wall"]
		var along := Vector2i(1, 0) if wall == &"n" or wall == &"s" else Vector2i(0, 1)
		var start: Vector2i = seed["cell"]
		while true:
			var prev: Vector2i = start - along
			var pid := "%s:%d:%d" % [String(wall), prev.x, prev.y]
			if not cells.has(pid):
				break
			start = prev
		var row: Array = []
		var cursor := start
		while true:
			var cid := "%s:%d:%d" % [String(wall), cursor.x, cursor.y]
			if not cells.has(cid):
				break
			used[cid] = true
			row.append(cursor)
			cursor += along
		if row.size() >= 3:
			runs.append({ "wall": wall, "cells": row })
	return runs


## Непрерывные куски стены, включая короткие. Двери режут кусок.
static func merged_walls(mask: Dictionary, doors: Dictionary) -> Array:
	var runs: Array = []
	for wall: StringName in [&"n", &"s", &"e", &"w"]:
		var along := Vector2i(1, 0) if wall == &"n" or wall == &"s" else Vector2i(0, 1)
		var outward := Vector2i(0, -1)
		match wall:
			&"s":
				outward = Vector2i(0, 1)
			&"e":
				outward = Vector2i(1, 0)
			&"w":
				outward = Vector2i(-1, 0)
		var seen: Dictionary = { }
		for key: Vector2i in mask.keys():
			var mark := "%s:%d:%d" % [String(wall), key.x, key.y]
			if seen.has(mark) or not _edge_of(mask, key, outward) or doors.has(mark):
				continue
			var start := key
			while true:
				var prev: Vector2i = start - along
				var pmark := "%s:%d:%d" % [String(wall), prev.x, prev.y]
				if not _edge_of(mask, prev, outward) or doors.has(pmark) or seen.has(pmark):
					break
				start = prev
			var row: Array = []
			var cursor := start
			while _edge_of(mask, cursor, outward):
				var cmark := "%s:%d:%d" % [String(wall), cursor.x, cursor.y]
				if doors.has(cmark) or seen.has(cmark):
					break
				seen[cmark] = true
				row.append(cursor)
				cursor += along
			if not row.is_empty():
				runs.append({ "wall": wall, "cells": row })
	return runs


## Клетка пола, сосед снаружи — не пол.
static func _edge_of(mask: Dictionary, cell: Vector2i, outward: Vector2i) -> bool:
	return mask.has(cell) and not mask.has(cell + outward)


## Двери на длинных кусках контура: вход, выходы игрока, двери противника.
static func place_doors(built: Dictionary, rng: RandomNumberGenerator, exits: int) -> void:
	var mask: Dictionary = built.get("mask", { })
	var runs: Array = contour_runs(mask)
	if runs.is_empty():
		built["player_doors"] = []
		built["enemy_doors"] = []
		built["entry_door"] = { }
		return
	var by_wall: Dictionary = { }
	for run: Dictionary in runs:
		var wall: StringName = run["wall"]
		var list: Array = by_wall.get(wall, [])
		list.append(run)
		by_wall[wall] = list
	var walls: Array = by_wall.keys()
	for i: int in range(walls.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var hold = walls[i]
		walls[i] = walls[j]
		walls[j] = hold
	var player_n := maxi(1, exits)
	var enemy_n := 2 if exits > 1 else 1
	var player: Array = []
	var enemy: Array = []
	var taken: Dictionary = { }
	var entry := _pick_door(by_wall, walls, 0, rng, taken, &"entry", 0)
	var wi := 1
	for slot: int in player_n:
		var door := _pick_door(by_wall, walls, wi, rng, taken, &"player", slot)
		wi += 1
		if not door.is_empty():
			player.append(door)
	for slot: int in enemy_n:
		var door := _pick_door(by_wall, walls, wi, rng, taken, &"enemy", slot)
		wi += 1
		if not door.is_empty():
			enemy.append(door)
	if player.is_empty() and not runs.is_empty():
		player.append(_door_from_run(runs[0], &"player", 0, rng))
	if entry.is_empty() and not runs.is_empty():
		entry = _door_from_run(runs[runs.size() - 1], &"entry", 0, rng)
	built["entry_door"] = entry
	built["player_doors"] = player
	built["enemy_doors"] = enemy
	built["doors"] = player


## Дверь на случайном куске стены, клетка ещё не занята.
static func _pick_door(
	by_wall: Dictionary,
	walls: Array,
	index: int,
	rng: RandomNumberGenerator,
	taken: Dictionary,
	role: StringName,
	slot: int,
) -> Dictionary:
	if walls.is_empty():
		return { }
	var wall: StringName = walls[index % walls.size()]
	var list: Array = by_wall.get(wall, [])
	if list.is_empty():
		return { }
	var run: Dictionary = list[rng.randi() % list.size()]
	var door := _door_from_run(run, role, slot, rng)
	var mark := "%s:%d:%d" % [
		String(door.get("wall", &"")),
		int(door.get("x", 0)),
		int(door.get("z", 0)),
	]
	if taken.has(mark):
		return { }
	taken[mark] = true
	return door


## Дверь не на краю куска стены.
static func _door_from_run(
	run: Dictionary,
	role: StringName,
	slot: int,
	rng: RandomNumberGenerator,
) -> Dictionary:
	var cells: Array = run["cells"]
	var inner := cells.slice(1, cells.size() - 1)
	var cell: Vector2i = inner[rng.randi() % inner.size()]
	var wall: StringName = run["wall"]
	return { "x": cell.x, "z": cell.y, "wall": wall, "role": role, "slot": slot }


## На старом пути переносит укрытия на свободные клетки маски.
static func snap_covers(built: Dictionary) -> void:
	if bool(built.get("cover_plan", false)) or int(built.get("layout_ver", 0)) >= 2:
		return
	var mask: Dictionary = built.get("mask", { })
	var cores: Dictionary = built.get("cores", { })
	if mask.is_empty():
		return
	var b := bounds_of(mask)
	var occupied: Dictionary = { }
	for door: Dictionary in built.get("player_doors", []) + built.get("enemy_doors", []):
		occupied[Vector2i(int(door.get("x", 0)), int(door.get("z", 0)))] = true
	var entry: Dictionary = built.get("entry_door", { })
	if not entry.is_empty():
		occupied[Vector2i(int(entry.get("x", 0)), int(entry.get("z", 0)))] = true
	var out: Array = []
	var blocked: Dictionary = { }
	for cover: Dictionary in built.get("covers", []):
		var raw := Vector2i(int(cover.get("x", 0)), int(cover.get("z", 0)))
		var mapped := _map_into(raw, b)
		var spot := _free_cell(mask, cores, occupied, mapped)
		if spot == Vector2i(99, 99):
			spot = _free_cell(mask, cores, occupied, Vector2i.ZERO)
		if spot == Vector2i(99, 99):
			continue
		cover["x"] = spot.x
		cover["z"] = spot.y
		occupied[spot] = true
		blocked[spot] = cover.get("kind", &"wood")
		out.append(cover)
	built["covers"] = out
	built["blocked"] = blocked


## Переносит клетку старого квадрата внутрь рамки маски.
static func _map_into(raw: Vector2i, b: Rect2i) -> Vector2i:
	var tx := inverse_lerp(-6.0, 6.0, float(raw.x))
	var tz := inverse_lerp(-6.0, 6.0, float(raw.y))
	var x := int(round(lerpf(float(b.position.x + 1), float(b.end.x - 2), clampf(tx, 0.0, 1.0))))
	var z := int(round(lerpf(float(b.position.y + 1), float(b.end.y - 2), clampf(tz, 0.0, 1.0))))
	return Vector2i(x, z)


## Свободная клетка пола рядом с желаемой.
static func _free_cell(
	mask: Dictionary,
	cores: Dictionary,
	occupied: Dictionary,
	want: Vector2i,
) -> Vector2i:
	if mask.has(want) and not cores.has(want) and not occupied.has(want):
		return want
	for r: int in 16:
		for dz: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var cell := Vector2i(want.x + dx, want.y + dz)
				if mask.has(cell) and not cores.has(cell) and not occupied.has(cell):
					return cell
	for key: Vector2i in mask.keys():
		if not cores.has(key) and not occupied.has(key):
			return key
	return Vector2i(99, 99)


## Точка на ближайшей клетке пола, с отступом от края.
static func nearest_floor(mask: Dictionary, at: Vector3, pad: float) -> Vector3:
	if mask.is_empty():
		return at
	var cell := cell_of(at)
	if mask.has(cell):
		return at
	var best := cell
	var best_d := 999
	for key: Vector2i in mask.keys():
		var d := absi(key.x - cell.x) + absi(key.y - cell.y)
		if d < best_d:
			best_d = d
			best = key
	var world := world_cell(best, at.y)
	var lim := Config.GRID_STEP * 0.5 - pad
	world.x += clampf(at.x - world.x, -lim, lim)
	world.z += clampf(at.z - world.z, -lim, lim)
	return world


## Рёбра стены между полом и не-полом, включая ядро.
static func wall_segments(mask: Dictionary, cores: Dictionary) -> Array:
	var edges: Array = []
	var all: Dictionary = mask.duplicate()
	for key: Vector2i in cores.keys():
		all[key] = true
	for key: Vector2i in all.keys():
		for pair: Array in [
			[&"n", Vector2i(0, -1), true],
			[&"s", Vector2i(0, 1), true],
			[&"e", Vector2i(1, 0), false],
			[&"w", Vector2i(-1, 0), false],
		]:
			var step: Vector2i = pair[1]
			if all.has(key + step) and mask.has(key) == mask.has(key + step):
				continue
			if cores.has(key) and cores.has(key + step):
				continue
			if not mask.has(key):
				continue
			edges.append({ "cell": key, "wall": pair[0], "along_x": bool(pair[2]) })
	return edges


## Рамка маски в метрах.
static func aabb_m(mask: Dictionary) -> Rect2:
	var b := bounds_of(mask)
	var step := Config.GRID_STEP
	var x0 := (float(b.position.x) - 0.5) * step
	var z0 := (float(b.position.y) - 0.5) * step
	return Rect2(x0, z0, float(b.size.x) * step, float(b.size.y) * step)
