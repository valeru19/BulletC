## Двери контура квадратной арены: вход, выход игрока, точки появления противника.
## Зовут arena_stamp.gd (оркестр штампа) на старом пути без графа комнат. extends RefCounted.
## Док: docs/IMPLEMENTED.md
extends RefCounted


## Пишет двери и точки появления в штамп. Пустой план — собирает plan_doors.
static func tag_doors(built: Dictionary, radius: int, exits: int, plan: Dictionary) -> Dictionary:
	if plan.is_empty():
		plan = plan_doors(RandomNumberGenerator.new(), radius, exits)
	var player_doors: Array = plan.get("player_doors", [])
	var enemy: Array = plan.get("enemy_doors", [])
	built["player_doors"] = player_doors
	built["enemy_doors"] = enemy
	built["doors"] = player_doors
	var spawns: Array = []
	for door: Dictionary in enemy:
		var inner: Dictionary = inward_cell(door, radius)
		spawns.append({ "x": inner.x, "z": inner.z, "via": &"door" })
	if bool(built.get("rope", false)):
		var mask: Dictionary = built.get("mask", { })
		for extra: Vector2i in [Vector2i(-3, -2), Vector2i(3, -2)]:
			if mask.is_empty() or mask.has(extra):
				spawns.append({ "x": extra.x, "z": extra.y, "via": &"rope" })
			if exits <= 1:
				break
	built["spawns"] = spawns
	return plan


## Ставит игрока внутрь от входной двери и награду на клетку пола.
static func place_on_mask(built: Dictionary) -> void:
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
		var placed: bool = false
		var at: Dictionary = inward_cell(entry, 99)
		for _i: int in 8:
			var cell: Vector2i = Vector2i(int(at.get("x", 0)), int(at.get("z", 0)))
			if mask.has(cell) and not blocked.has(cell):
				built["player"] = { "x": cell.x, "z": cell.y }
				placed = true
				break
			at = inward_cell({ "x": cell.x, "z": cell.y, "wall": entry.get("wall", &"n") }, 99)
		if not placed:
			var start: Vector2i = Vector2i(int(entry.get("x", 0)), int(entry.get("z", 0)))
			built["player"] = nearest_open(mask, blocked, start)
	var reward: Vector2i = Vector2i.ZERO
	if mask.has(reward):
		built["reward"] = { "x": 0, "z": 0 }
	else:
		var key: Vector2i = mask.keys()[0]
		built["reward"] = { "x": key.x, "z": key.y }


## Случайные двери на сторонах квадрата: выходы игрока и двери противника.
static func plan_doors(rng: RandomNumberGenerator, radius: int, exits: int) -> Dictionary:
	var player_walls: Array[StringName] = [&"n", &"e", &"s", &"w"]
	for index: int in range(player_walls.size() - 1, 0, -1):
		var swap: int = rng.randi_range(0, index)
		var hold: StringName = player_walls[index]
		player_walls[index] = player_walls[swap]
		player_walls[swap] = hold
	var enemy_walls: Array[StringName] = [&"n", &"e", &"w"]
	for index: int in range(enemy_walls.size() - 1, 0, -1):
		var swap: int = rng.randi_range(0, index)
		var hold: StringName = enemy_walls[index]
		enemy_walls[index] = enemy_walls[swap]
		enemy_walls[swap] = hold
	var player_n: int = maxi(1, exits)
	var enemy_n: int = 2 if exits > 1 else 1
	var taken: Dictionary = {}
	var player_doors: Array = []
	var enemy: Array = []
	for slot: int in player_n:
		var wall: StringName = player_walls[slot % player_walls.size()]
		var offset: int = free_offset(rng, wall, taken, radius)
		var row: Dictionary = edge_cell(wall, offset, radius)
		row["role"] = &"player"
		row["slot"] = slot
		player_doors.append(row)
	for index: int in enemy_n:
		var wall: StringName = enemy_walls[index % enemy_walls.size()]
		var offset: int = free_offset(rng, wall, taken, radius)
		var row: Dictionary = edge_cell(wall, offset, radius)
		row["role"] = &"enemy"
		enemy.append(row)
	var first: Dictionary = player_doors[0]
	return {
		"player_doors": player_doors,
		"enemy_doors": enemy,
		"all": player_doors + enemy,
		"player": spawn_across(first, radius),
	}


## Допустимые сдвиги двери вдоль стороны квадрата.
static func offsets(radius: int) -> Array[int]:
	var out: Array[int] = []
	var span: int = mini(2, maxi(0, radius - 2))
	for value: int in range(-span, span + 1):
		if value % 2 == 0:
			out.append(value)
	if out.is_empty():
		out.append(0)
	return out


## Сдвиг двери, который не стоит рядом с уже занятым на этой стене.
static func free_offset(
	rng: RandomNumberGenerator,
	wall: StringName,
	taken: Dictionary,
	radius: int,
) -> int:
	var used: Array = taken.get(wall, [])
	var free: Array[int] = []
	for offset: int in offsets(radius):
		var ok: bool = true
		for other: int in used:
			if absi(offset - other) < 4:
				ok = false
				break
		if ok:
			free.append(offset)
	var pick: int = 0
	if free.is_empty():
		var all_off: Array[int] = offsets(radius)
		pick = all_off[rng.randi() % all_off.size()]
	else:
		pick = free[rng.randi() % free.size()]
	var row: Array = taken.get(wall, [])
	row.append(pick)
	taken[wall] = row
	return pick


## Клетка двери на стороне квадрата по сдвигу вдоль стены.
static func edge_cell(wall: StringName, offset: int, radius: int) -> Dictionary:
	match wall:
		&"s":
			return { "x": offset, "z": radius, "wall": wall }
		&"e":
			return { "x": radius, "z": offset, "wall": wall }
		&"w":
			return { "x": -radius, "z": offset, "wall": wall }
		_:
			return { "x": offset, "z": -radius, "wall": wall }


## Ближайшая клетка пола, которая не занята дверью.
static func nearest_open(mask: Dictionary, blocked: Dictionary, start: Vector2i) -> Dictionary:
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


## Клетка сразу внутри от двери, в пределах радиуса.
static func inward_cell(door: Dictionary, radius: int) -> Dictionary:
	var x: int = int(door.get("x", 0))
	var z: int = int(door.get("z", 0))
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


## Точка игрока на противоположной стороне от первой двери.
static func spawn_across(door: Dictionary, radius: int) -> Dictionary:
	match StringName(door.get("wall", &"n")):
		&"s":
			return { "x": 0, "z": -radius + 1 }
		&"e":
			return { "x": -radius + 1, "z": 0 }
		&"w":
			return { "x": radius - 1, "z": 0 }
		_:
			return { "x": 0, "z": radius - 1 }
