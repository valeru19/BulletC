## Зоны старого штампа и капитальные перегородки. На текущей версии только очищает перегородки.
## Зовут arena_stamp.gd и room_shell.gd. extends Object. Поток rng задаёт нарезку.
## Док: docs/ARCHETYPES.md
extends Object

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает archetypes.gd (планы помещений).
const Archetypes := preload("res://scripts/data/archetypes.gd")

## Нижняя граница числа зон.
const ZONE_MIN: int = 3
## Верхняя граница числа зон.
const ZONE_MAX: int = 6
## Минимум клеток, чтобы зона считалась достаточной без проверки длины.
const CELL_MIN: int = 9
## Длина коридорной зоны в метрах, если клеток мало.
const CORRIDOR_ZONE_M: float = 8.0
## Сторона квадрата центра арены командира в клетках.
const BOSS_ARENA_CELLS: int = 12
## Насколько далеко от двери нельзя класть опасность, в клетках.
const DOOR_HAZARD_CELLS: int = 2


## На текущей версии очищает перегородки. На старом пути режет маску на зоны и ставит стены.
static func apply(built: Dictionary, rng: RandomNumberGenerator, room_type: StringName) -> void:
	if int(built.get("layout_ver", 0)) >= 2:
		built["partitions"] = []
		return
	var mask: Dictionary = built.get("mask", { })
	if mask.is_empty() or rng == null:
		built["zones"] = []
		built["partitions"] = []
		built["zone_of"] = { }
		return
	var cores: Dictionary = built.get("cores", { })
	var reserved := _reserved(built)
	var boss := room_type == &"boss" or room_type == &"miniboss"
	var arena := _boss_arena(mask, boss)
	var segs: Array[Vector2i] = []
	var along: Dictionary = { }
	var gaps: Dictionary = { }
	var lines: Array = []
	var want := _zone_want(built)
	var gap_len := 2
	var gap_n := 1 if rng.randf() < 0.45 else 2
	if boss:
		gap_n = 1
		gap_len = 2
	var base := _flood(mask, cores, segs)
	if base.size() < want:
		for _try: int in 16:
			if _flood(mask, cores, segs).size() >= want:
				break
			var cut := _pick_cut(mask, cores, segs, reserved, arena, rng, boss)
			if cut.is_empty():
				break
			_commit_wall(cut, segs, along)
			lines.append(cut)
		_punch_gaps(lines, segs, along, gaps, gap_n, gap_len, rng)
		if not _walk_one(mask, cores, segs):
			_clear_gaps_back(gaps, segs, along)
			_punch_gaps(lines, segs, along, gaps, 1, maxi(2, gap_len), rng)
	var zones := _flood(mask, cores, segs)
	if not lines.is_empty() and not gaps.is_empty():
		# Проёмы уже выбиты в перегородках. Повторной заливки зон здесь нет.
		pass
	zones = _merge_small(mask, cores, segs, zones)
	if zones.size() > want:
		zones = _merge_down(mask, zones, want)
	if zones.size() > ZONE_MAX:
		zones = _merge_down(mask, zones, ZONE_MAX)
	if zones.size() < want and not zones.is_empty():
		zones = _split_large(zones, want, rng)
	if segs.size() < 8:
		_seed_border_segs(mask, cores, zones, segs, along, reserved, arena, rng)
	zones = _separate_entry_exit(built, zones)
	if zones.size() > want:
		zones = _merge_down(mask, zones, want)
	if zones.size() < want and not zones.is_empty():
		zones = _split_large(zones, want, rng)
	var zone_of := _zone_map(zones)
	built["zones"] = _zone_rows(zones, rng)
	built["zone_of"] = zone_of
	built["zone_portals"] = gaps
	_block_from_cells(built, segs)
	_place_covers(built, rng)
	_place_hazards(built, reserved)
	_trim_segs_for_paths(built, segs, along)
	if segs.size() < 6:
		_seed_border_segs(mask, cores, zones, segs, along, reserved, arena, rng)
		_block_from_cells(built, segs)
		_trim_segs_for_paths(built, segs, along)
	var rows := _kind_rows(segs, along, rng, zone_of, mask, cores)
	_ensure_capital(rows, zone_of, mask, cores)
	built["partitions"] = rows
	_block_from_cells(built, segs)
	_tag_doors(built, zone_of)
	if (
		int(built.get("entry_zone", -1)) == int(built.get("exit_zone", -1))
		and int(built.get("entry_zone", -1)) >= 0 and (built.get("zones", []) as Array).size() >= 2
	):
		built["exit_zone"] = (int(built["entry_zone"]) + 1) % (
			built.get("zones", []) as Array
		).size()


## Длина пути по клеткам пола, метры. −1 если хода нет.
static func path_m(built: Dictionary, from: Vector2i, to: Vector2i) -> float:
	var n := path_cells(built, from, to)
	if n < 0:
		return -1.0
	return float(n) * Config.GRID_STEP


## Длина пути по клеткам пола. Стены перегородок не пускают. Нет хода — отрицательное.
static func path_cells(built: Dictionary, from: Vector2i, to: Vector2i) -> int:
	var mask: Dictionary = built.get("mask", { })
	var cores: Dictionary = built.get("cores", { })
	var blocked: Dictionary = built.get("blocked", { })
	if not mask.has(from) or not mask.has(to):
		return -1
	if from == to:
		return 0
	var q: Array[Vector2i] = [from]
	var dist: Dictionary = { from: 0 }
	var i := 0
	while i < q.size():
		var cur: Vector2i = q[i]
		i += 1
		var d: int = int(dist[cur])
		for n: Vector2i in _neigh(cur):
			if dist.has(n):
				continue
			if not mask.has(n) or cores.has(n):
				continue
			if blocked.has(n) and _is_wall_block(blocked[n]):
				continue
			dist[n] = d + 1
			if n == to:
				return d + 1
			q.append(n)
	return -1


## Метка в blocked — стена перегородки, путь её не проходит.
static func _is_wall_block(mark: Variant) -> bool:
	var k := StringName(str(mark))
	return k == &"partition" or k == &"capital"


## Сколько зон просит архетип, в пределах констант файла.
static func _zone_want(built: Dictionary) -> int:
	var id := StringName(built.get("archetype", &""))
	var n := int(Archetypes.row(id).get("zones", 4))
	return clampi(n, ZONE_MIN, ZONE_MAX)


## Номер зоны клетки. Вне пола — −1.
static func zone_at(built: Dictionary, cell: Vector2i) -> int:
	var zone_of: Dictionary = built.get("zone_of", { })
	return int(zone_of.get(cell, -1))


## Ставит стены из partitions (перегородки). Ряд thin (тонкий) пропускает. Ряд window (окно) ниже полной стены.
static func stamp(host: Node3D, layout: Dictionary) -> void:
	var step := Config.GRID_STEP
	var h := Config.PARTITION_HEIGHT
	var t := Config.PARTITION_THICK
	var paint: Color = layout.get("wall_color", Color(0.22, 0.24, 0.28))
	for row: Dictionary in layout.get("partitions", []):
		var kind := StringName(row.get("kind", &"capital"))
		if kind == &"thin":
			continue
		var cell := Vector2i(int(row.get("x", 0)), int(row.get("z", 0)))
		var horiz := StringName(row.get("along", &"z")) == &"z"
		var size := Vector3(step, h, t) if horiz else Vector3(t, h, step)
		if kind == &"window":
			size.y = h * 0.55
		var at := Vector3(float(cell.x) * step, size.y * 0.5, float(cell.y) * step)
		var body := StaticBody3D.new()
		body.collision_mask = 0
		body.collision_layer = Config.LAYER_WINDOW if kind == &"window" else Config.LAYER_WORLD
		body.add_to_group(&"arena_shell")
		body.set_meta(&"partition", true)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		body.add_child(shape)
		var mesh := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mesh.mesh = bm
		var mat3 := StandardMaterial3D.new()
		mat3.albedo_color = paint
		mesh.material_override = mat3
		body.add_child(mesh)
		body.position = at
		host.add_child(body)


## Клетки дверей и игрока, куда перегородку не ставят.
static func _reserved(built: Dictionary) -> Dictionary:
	var out: Dictionary = { }
	var rows: Array = (
		(built.get("player_doors", []) as Array) + (built.get("enemy_doors", []) as Array)
	)
	var entry: Dictionary = built.get("entry_door", { })
	if not entry.is_empty():
		rows.append(entry)
	for row: Dictionary in rows:
		out[Vector2i(int(row.get("x", 0)), int(row.get("z", 0)))] = true
	var player: Dictionary = built.get("player", { })
	out[Vector2i(int(player.get("x", 0)), int(player.get("z", 0)))] = true
	return out


## Клетки центра арены командира, куда перегородку не ставят.
static func _boss_arena(mask: Dictionary, boss: bool) -> Dictionary:
	var out: Dictionary = { }
	if not boss:
		return out
	var half := BOSS_ARENA_CELLS / 2
	for z: int in range(-half, half):
		for x: int in range(-half, half):
			var cell := Vector2i(x, z)
			if mask.has(cell):
				out[cell] = true
	return out


## Случайная линия клеток под будущую перегородку.
static func _pick_cut(
	mask: Dictionary,
	cores: Dictionary,
	segs: Array[Vector2i],
	reserved: Dictionary,
	arena: Dictionary,
	rng: RandomNumberGenerator,
	boss: bool,
) -> Array[Vector2i]:
	var b := _bounds(mask)
	var vertical := rng.randf() < 0.5
	var options: Array[int] = []
	if vertical:
		for x: int in range(b.position.x + 2, b.end.x - 2):
			options.append(x)
	else:
		for z: int in range(b.position.y + 2, b.end.y - 2):
			options.append(z)
	if options.is_empty():
		return []
	for _n: int in 8:
		var axis: int = options[rng.randi() % options.size()]
		var line: Array[Vector2i] = []
		if vertical:
			for z: int in range(b.position.y, b.end.y):
				var cell := Vector2i(axis, z)
				if _can_cut(cell, mask, cores, segs, reserved, arena, boss):
					line.append(cell)
		else:
			for x: int in range(b.position.x, b.end.x):
				var cell := Vector2i(x, axis)
				if _can_cut(cell, mask, cores, segs, reserved, arena, boss):
					line.append(cell)
		if line.size() >= 5:
			return line
	return []


## Клетку можно занять перегородкой.
static func _can_cut(
	cell: Vector2i,
	mask: Dictionary,
	cores: Dictionary,
	segs: Array[Vector2i],
	reserved: Dictionary,
	arena: Dictionary,
	boss: bool,
) -> bool:
	if not mask.has(cell) or cores.has(cell) or reserved.has(cell):
		return false
	if segs.has(cell):
		return false
	if boss and arena.has(cell):
		return false
	return true


## Записывает линию перегородки и ось стены.
static func _commit_wall(line: Array[Vector2i], segs: Array[Vector2i], along: Dictionary) -> void:
	if line.is_empty():
		return
	var horiz := absi(line[0].x - line[line.size() - 1].x) >= absi(
		line[0].y - line[line.size() - 1].y
	)
	for cell: Vector2i in line:
		if segs.has(cell):
			continue
		segs.append(cell)
		along[cell] = &"z" if horiz else &"x"


## Выбивает проёмы в линиях перегородок.
static func _punch_gaps(
	lines: Array,
	segs: Array[Vector2i],
	along: Dictionary,
	gaps: Dictionary,
	gap_n: int,
	gap_len: int,
	rng: RandomNumberGenerator,
) -> void:
	for raw: Variant in lines:
		var line: Array = raw
		if line.size() < gap_len + 2:
			continue
		var n := mini(gap_n, 2)
		for _g: int in n:
			var start := 1 + rng.randi() % maxi(1, line.size() - gap_len - 1)
			for k: int in gap_len:
				var idx := mini(start + k, line.size() - 1)
				var cell: Vector2i = line[idx]
				var at := segs.find(cell)
				if at >= 0:
					segs.remove_at(at)
				along.erase(cell)
				gaps[cell] = true


## Возвращает клетки проёмов в перегородки и очищает список проёмов.
static func _clear_gaps_back(gaps: Dictionary, segs: Array[Vector2i], along: Dictionary) -> void:
	for key: Vector2i in gaps.keys():
		if not segs.has(key):
			segs.append(key)
			along[key] = along.get(key, &"z")
	gaps.clear()


## Все свободные клетки пола связаны, стены перегородок не считаются полом.
static func _walk_one(mask: Dictionary, cores: Dictionary, segs: Array[Vector2i]) -> bool:
	var wall: Dictionary = { }
	for cell: Vector2i in segs:
		wall[cell] = true
	var start := Vector2i.ZERO
	var found := false
	for key: Vector2i in mask.keys():
		if cores.has(key) or wall.has(key):
			continue
		start = key
		found = true
		break
	if not found:
		return false
	var seen: Dictionary = { start: true }
	var q: Array[Vector2i] = [start]
	var i := 0
	var walk := 0
	var need := 0
	for key: Vector2i in mask.keys():
		if not cores.has(key) and not wall.has(key):
			need += 1
	while i < q.size():
		var cur: Vector2i = q[i]
		i += 1
		walk += 1
		for n: Vector2i in _neigh(cur):
			if seen.has(n) or not mask.has(n) or cores.has(n) or wall.has(n):
				continue
			seen[n] = true
			q.append(n)
	return walk >= need


## Снимает одну линию перегородки и её проёмы.
static func _revert_cut(
	line: Array[Vector2i],
	segs: Array[Vector2i],
	along: Dictionary,
	gaps: Dictionary,
) -> void:
	for cell: Vector2i in line:
		var i := segs.find(cell)
		if i >= 0:
			segs.remove_at(i)
		along.erase(cell)
		gaps.erase(cell)


## Связные куски пола между перегородками — будущие зоны.
static func _flood(mask: Dictionary, cores: Dictionary, segs: Array[Vector2i]) -> Array:
	var used: Dictionary = { }
	var zones: Array = []
	var wall: Dictionary = { }
	for cell: Vector2i in segs:
		wall[cell] = true
	for key: Vector2i in mask.keys():
		if used.has(key) or cores.has(key) or wall.has(key):
			continue
		var cells: Array[Vector2i] = []
		var q: Array[Vector2i] = [key]
		used[key] = true
		var i := 0
		while i < q.size():
			var cur: Vector2i = q[i]
			i += 1
			cells.append(cur)
			for n: Vector2i in _neigh(cur):
				if used.has(n) or not mask.has(n) or cores.has(n) or wall.has(n):
					continue
				used[n] = true
				q.append(n)
		if not cells.is_empty():
			zones.append(cells)
	return zones


## Пол либо одна зона, либо зоны связаны проходами.
static func _connected(mask: Dictionary, cores: Dictionary, segs: Array[Vector2i]) -> bool:
	var zones := _flood(mask, cores, segs)
	return zones.size() == 1 or _graph_linked(zones, segs, mask, cores)


## Зоны связаны соседством клеток разных номеров.
static func _graph_linked(
	zones: Array,
	segs: Array[Vector2i],
	mask: Dictionary,
	cores: Dictionary,
) -> bool:
	if zones.is_empty():
		return false
	var zone_of := _zone_map(zones)
	var adj: Dictionary = { }
	for i: int in zones.size():
		adj[i] = { }
	for cell: Vector2i in mask.keys():
		if cores.has(cell) or segs.has(cell):
			continue
		var a := int(zone_of.get(cell, -1))
		if a < 0:
			continue
		for n: Vector2i in _neigh(cell):
			var b := int(zone_of.get(n, -1))
			if b >= 0 and b != a:
				(adj[a] as Dictionary)[b] = true
				(adj[b] as Dictionary)[a] = true
	var seen: Dictionary = { 0: true }
	var q: Array[int] = [0]
	var i := 0
	while i < q.size():
		var cur: int = q[i]
		i += 1
		for nxt: Variant in (adj.get(cur, { }) as Dictionary).keys():
			var id := int(nxt)
			if seen.has(id):
				continue
			seen[id] = true
			q.append(id)
	return seen.size() == zones.size()


## Мелкую зону сливает с соседом, у которого больше общих сторон.
static func _merge_small(
	mask: Dictionary,
	cores: Dictionary,
	segs: Array[Vector2i],
	zones: Array,
) -> Array:
	var wall: Dictionary = { }
	for cell: Vector2i in segs:
		wall[cell] = true
	var changed := true
	while changed:
		changed = false
		var zone_of := _zone_map(zones)
		for i: int in range(zones.size() - 1, -1, -1):
			var cells: Array = zones[i]
			if _zone_ok(cells):
				continue
			var mate := _neighbor_zone(cells, zone_of, mask, cores, wall)
			if mate < 0 or mate == i:
				continue
			for cell: Vector2i in cells:
				(zones[mate] as Array).append(cell)
			zones.remove_at(i)
			changed = true
			break
	return zones


## Пока зон больше нужного числа, мелкую сливает с крупной.
static func _merge_down(mask: Dictionary, zones: Array, want: int) -> Array:
	var _m := mask
	want = maxi(1, want)
	while zones.size() > want:
		var small := 0
		var best := 999999
		var large := 0
		var large_n := -1
		for i: int in zones.size():
			var n: int = (zones[i] as Array).size()
			if n < best:
				best = n
				small = i
			if n > large_n:
				large_n = n
				large = i
		var mate := large
		if mate == small:
			mate = 0 if small != 0 else mini(1, zones.size() - 1)
		if mate == small:
			break
		for cell: Vector2i in zones[small]:
			(zones[mate] as Array).append(cell)
		zones.remove_at(small)
	return zones


## Крупную зону режет пополам, пока зон меньше нужного числа.
static func _split_large(zones: Array, want: int, rng: RandomNumberGenerator) -> Array:
	while zones.size() < want:
		var big := 0
		var best := -1
		for i: int in zones.size():
			var n: int = (zones[i] as Array).size()
			if n > best:
				best = n
				big = i
		var cells: Array = (zones[big] as Array).duplicate()
		if cells.size() < CELL_MIN * 2:
			break
		cells.sort_custom(
			func(a: Vector2i, b: Vector2i) -> bool:
				return a.x + a.y * 1000 < b.x + b.y * 1000,
		)
		var mid := cells.size() / 2
		var left: Array = cells.slice(0, mid)
		var right: Array = cells.slice(mid, cells.size())
		if left.size() < 4 or right.size() < 4:
			break
		zones[big] = left
		zones.append(right)
		var _r := rng
	return zones


## Добавляет клетки перегородок на границах зон, не разрывая проход.
static func _seed_border_segs(
	mask: Dictionary,
	cores: Dictionary,
	zones: Array,
	segs: Array[Vector2i],
	along: Dictionary,
	reserved: Dictionary,
	arena: Dictionary,
	rng: RandomNumberGenerator,
) -> void:
	var zone_of := _zone_map(zones)
	var cand: Array[Vector2i] = []
	for cell: Vector2i in mask.keys():
		if cores.has(cell) or reserved.has(cell) or arena.has(cell) or segs.has(cell):
			continue
		var id := int(zone_of.get(cell, -1))
		if id < 0:
			continue
		var edge := false
		for n: Vector2i in _neigh(cell):
			if not mask.has(n) or cores.has(n):
				edge = true
				break
			if int(zone_of.get(n, id)) != id:
				edge = true
				break
		if edge:
			cand.append(cell)
	for i: int in range(cand.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp: Vector2i = cand[i]
		cand[i] = cand[j]
		cand[j] = tmp
	var need := 8 - segs.size()
	var added := 0
	for cell: Vector2i in cand:
		if added >= need:
			break
		if not _walk_one(mask, cores, segs):
			break
		segs.append(cell)
		along[cell] = &"z" if rng.randf() < 0.5 else &"x"
		if not _walk_one(mask, cores, segs):
			segs.remove_at(segs.size() - 1)
			along.erase(cell)
			continue
		added += 1


## Зона достаточно крупная или это длинный коридор.
static func _zone_ok(cells: Array) -> bool:
	if cells.size() >= CELL_MIN:
		var b := _cells_bounds(cells)
		if b.size.x >= 3 and b.size.y >= 3:
			return true
	var b2 := _cells_bounds(cells)
	var long_m := float(maxi(b2.size.x, b2.size.y)) * Config.GRID_STEP
	return long_m >= CORRIDOR_ZONE_M and cells.size() >= 4


## Соседняя зона с наибольшим числом общих сторон.
static func _neighbor_zone(
	cells: Array,
	zone_of: Dictionary,
	mask: Dictionary,
	cores: Dictionary,
	wall: Dictionary,
) -> int:
	var counts: Dictionary = { }
	for cell: Vector2i in cells:
		for n: Vector2i in _neigh(cell):
			if not mask.has(n) or cores.has(n) or wall.has(n):
				continue
			var id := int(zone_of.get(n, -1))
			if id < 0:
				continue
			counts[id] = int(counts.get(id, 0)) + 1
	var best := -1
	var nbest := 0
	for id: Variant in counts.keys():
		if int(counts[id]) > nbest:
			nbest = int(counts[id])
			best = int(id)
	return best


## Номер зоны на каждой клетке.
static func _zone_map(zones: Array) -> Dictionary:
	var out: Dictionary = { }
	for i: int in zones.size():
		for cell: Vector2i in zones[i]:
			out[cell] = i
	return out


## Каждая клетка перегородки — капитальная стена из бетона.
static func _kind_rows(
	segs: Array[Vector2i],
	along: Dictionary,
	rng: RandomNumberGenerator,
	zone_of: Dictionary,
	mask: Dictionary,
	cores: Dictionary,
) -> Array:
	var n := segs.size()
	var rows: Array = []
	if n <= 0:
		return rows
	var _rng := rng
	for i: int in n:
		var cell: Vector2i = segs[i]
		rows.append(
			{
				"x": cell.x,
				"z": cell.y,
				"kind": &"capital",
				"material": &"concrete",
				"along": along.get(cell, &"z"),
			}
		)
	var _z := zone_of
	var _m := mask
	var _c := cores
	return rows


## Зона без капитальной стены у края получает капитальный вид у соседней клетки.
static func _ensure_capital(
	rows: Array,
	zone_of: Dictionary,
	mask: Dictionary,
	cores: Dictionary,
) -> void:
	var need: Dictionary = { }
	for id: Variant in zone_of.values():
		need[int(id)] = true
	for cell: Vector2i in mask.keys():
		var id := int(zone_of.get(cell, -1))
		if id < 0:
			continue
		for n: Vector2i in _neigh(cell):
			if not mask.has(n) or cores.has(n):
				need.erase(id)
				break
	for row: Dictionary in rows:
		if StringName(row.get("kind", &"")) != &"capital":
			continue
		var cell := Vector2i(int(row["x"]), int(row["z"]))
		for n: Vector2i in _neigh(cell):
			var id := int(zone_of.get(n, -1))
			if id >= 0:
				need.erase(id)
	for row: Dictionary in rows:
		if need.is_empty():
			break
		var cell := Vector2i(int(row["x"]), int(row["z"]))
		for n: Vector2i in _neigh(cell):
			var id := int(zone_of.get(n, -1))
			if need.has(id):
				row["kind"] = &"capital"
				need.erase(id)
				break


## Карточки зон: самая большая плотная, самая малая транзитная, остальные редкие.
static func _zone_rows(zones: Array, rng: RandomNumberGenerator) -> Array:
	var ranked: Array = []
	for i: int in zones.size():
		ranked.append({ "id": i, "n": (zones[i] as Array).size(), "cells": zones[i] })
	ranked.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			return int(a["n"]) > int(b["n"]),
	)
	var types: Array[StringName] = []
	for i: int in ranked.size():
		types.append(&"sparse")
	if ranked.size() >= 1:
		types[0] = &"dense"
	if ranked.size() >= 2:
		types[ranked.size() - 1] = &"transit"
	if ranked.size() >= 3:
		types[1] = &"sparse"
	var out: Array = []
	for i: int in ranked.size():
		var cells: Array = ranked[i]["cells"]
		var b := _cells_bounds(cells)
		out.append(
			{
				"id": int(ranked[i]["id"]),
				"type": types[i],
				"cells": cells.size(),
				"w": b.size.x,
				"h": b.size.y,
			}
		)
	var _r := rng
	return out


## Клетки перегородок помечает в blocked как partition.
static func _block_from_cells(built: Dictionary, segs: Array[Vector2i]) -> void:
	var blocked: Dictionary = built.get("blocked", { })
	for cell: Vector2i in segs:
		blocked[cell] = &"partition"
	built["blocked"] = blocked


## Снимает перегородки с конца списка, пока вход не связан с выходом и дверями противника.
static func _trim_segs_for_paths(
	built: Dictionary,
	segs: Array[Vector2i],
	along: Dictionary,
) -> void:
	var entry: Dictionary = built.get("entry_door", { })
	var player_doors: Array = built.get("player_doors", [])
	if entry.is_empty() or player_doors.is_empty():
		return
	var from := _inside_cell(built, entry)
	var to := _inside_cell(built, player_doors[0])
	var doors: Array = built.get("enemy_doors", [])
	var guard := 0
	while guard < 64:
		guard += 1
		var ok := path_cells(built, from, to) >= 0
		if ok:
			for door: Dictionary in doors:
				if path_cells(built, _inside_cell(built, door), from) < 0:
					ok = false
					break
		if ok:
			break
		if segs.is_empty():
			break
		var cell: Vector2i = segs[segs.size() - 1]
		segs.remove_at(segs.size() - 1)
		along.erase(cell)
		var blocked: Dictionary = built.get("blocked", { })
		if StringName(blocked.get(cell, &"")) == &"partition":
			blocked.erase(cell)
		built["blocked"] = blocked


## Раскладывает уже собранные укрытия по зонам: плотной больше, транзитной меньше.
static func _place_covers(built: Dictionary, rng: RandomNumberGenerator) -> void:
	var covers: Array = built.get("covers", [])
	if covers.is_empty():
		return
	var zones: Array = built.get("zones", [])
	var zone_of: Dictionary = built.get("zone_of", { })
	var open: Dictionary = { }
	for z: Dictionary in zones:
		open[int(z["id"])] = []
	var mask: Dictionary = built.get("mask", { })
	var blocked: Dictionary = built.get("blocked", { })
	var cores: Dictionary = built.get("cores", { })
	for cell: Vector2i in mask.keys():
		if blocked.has(cell) or cores.has(cell):
			continue
		var id := int(zone_of.get(cell, -1))
		if id < 0 or not open.has(id):
			continue
		(open[id] as Array).append(cell)
	var want: Dictionary = { }
	for z: Dictionary in zones:
		var t := StringName(z.get("type", &"sparse"))
		var id := int(z["id"])
		if t == &"dense":
			want[id] = 4 + rng.randi() % 3
		elif t == &"transit":
			want[id] = rng.randi() % 2
		else:
			want[id] = 1 + rng.randi() % 3
	var placed: Dictionary = { }
	var used: Dictionary = { }
	var next := 0
	for cover: Dictionary in covers:
		var pick := _next_zone(want, placed, open, rng)
		if pick < 0:
			if zones.is_empty():
				continue
			var row: Dictionary = zones[next % zones.size()]
			pick = int(row.get("id", 0))
			next += 1
		var cells: Array = open.get(pick, [])
		if cells.is_empty():
			continue
		var cell: Vector2i = cells[rng.randi() % cells.size()]
		var guard := 0
		while used.has(cell) and guard < cells.size():
			cell = cells[rng.randi() % cells.size()]
			guard += 1
		used[cell] = true
		cover["x"] = cell.x
		cover["z"] = cell.y
		placed[pick] = int(placed.get(pick, 0)) + 1
		blocked[cell] = StringName(cover.get("kind", &"wood"))
	built["blocked"] = blocked
	built["covers"] = covers


## Зона, которой ещё не хватает укрытий и есть свободные клетки.
static func _next_zone(
	want: Dictionary,
	placed: Dictionary,
	open: Dictionary,
	rng: RandomNumberGenerator,
) -> int:
	var pool: Array[int] = []
	for id: Variant in want.keys():
		var z := int(id)
		if int(placed.get(z, 0)) >= int(want[z]):
			continue
		if (open.get(z, []) as Array).is_empty():
			continue
		pool.append(z)
	if pool.is_empty():
		return -1
	return pool[rng.randi() % pool.size()]


## Переносит опасности на свободные клетки вдали от дверей и проёмов зон.
static func _place_hazards(built: Dictionary, reserved: Dictionary) -> void:
	var hazards: Array = built.get("hazards", [])
	if hazards.is_empty():
		return
	var portals: Dictionary = built.get("zone_portals", { })
	var mask: Dictionary = built.get("mask", { })
	var blocked: Dictionary = built.get("blocked", { })
	var cores: Dictionary = built.get("cores", { })
	var open: Array[Vector2i] = []
	for cell: Vector2i in mask.keys():
		if blocked.has(cell) or cores.has(cell) or portals.has(cell):
			continue
		if _near_reserved(cell, reserved, DOOR_HAZARD_CELLS):
			continue
		open.append(cell)
	for row: Dictionary in hazards:
		if open.is_empty():
			break
		var cell: Vector2i = open[0]
		open.remove_at(0)
		row["x"] = cell.x
		row["z"] = cell.y


## Клетка близко к двери или точке игрока.
static func _near_reserved(cell: Vector2i, reserved: Dictionary, dist: int) -> bool:
	for key: Vector2i in reserved.keys():
		if absi(cell.x - key.x) + absi(cell.y - key.y) <= dist:
			return true
	return false


## Если вход и выход в одной зоне, режет её надвое и не даёт зонам превысить потолок.
static func _separate_entry_exit(built: Dictionary, zones: Array) -> Array:
	if zones.is_empty():
		return zones
	var zone_of := _zone_map(zones)
	var entry: Dictionary = built.get("entry_door", { })
	var player_doors: Array = built.get("player_doors", [])
	var e := _door_zone(entry, zone_of)
	var x := _door_zone(player_doors[0] if not player_doors.is_empty() else { }, zone_of)
	if e < 0 or x < 0:
		return zones
	if e != x:
		return zones
	var a := _inside_cell(built, entry)
	var b := _inside_cell(built, player_doors[0])
	var cells: Array = (zones[e] as Array).duplicate()
	var left: Array = []
	var right: Array = []
	var by_x := absi(a.x - b.x) >= absi(a.y - b.y)
	var mid_axis := (a.x + b.x) / 2 if by_x else (a.y + b.y) / 2
	for cell: Vector2i in cells:
		var v := cell.x if by_x else cell.y
		if v <= mid_axis:
			left.append(cell)
		else:
			right.append(cell)
	if left.size() < 3 or right.size() < 3:
		cells.sort_custom(
			func(p: Vector2i, q: Vector2i) -> bool:
				return (p.x if by_x else p.y) < (q.x if by_x else q.y),
		)
		var mid := cells.size() / 2
		left = cells.slice(0, mid)
		right = cells.slice(mid, cells.size())
	if left.size() < 3 or right.size() < 3:
		return zones
	zones[e] = left
	zones.append(right)
	while zones.size() > ZONE_MAX:
		var skip: Dictionary = { e: true, (zones.size() - 1): true }
		var small := -1
		var best := 999999
		for i: int in zones.size():
			if skip.has(i):
				continue
			var n: int = (zones[i] as Array).size()
			if n < best:
				best = n
				small = i
		if small < 0:
			break
		var mate := 0
		while skip.has(mate) or mate == small:
			mate += 1
			if mate >= zones.size():
				return zones
		for cell: Vector2i in zones[small]:
			(zones[mate] as Array).append(cell)
		zones.remove_at(small)
		if small < e:
			e -= 1
	return zones


## Клетка двери, если она пол, иначе соседняя клетка пола.
static func _inside_cell(built: Dictionary, door: Dictionary) -> Vector2i:
	var mask: Dictionary = built.get("mask", { })
	var cell := Vector2i(int(door.get("x", 0)), int(door.get("z", 0)))
	if mask.has(cell):
		return cell
	for n: Vector2i in _neigh(cell):
		if mask.has(n):
			return n
	return cell


## Пишет зоны входа, выхода и число зон с дверями противника.
static func _tag_doors(built: Dictionary, zone_of: Dictionary) -> void:
	var entry: Dictionary = built.get("entry_door", { })
	var player_doors: Array = built.get("player_doors", [])
	var enemy: Array = built.get("enemy_doors", [])
	built["entry_zone"] = _door_zone(entry, zone_of)
	built["exit_zone"] = _door_zone(
		player_doors[0] if not player_doors.is_empty() else { },
		zone_of,
	)
	var ez: Dictionary = { }
	for row: Dictionary in enemy:
		ez[_door_zone(row, zone_of)] = true
	built["enemy_door_zones"] = ez.size()


## Зона двери: клетка двери, сосед или ближайшая клетка с зоной.
static func _door_zone(row: Dictionary, zone_of: Dictionary) -> int:
	if row.is_empty() or zone_of.is_empty():
		return -1
	var cell := Vector2i(int(row.get("x", 0)), int(row.get("z", 0)))
	if zone_of.has(cell):
		return int(zone_of[cell])
	for n: Vector2i in _neigh(cell):
		if zone_of.has(n):
			return int(zone_of[n])
	var best := -1
	var best_d := 9999
	for key: Vector2i in zone_of.keys():
		var d := absi(key.x - cell.x) + absi(key.y - cell.y)
		if d < best_d:
			best_d = d
			best = int(zone_of[key])
	return best


## Вход и выход лежат в разных зонах.
static func _entry_exit_split(built: Dictionary, zones: Array) -> bool:
	var zone_of := _zone_map(zones)
	var e := _door_zone(built.get("entry_door", { }), zone_of)
	var player_doors: Array = built.get("player_doors", [])
	var x := _door_zone(player_doors[0] if not player_doors.is_empty() else { }, zone_of)
	if e < 0 or x < 0:
		return true
	return e != x


## Рамка клеток маски.
static func _bounds(mask: Dictionary) -> Rect2i:
	var minx := 999
	var minz := 999
	var maxx := -999
	var maxz := -999
	for cell: Vector2i in mask.keys():
		minx = mini(minx, cell.x)
		maxx = maxi(maxx, cell.x)
		minz = mini(minz, cell.y)
		maxz = maxi(maxz, cell.y)
	return Rect2i(minx, minz, maxx - minx + 1, maxz - minz + 1)


## Рамка списка клеток.
static func _cells_bounds(cells: Array) -> Rect2i:
	if cells.is_empty():
		return Rect2i()
	var minx := 999
	var minz := 999
	var maxx := -999
	var maxz := -999
	for cell: Vector2i in cells:
		minx = mini(minx, cell.x)
		maxx = maxi(maxx, cell.x)
		minz = mini(minz, cell.y)
		maxz = maxi(maxz, cell.y)
	return Rect2i(minx, minz, maxx - minx + 1, maxz - minz + 1)


## Четыре соседние клетки по стороне.
static func _neigh(cell: Vector2i) -> Array[Vector2i]:
	return [
		Vector2i(cell.x + 1, cell.y),
		Vector2i(cell.x - 1, cell.y),
		Vector2i(cell.x, cell.y + 1),
		Vector2i(cell.x, cell.y - 1),
	]
