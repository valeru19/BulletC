## Карта этажа и сборка арены из шаблонов. Без узлов сцены: тот же код
## крутит забег и проверка тысячи сидов.
extends RefCounted

const Config := preload("res://scripts/data/config.gd")
const Biomes := preload("res://scripts/data/biomes.gd")

const ROOM_COMBAT := &"combat"
const ROOM_ELITE := &"elite"
const ROOM_SHOP := &"shop"
const ROOM_CHEST := &"chest"
const ROOM_ALTAR := &"altar"
const ROOM_EVENT := &"event"
const ROOM_REST := &"rest"
const ROOM_MINIBOSS := &"miniboss"
const ROOM_BOSS := &"boss"

const _PATTERNS: Array = [
	[1, 2, 2, 1, 1, 1],
	[1, 2, 1, 2, 1, 1, 1],
	[1, 2, 2, 2, 1, 1, 1],
	[1, 3, 2, 1, 1, 1],
	[1, 2, 3, 2, 1, 1],
]

# Двенадцать шаблонов. Клетки относительно якоря, дыры между ними — проходы.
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


static func make_map(rng: RandomNumberGenerator) -> Dictionary:
	var floors: Array = []
	for biome: int in Config.MAP_FLOOR_COUNT:
		floors.append(_floor(rng, biome))
	return {"floors": floors}


static func map_reaches_boss(map: Dictionary) -> bool:
	for floor_row: Dictionary in map["floors"]:
		var nodes: Array = floor_row["nodes"]
		if nodes.is_empty():
			return false
		var seen: Dictionary = {0: true}
		var queue: Array[int] = [0]
		while not queue.is_empty():
			var current: int = queue.pop_front()
			for nxt: int in nodes[current]["next"]:
				if seen.has(nxt):
					continue
				seen[nxt] = true
				queue.append(nxt)
		if seen.size() != nodes.size():
			return false
		if StringName(nodes.back()["type"]) != ROOM_BOSS:
			return false
		for index: int in nodes.size() - 1:
			if (nodes[index]["next"] as Array).is_empty():
				return false
	return true


static func make_arena(
	rng: RandomNumberGenerator,
	biome: int,
	radius: int,
	exits: int
) -> Dictionary:
	var names: PackedStringArray = []
	var first_why := ""
	for attempt: int in Config.ARENA_REGEN_TRIES:
		var built := _compose(rng, biome, radius, exits)
		names = built["names"]
		if _valid(built, radius):
			built["attempts"] = attempt + 1
			built["ok"] = true
			built["first_why"] = first_why
			_spread(built, rng)
			return built
		if attempt == 0:
			first_why = str(built.get("why", "счёт"))
	var fallback := _fallback(biome, radius, exits)
	fallback["names"] = PackedStringArray(["запасной"])
	fallback["attempts"] = Config.ARENA_REGEN_TRIES + 1
	fallback["ok"] = _valid(fallback, radius)
	fallback["first_why"] = first_why
	_spread(fallback, rng)
	return fallback


static func _pick_template(rng: RandomNumberGenerator, biome: int) -> int:
	var prefer: Array = Biomes.templates(biome)
	if not prefer.is_empty() and rng.randf() < 0.8:
		return int(prefer[rng.randi() % prefer.size()])
	return rng.randi() % _TEMPLATES.size()


static func _spread(built: Dictionary, rng: RandomNumberGenerator) -> void:
	var biome := int(built.get("biome", 0))
	var radius := int(built.get("radius", 6))
	var blocked: Dictionary = built.get("blocked", {})
	var open: Array[Vector2i] = []
	for z: int in range(-radius + 2, radius - 1):
		for x: int in range(-radius + 2, radius - 1):
			var cell := Vector2i(x, z)
			if blocked.has(cell) or _reserved(x, z, radius):
				continue
			if absi(x) <= 1 and z >= radius - 3:
				continue
			open.append(cell)
	var kinds: Array = Biomes.hazards(biome)
	var hazards: Array = []
	var count := mini(5, open.size())
	for index: int in count:
		if open.is_empty() or kinds.is_empty():
			break
		var spot: Vector2i = open[rng.randi() % open.size()]
		open.erase(spot)
		hazards.append({
			"x": spot.x,
			"z": spot.y,
			"kind": kinds[index % kinds.size()],
			"push": 1.0 if rng.randf() < 0.5 else -1.0,
			"axis": 0.0 if index % 2 == 0 else 1.0,
		})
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
	built["hazards"] = hazards
	built["gate"] = {"x": 0, "z": gate_z}
	built["switch"] = {"x": switch_cell.x, "z": switch_cell.y}
	built["turret"] = {"x": turret_cell.x, "z": turret_cell.y}


static func fights(room_type: StringName) -> bool:
	return (
		room_type == ROOM_COMBAT
		or room_type == ROOM_ELITE
		or room_type == ROOM_MINIBOSS
		or room_type == ROOM_BOSS
	)


static func room_title(room_type: StringName, hidden: bool) -> String:
	if hidden:
		return "?"
	match room_type:
		ROOM_COMBAT:
			return "Бой"
		ROOM_ELITE:
			return "Элита"
		ROOM_SHOP:
			return "Лавка"
		ROOM_CHEST:
			return "Сундук"
		ROOM_ALTAR:
			return "Алтарь"
		ROOM_EVENT:
			return "Событие"
		ROOM_REST:
			return "Привал"
		ROOM_MINIBOSS:
			return "Мини-босс"
		ROOM_BOSS:
			return "Босс"
	return "Комната"


static func _floor(rng: RandomNumberGenerator, biome: int) -> Dictionary:
	var pattern: Array = _PATTERNS[rng.randi() % _PATTERNS.size()]
	var nodes: Array = []
	var layers: Array = []
	for layer_index: int in pattern.size():
		var layer: Array[int] = []
		for _slot: int in int(pattern[layer_index]):
			layer.append(nodes.size())
			nodes.append({
				"layer": layer_index,
				"type": ROOM_COMBAT,
				"next": [],
				"hidden": false,
			})
		layers.append(layer)
	for layer_index: int in layers.size() - 1:
		var left: Array = layers[layer_index]
		var right: Array = layers[layer_index + 1]
		if right.size() == 1:
			for node_index: int in left:
				nodes[node_index]["next"].append(int(right[0]))
		elif left.size() == 1:
			nodes[int(left[0])]["next"] = right.duplicate()
		else:
			for index: int in left.size():
				var dest: int = mini(index, right.size() - 1)
				nodes[int(left[index])]["next"] = [int(right[dest])]
			for index: int in right.size():
				var parent: int = mini(index, left.size() - 1)
				var nxt: Array = nodes[int(left[parent])]["next"]
				if not nxt.has(int(right[index])):
					nxt.append(int(right[index]))
			if rng.randf() < 0.5 and right.size() >= 2:
				var cross: Array = nodes[int(left[0])]["next"]
				var far := int(right[right.size() - 1])
				if not cross.has(far):
					cross.append(far)
	var last := nodes.size() - 1
	nodes[0]["type"] = ROOM_COMBAT
	nodes[last]["type"] = ROOM_BOSS
	nodes[last - 1]["type"] = ROOM_REST if rng.randf() < 0.5 else ROOM_SHOP
	for index: int in nodes.size():
		if index == 0 or index >= last - 1:
			continue
		var layer: int = int(nodes[index]["layer"])
		nodes[index]["type"] = _roll_type(rng, layer)
		nodes[index]["hidden"] = nodes[index]["type"] == ROOM_EVENT
	return {
		"biome": biome,
		"name": Config.BIOME_NAMES[biome],
		"nodes": nodes,
	}


static func open_endless(map: Dictionary) -> void:
	var floors: Array = map.get("floors", [])
	for index: int in floors.size():
		if posmod(index, Config.MAP_FLOOR_COUNT) == 2:
			continue
		var nodes: Array = floors[index]["nodes"]
		if nodes.is_empty():
			continue
		nodes[nodes.size() - 1]["type"] = ROOM_COMBAT


static func grow(map: Dictionary, rng: RandomNumberGenerator, floor_index: int) -> void:
	var biome := posmod(floor_index, Config.MAP_FLOOR_COUNT)
	var floor := _floor(rng, biome)
	if posmod(floor_index, Config.MAP_FLOOR_COUNT) != 2:
		var nodes: Array = floor["nodes"]
		if not nodes.is_empty():
			nodes[nodes.size() - 1]["type"] = ROOM_COMBAT
	(map["floors"] as Array).append(floor)


static func _roll_type(rng: RandomNumberGenerator, layer: int) -> StringName:
	var roll := rng.randi() % 10
	if layer <= 1:
		if roll < 4:
			return ROOM_COMBAT
		if roll < 6:
			return ROOM_CHEST
		if roll < 8:
			return ROOM_EVENT
		return ROOM_ELITE
	if roll < 3:
		return ROOM_COMBAT
	if roll < 5:
		return ROOM_ELITE
	if roll < 6:
		return ROOM_CHEST
	if roll < 7:
		return ROOM_ALTAR
	if roll < 9:
		return ROOM_EVENT
	return ROOM_MINIBOSS


static func _compose(
	rng: RandomNumberGenerator,
	biome: int,
	radius: int,
	exits: int
) -> Dictionary:
	var blocked: Dictionary = {}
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
	_stamp(anchored, _TEMPLATES[anchor], rng.randi() % 4, rng.randf() < 0.5, Vector2i(-4, band), radius)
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


static func _fallback(biome: int, radius: int, exits: int) -> Dictionary:
	var blocked: Dictionary = {}
	for z: int in [-2, 0, 2]:
		for x: int in [-7, -5, -3, 3, 5, 7]:
			if _reserved(x, z, radius) or absi(x) > radius or absi(z) > radius:
				continue
			blocked[Vector2i(x, z)] = &"box"
	_barrel(blocked, radius, null)
	return _pack(blocked, biome, radius, exits, PackedStringArray(["запасной"]))


static func _stamp(
	blocked: Dictionary,
	cells: Array,
	turns: int,
	mirror: bool,
	origin: Vector2i,
	radius: int
) -> void:
	for cell: Array in cells:
		var point := _rot(int(cell[0]), int(cell[1]), turns)
		if mirror:
			point.x = -point.x
		var placed := Vector2i(origin.x + point.x, origin.y + point.y)
		_put(blocked, placed.x, placed.y, radius, _KINDS[absi(placed.x + placed.y) % _KINDS.size()])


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


static func _put(blocked: Dictionary, x: int, z: int, radius: int, kind: StringName) -> void:
	if absi(x) > radius or absi(z) > radius:
		return
	if _reserved(x, z, radius) or _spawn_cell(x, z, radius):
		return
	var cell := Vector2i(x, z)
	if blocked.has(cell):
		return
	blocked[cell] = kind


static func _spawn_cell(x: int, z: int, radius: int) -> bool:
	return (
		Vector2i(x, z) == Vector2i(-radius + 2, -radius + 2)
		or Vector2i(x, z) == Vector2i(radius - 2, -radius + 2)
		or Vector2i(x, z) == Vector2i(-radius + 2, -radius + 4)
	)


static func _accepts(
	blocked: Dictionary,
	biome: int,
	radius: int,
	exits: int,
	names: PackedStringArray
) -> bool:
	return _valid(_pack(blocked, biome, radius, exits, names), radius)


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
			if blocked.has(spot) or _reserved(spot.x, spot.y, radius) or _spawn_cell(spot.x, spot.y, radius):
				continue
			if absi(spot.y - (radius - 1)) + absi(spot.x) < 4:
				continue
			blocked[spot] = &"barrel"
			return true
	return false


static func _pack(
	blocked: Dictionary,
	biome: int,
	radius: int,
	exits: int,
	names: PackedStringArray
) -> Dictionary:
	var covers: Array = []
	for key: Vector2i in blocked.keys():
		covers.append({"x": key.x, "z": key.y, "kind": blocked[key]})
	var player := Vector2i(0, radius - 1)
	var doors: Array = [{"x": 0, "z": -radius, "slot": 0}]
	if exits > 1:
		doors.append({"x": radius, "z": 0, "slot": 1})
	if exits > 2:
		doors.append({"x": -radius, "z": 0, "slot": 2})
	var spawns: Array = [
		{"x": -radius + 2, "z": -radius + 2},
		{"x": radius - 2, "z": -radius + 2},
		{"x": -radius + 2, "z": -radius + 4},
	]
	return {
		"biome": biome,
		"radius": radius,
		"covers": covers,
		"blocked": blocked,
		"player": {"x": player.x, "z": player.y},
		"doors": doors,
		"spawns": spawns,
		"reward": {"x": 0, "z": 0},
		"names": names,
		"ok": false,
		"attempts": 1,
	}


static func _reserved(x: int, z: int, radius: int) -> bool:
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


static func _rot(x: int, z: int, turns: int) -> Vector2i:
	var rx := x
	var rz := z
	for _turn: int in turns:
		var next_x := rz
		var next_z := -rx
		rx = next_x
		rz = next_z
	return Vector2i(rx, rz)


static func _valid(built: Dictionary, radius: int) -> bool:
	var blocked: Dictionary = built["blocked"]
	var width := radius * 2 + 1
	var area := width * width
	var density := float(blocked.size()) / float(area)
	for z: int in range(-radius, radius + 1):
		if blocked.has(Vector2i(0, z)) or blocked.has(Vector2i(1, z)):
			built["why"] = "коридор"
			return false
	if density < Config.COVER_DENSITY_MIN or density > Config.COVER_DENSITY_MAX:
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
		var world := Vector2(cell.x - int(player["x"]), cell.y - int(player["z"])) * Config.GRID_STEP
		if world.length() < Config.SPAWN_MIN_PLAYER_DISTANCE:
			built["why"] = "близко"
			return false
		if not _sees(blocked, int(player["x"]), int(player["z"]), cell.x, cell.y):
			hidden += 1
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


static func _pad_clear(blocked: Dictionary, x: int, z: int, radius: int) -> bool:
	for dz: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var cell := Vector2i(x + dx, z + dz)
			if absi(cell.x) > radius or absi(cell.y) > radius:
				continue
			if blocked.has(cell):
				return false
	return true


static func _flood(blocked: Dictionary, radius: int, sx: int, sz: int) -> Dictionary:
	var seen: Dictionary = {}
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


static func _clusters(blocked: Dictionary) -> int:
	var seen: Dictionary = {}
	var count := 0
	for key: Vector2i in blocked.keys():
		if seen.has(key):
			continue
		count += 1
		var queue: Array[Vector2i] = [key]
		seen[key] = true
		while not queue.is_empty():
			var cell: Vector2i = queue.pop_front()
			for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nxt := cell + step
				if blocked.has(nxt) and not seen.has(nxt):
					seen[nxt] = true
					queue.append(nxt)
	return count


static func _symmetry(blocked: Dictionary) -> float:
	if blocked.is_empty():
		return 0.0
	var twins := 0
	for key: Vector2i in blocked.keys():
		if blocked.has(Vector2i(-key.x, key.y)):
			twins += 1
	return float(twins) / float(blocked.size())
