## Шаблоны укрытий квадратной арены: дерево, металл, бетон, бочки.
## Зовут arena_stamp.gd (оркестр штампа). extends RefCounted. План дверей передаётся аргументом.
## Док: docs/IMPLEMENTED.md
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает biomes.gd (карточки объектов).
const Biomes := preload("res://scripts/data/biomes.gd")
## Подключает archetypes.gd (планы помещений).
const Archetypes := preload("res://scripts/data/archetypes.gd")
## Подключает stamp_validate.gd.
const StampValidate := preload("res://scripts/world/room/stamp_validate.gd")

## Готовые наборы клеток укрытий на квадрате арены.
const TEMPLATES: Array = [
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

## Виды укрытий, которые чередуются при постановке шаблона.
const KINDS: Array[StringName] = [&"column", &"box", &"wood"]


## Если план укрытий уже готов — только приёмка. Иначе добавляет клетки архетипа и откатывает при провале.
static func overlay(
	built: Dictionary,
	biome: int,
	radius: int,
	exits: int,
	plan: Dictionary,
) -> void:
	if bool(built.get("cover_plan", false)):
		built["ok"] = StampValidate.valid(built, radius)
		return
	var extra: Dictionary = Archetypes.template_blocked(StringName(built.get("archetype", &"")))
	if extra.is_empty():
		return
	var blocked: Dictionary = built.get("blocked", { }).duplicate()
	var saved_blocked: Dictionary = built.get("blocked", { })
	var saved_covers: Array = built.get("covers", [])
	var names: PackedStringArray = built.get("names", PackedStringArray())
	var room_type: StringName = StringName(built.get("room_type", &"combat"))
	for cell: Vector2i in extra.keys():
		var kind: StringName = Archetypes.fit_kind(StringName(extra[cell]), biome, room_type)
		if blocked.has(cell):
			blocked[cell] = kind
			continue
		if reserved(cell.x, cell.y, radius, plan) or spawn_cell(cell.x, cell.y, radius):
			continue
		var trial: Dictionary = blocked.duplicate()
		trial[cell] = kind
		if accepts(trial, biome, radius, exits, names, plan):
			blocked = trial
	var marked: Dictionary = { }
	for cover: Dictionary in built.get("covers", []):
		if bool(cover.get("foreign", false)):
			marked[Vector2i(int(cover["x"]), int(cover["z"]))] = cover
	var covers: Array = []
	for key: Vector2i in blocked.keys():
		var row: Dictionary = { "x": key.x, "z": key.y, "kind": blocked[key] }
		if StringName(built.get("shape", &"")) == &"maze" and StringName(blocked[key]) == &"wood":
			row["is_column"] = true
		if marked.has(key):
			row["foreign"] = true
			row["foreign_from"] = marked[key].get("foreign_from", &"")
		covers.append(row)
	built["blocked"] = blocked
	built["covers"] = covers
	if not StampValidate.valid(built, radius):
		built["blocked"] = saved_blocked
		built["covers"] = saved_covers
		built["ok"] = true
		return
	built["ok"] = true


## Номер шаблона: чаще из списка объекта, иначе любой из TEMPLATES.
static func pick_template(rng: RandomNumberGenerator, biome: int) -> int:
	var prefer: Array = Biomes.templates(biome)
	if not prefer.is_empty() and rng.randf() < 0.8:
		return int(prefer[rng.randi() % prefer.size()])
	return rng.randi() % TEMPLATES.size()


## Собирает укрытия квадрата: каркас, якорь, части, зеркало, бочка.
static func compose(
	rng: RandomNumberGenerator,
	biome: int,
	radius: int,
	exits: int,
	plan: Dictionary,
) -> Dictionary:
	var blocked: Dictionary = { }
	var names: PackedStringArray = PackedStringArray()
	var band: int = [-2, 0, 2][rng.randi() % 3]
	var shift: int = rng.randi() % KINDS.size()
	for z: int in [band - 2, band, band + 2]:
		for x: int in [-7, -5, -3, 3, 5, 7]:
			put(blocked, x, z, radius, KINDS[(absi(x) + shift) % KINDS.size()], plan)
	put(blocked, -2, band, radius, &"column", plan)
	put(blocked, 3, band, radius, &"column", plan)
	names.append("каркас-%d" % band)
	var anchor: int = pick_template(rng, biome)
	var anchored: Dictionary = blocked.duplicate()
	stamp(
		anchored,
		TEMPLATES[anchor],
		rng.randi() % 4,
		rng.randf() < 0.5,
		Vector2i(-4, band),
		radius,
		plan,
	)
	if accepts(anchored, biome, radius, exits, names, plan):
		blocked = anchored
		names.append("якорь-%d" % anchor)
	var extra: int = rng.randi() % 3
	for piece: int in extra:
		var index: int = pick_template(rng, biome)
		var spot: Vector2i = Vector2i(-5 + piece * 5, band - 2 + piece * 2)
		var trial: Dictionary = blocked.duplicate()
		stamp(trial, TEMPLATES[index], rng.randi() % 4, false, spot, radius, plan)
		if accepts(trial, biome, radius, exits, names, plan):
			blocked = trial
			names.append("часть-%d" % index)
	if rng.randf() < 0.7:
		var mirrored: Dictionary = blocked.duplicate()
		mirror(mirrored, radius, plan)
		if accepts(mirrored, biome, radius, exits, names, plan):
			blocked = mirrored
			names.append("зеркало")
	if rng.randf() < 0.8 and not blocked.is_empty():
		var keys: Array = blocked.keys()
		var trial: Dictionary = blocked.duplicate()
		trial.erase(keys[rng.randi() % keys.size()])
		if accepts(trial, biome, radius, exits, names, plan):
			blocked = trial
			names.append("сбой")
	var with_barrel: Dictionary = blocked.duplicate()
	if (
		barrel(with_barrel, radius, rng, plan)
		and accepts(with_barrel, biome, radius, exits, names, plan)
	):
		blocked = with_barrel
	return pack(blocked, biome, radius, exits, names)


## Запасной набор ящиков, если сборка не прошла приёмку.
static func fallback(biome: int, radius: int, exits: int, plan: Dictionary) -> Dictionary:
	var blocked: Dictionary = { }
	for z: int in [-2, 0, 2]:
		for x: int in [-7, -5, -3, 3, 5, 7]:
			if reserved(x, z, radius, plan) or absi(x) > radius or absi(z) > radius:
				continue
			blocked[Vector2i(x, z)] = &"box"
	barrel(blocked, radius, null, plan)
	return pack(blocked, biome, radius, exits, PackedStringArray(["запасной"]))


## Кладёт клетки шаблона со сдвигом, поворотом и зеркалом.
static func stamp(
	blocked: Dictionary,
	cells: Array,
	turns: int,
	do_mirror: bool,
	origin: Vector2i,
	radius: int,
	plan: Dictionary,
) -> void:
	for cell: Array in cells:
		var point: Vector2i = rot(int(cell[0]), int(cell[1]), turns)
		if do_mirror:
			point.x = -point.x
		var placed: Vector2i = Vector2i(origin.x + point.x, origin.y + point.y)
		put(
			blocked,
			placed.x,
			placed.y,
			radius,
			KINDS[absi(placed.x + placed.y) % KINDS.size()],
			plan,
		)


## Копирует укрытия на зеркальную клетку по оси X, если клетка свободна.
static func mirror(blocked: Dictionary, radius: int, plan: Dictionary) -> void:
	var copies: Array[Vector2i] = []
	var kinds: Array[StringName] = []
	for key: Vector2i in blocked.keys():
		var twin: Vector2i = Vector2i(-key.x, key.y)
		if twin == key or blocked.has(twin):
			continue
		if absi(twin.x) > radius or absi(twin.y) > radius:
			continue
		if reserved(twin.x, twin.y, radius, plan) or spawn_cell(twin.x, twin.y, radius):
			continue
		copies.append(twin)
		kinds.append(blocked[key])
	for index: int in copies.size():
		blocked[copies[index]] = kinds[index]


## Кладёт одно укрытие, если клетка в радиусе и не занята дверью или появлениеом.
static func put(
	blocked: Dictionary,
	x: int,
	z: int,
	radius: int,
	kind: StringName,
	plan: Dictionary,
) -> void:
	if absi(x) > radius or absi(z) > radius:
		return
	if reserved(x, z, radius, plan) or spawn_cell(x, z, radius):
		return
	var cell: Vector2i = Vector2i(x, z)
	if blocked.has(cell):
		return
	blocked[cell] = kind


## Клетка одной из трёх точек появления квадрата.
static func spawn_cell(x: int, z: int, radius: int) -> bool:
	return (
		Vector2i(x, z) == Vector2i(-radius + 2, -radius + 2)
		or Vector2i(x, z) == Vector2i(radius - 2, -radius + 2)
		or Vector2i(x, z) == Vector2i(-radius + 2, -radius + 4)
	)


## Набор укрытий проходит приёмку stamp_validate.gd (проверка квадрата).
static func accepts(
	blocked: Dictionary,
	biome: int,
	radius: int,
	exits: int,
	names: PackedStringArray,
	_plan: Dictionary,
) -> bool:
	return StampValidate.valid(pack(blocked, biome, radius, exits, names), radius)


## Ставит одну бочку рядом с уже стоящим укрытием.
static func barrel(
	blocked: Dictionary,
	radius: int,
	rng: RandomNumberGenerator,
	plan: Dictionary,
) -> bool:
	var keys: Array = blocked.keys()
	if keys.is_empty():
		return false
	var start: int = 0 if rng == null else rng.randi() % keys.size()
	for step: int in keys.size():
		var key: Vector2i = keys[(start + step) % keys.size()]
		for offset: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var spot: Vector2i = key + offset
			if absi(spot.x) > radius or absi(spot.y) > radius:
				continue
			if (
				blocked.has(spot) or reserved(spot.x, spot.y, radius, plan)
				or spawn_cell(spot.x, spot.y, radius)
			):
				continue
			if near_player(spot.x, spot.y, radius, plan):
				continue
			blocked[spot] = &"barrel"
			return true
	return false


## Собирает словарь штампа квадрата: укрытия, двери, появление, награда.
static func pack(
	blocked: Dictionary,
	biome: int,
	radius: int,
	exits: int,
	names: PackedStringArray,
) -> Dictionary:
	var covers: Array = []
	for key: Vector2i in blocked.keys():
		covers.append({ "x": key.x, "z": key.y, "kind": blocked[key] })
	var player: Vector2i = Vector2i(0, radius - 1)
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


## Клетка занята игроком, дверью или проходом квадрата.
static func reserved(x: int, z: int, radius: int, plan: Dictionary) -> bool:
	if near_player(x, z, radius, plan):
		return true
	for door: Dictionary in plan.get("all", []):
		if x == int(door.get("x", 0)) and z == int(door.get("z", 0)):
			return true
	if not plan.get("player_doors", []).is_empty():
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


## Клетка рядом с точкой игрока на квадрате.
static func near_player(x: int, z: int, radius: int, plan: Dictionary) -> bool:
	var spawn: Dictionary = plan.get("player", { "x": 0, "z": radius - 1 })
	return absi(x - int(spawn.get("x", 0))) <= 2 and absi(z - int(spawn.get("z", radius - 1))) <= 1


## Клетка в соседстве порога двери, внутри радиуса.
static func pad_cell(x: int, z: int, dx: int, dz: int, radius: int) -> bool:
	if absi(x) > radius or absi(z) > radius:
		return false
	return absi(x - dx) <= 1 and absi(z - dz) <= 1


## Поворот клетки шаблона на четверть оборота заданное число раз.
static func rot(x: int, z: int, turns: int) -> Vector2i:
	var rx: int = x
	var rz: int = z
	for _turn: int in turns:
		var next_x: int = rz
		var next_z: int = -rx
		rx = next_x
		rz = next_z
	return Vector2i(rx, rz)


## Снимает укрытия с порогов дверей и рядом с игроком.
static func strip_pads(built: Dictionary, radius: int, plan: Dictionary) -> void:
	var blocked: Dictionary = built.get("blocked", { }).duplicate()
	var kept: Array = []
	var doors: Array = plan.get("all", [])
	for cover: Dictionary in built.get("covers", []):
		var x: int = int(cover.get("x", 0))
		var z: int = int(cover.get("z", 0))
		var on_door: bool = false
		for door: Dictionary in doors:
			if pad_cell(x, z, int(door.get("x", 0)), int(door.get("z", 0)), radius):
				on_door = true
				break
		if on_door or near_player(x, z, radius, plan):
			blocked.erase(Vector2i(x, z))
			continue
		kept.append(cover)
	built["blocked"] = blocked
	built["covers"] = kept
