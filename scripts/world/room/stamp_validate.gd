## Приёмка штампа: связность маски, проход, плотность укрытий, видимость появления.
## Зовут arena_stamp.gd (оркестр штампа) и stamp_cover.gd (шаблоны укрытий). extends RefCounted.
## Док: docs/IMPLEMENTED.md
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает room_shape.gd.
const RoomShape := preload("res://scripts/world/room/room_shape.gd")


## Маска связна, укрытия и двери лежат на полу. На старом пути ещё проверяет ширину прохода.
static func shape_ok(built: Dictionary) -> bool:
	var mask: Dictionary = built.get("mask", { })
	if mask.is_empty() or not RoomShape.connected(mask):
		built["why"] = "маска"
		return false
	if int(built.get("layout_ver", 0)) < 2:
		var lane: int = int(built.get("lane_cells", Config.LANE_CELLS))
		if not RoomShape.lane_ok(mask, lane):
			built["why"] = "проход"
			return false
	for cover: Dictionary in built.get("covers", []):
		var cell: Vector2i = Vector2i(int(cover.get("x", 0)), int(cover.get("z", 0)))
		if not mask.has(cell):
			built["why"] = "укрытие"
			return false
	for door: Dictionary in (
		built.get("player_doors", []) + built.get("enemy_doors", [])
		+ (
			[built.get("entry_door", { })] if not (
				built.get("entry_door", { }) as Dictionary
			).is_empty() else []
		)
	):
		var cell: Vector2i = Vector2i(int(door.get("x", 0)), int(door.get("z", 0)))
		if not mask.has(cell):
			built["why"] = "дверь"
			return false
	return true


## Квадратная арена: плотность, карманы, двери, награда, появление не слишком близко и не все на виду.
static func valid(built: Dictionary, radius: int) -> bool:
	var blocked: Dictionary = built["blocked"]
	var width: int = radius * 2 + 1
	var area: int = width * width
	var density: float = float(blocked.size()) / float(area)
	for z: int in range(-radius, radius + 1):
		if blocked.has(Vector2i(0, z)) or blocked.has(Vector2i(1, z)):
			built["why"] = "коридор"
			return false
	var planned: bool = bool(built.get("cover_plan", false))
	if (not planned and (density < Config.COVER_DENSITY_MIN or density > Config.COVER_DENSITY_MAX)):
		built["why"] = "плотность %.3f" % density
		return false
	var player: Dictionary = built["player"]
	var reached: Dictionary = flood(blocked, radius, int(player["x"]), int(player["z"]))
	var open_count: int = 0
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
		if not pad_clear(blocked, int(door["x"]), int(door["z"]), radius):
			built["why"] = "порог"
			return false
	var reward: Dictionary = built["reward"]
	if not reached.has(Vector2i(int(reward["x"]), int(reward["z"]))):
		built["why"] = "награда"
		return false
	var hidden: int = 0
	for spawn: Dictionary in built["spawns"]:
		var cell: Vector2i = Vector2i(int(spawn["x"]), int(spawn["z"]))
		if not reached.has(cell):
			built["why"] = "спавн"
			return false
		var dx: int = cell.x - int(player["x"])
		var dz: int = cell.y - int(player["z"])
		var world: Vector2 = Vector2(dx, dz) * Config.GRID_STEP
		if world.length() < Config.SPAWN_MIN_PLAYER_DISTANCE:
			built["why"] = "близко"
			return false
		if not sees(blocked, int(player["x"]), int(player["z"]), cell.x, cell.y):
			hidden += 1
	if not planned:
		if hidden == 0:
			built["why"] = "видно"
			return false
		if clusters(blocked) < 1:
			built["why"] = "пусто"
			return false
		var score: float = float(clusters(blocked)) + symmetry(blocked)
		if score < Config.ARENA_SCORE_MIN:
			built["why"] = "счёт %.2f" % score
			return false
	return true


## Вокруг клетки двери нет укрытий в соседних клетках.
static func pad_clear(blocked: Dictionary, x: int, z: int, radius: int) -> bool:
	for dz: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var cell: Vector2i = Vector2i(x + dx, z + dz)
			if absi(cell.x) > radius or absi(cell.y) > radius:
				continue
			if blocked.has(cell):
				return false
	return true


## Клетки квадрата, до которых можно дойти от старта, обходя занятые.
static func flood(blocked: Dictionary, radius: int, sx: int, sz: int) -> Dictionary:
	var seen: Dictionary = { }
	var queue: Array[Vector2i] = [Vector2i(sx, sz)]
	seen[queue[0]] = true
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nxt: Vector2i = cell + step
			if absi(nxt.x) > radius or absi(nxt.y) > radius:
				continue
			if blocked.has(nxt) or seen.has(nxt):
				continue
			seen[nxt] = true
			queue.append(nxt)
	return seen


## Прямая между двумя клетками не пересекает занятую клетку.
static func sees(blocked: Dictionary, x0: int, z0: int, x1: int, z1: int) -> bool:
	var dx: int = absi(x1 - x0)
	var dz: int = absi(z1 - z0)
	var sx: int = 1 if x0 < x1 else -1
	var sz: int = 1 if z0 < z1 else -1
	var err: int = dx - dz
	var x: int = x0
	var z: int = z0
	while true:
		if Vector2i(x, z) != Vector2i(x0, z0) and Vector2i(x, z) != Vector2i(x1, z1):
			if blocked.has(Vector2i(x, z)):
				return false
		if x == x1 and z == z1:
			return true
		var doubled: int = err * 2
		if doubled > -dz:
			err -= dz
			x += sx
		if doubled < dx:
			err += dx
			z += sz
	return true


## Сколько отдельных групп соседних занятых клеток.
static func clusters(blocked: Dictionary) -> int:
	var seen: Dictionary = { }
	var count: int = 0
	for key: Vector2i in blocked.keys():
		if seen.has(key):
			continue
		count += 1
		var queue: Array[Vector2i] = [key]
		seen[key] = true
		while not queue.is_empty():
			var cell: Vector2i = queue.pop_front()
			var dirs: Array[Vector2i] = [
				Vector2i(1, 0),
				Vector2i(-1, 0),
				Vector2i(0, 1),
				Vector2i(0, -1),
			]
			for step: Vector2i in dirs:
				var nxt: Vector2i = cell + step
				if blocked.has(nxt) and not seen.has(nxt):
					seen[nxt] = true
					queue.append(nxt)
	return count


## Доля занятых клеток, у которых есть зеркальная пара по оси X.
static func symmetry(blocked: Dictionary) -> float:
	if blocked.is_empty():
		return 0.0
	var pairs: int = 0
	for key: Vector2i in blocked.keys():
		if blocked.has(Vector2i(-key.x, key.y)):
			pairs += 1
	return float(pairs) / float(blocked.size())
