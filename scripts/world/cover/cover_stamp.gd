## Расстановка укрытий, роли комнат и награды тупиков. Опасности не ставит и контур не меняет.
## Не узел: граф помещения зовёт apply. Сборные плиты ставит Archetypes.assemble через cover_kit.gd.
## Док: docs/ARCHETYPES.md
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает archetypes.gd (планы помещений).
const Archetypes := preload("res://scripts/data/archetypes.gd")

## Роль комнаты: перестрелка, низкие укрытия предпочтительны.
const ROLE_FIRE := &"firefight"
## Роль комнаты: ближний бой.
const ROLE_MELEE := &"melee"
## Роль комнаты: засада.
const ROLE_AMBUSH := &"ambush"
## Роль комнаты: опасности пола.
const ROLE_HAZARD := &"hazard"
## Роль комнаты: отдых, без дверей противника.
const ROLE_REST := &"rest"

## Палитра укрытий архетипа: низкое, высокое, крупный объект, бочки.
const PALETTE: Dictionary = {
	&"wh_dock": { "low": &"wood", "high": &"box", "prop": &"", "barrel": true },
	&"wh_maze": { "low": &"wood", "high": &"wood", "prop": &"rack", "barrel": false },
	&"wh_office": { "low": &"wood", "high": &"wood", "prop": &"", "barrel": false },
	&"wh_cold": { "low": &"box", "high": &"box", "prop": &"", "barrel": false },
	&"sh_line": { "low": &"box", "high": &"box", "prop": &"machine", "barrel": false },
	&"sh_hall": { "low": &"box", "high": &"box", "prop": &"", "barrel": true },
	&"sh_booth": { "low": &"box", "high": &"box", "prop": &"", "barrel": false },
	&"sh_tools": { "low": &"wood", "high": &"box", "prop": &"rack", "barrel": false },
	&"yd_load": { "low": &"box", "high": &"box", "prop": &"car", "barrel": true },
	&"yd_park": { "low": &"wood", "high": &"box", "prop": &"car", "barrel": false },
	&"yd_fence": { "low": &"box", "high": &"column", "prop": &"", "barrel": false },
	&"yd_ruin": { "low": &"wood", "high": &"column", "prop": &"", "barrel": false },
}


## Ставит укрытия по расстановке архетипа, роли и тупиковую добычу. Сборные плиты — Archetypes.assemble.
static func apply(built: Dictionary, rng: RandomNumberGenerator, room_type: StringName) -> void:
	var id := StringName(built.get("archetype", &""))
	_roles(built, rng, room_type, id)
	var mouths := _mouths(built)
	var mask: Dictionary = built.get("mask", { })
	var blocked: Dictionary = { }
	var covers: Array = []
	var trimmed := 0
	var layouts: Dictionary = { }
	var names: Array = Archetypes.layout_names(id)
	var pal: Dictionary = PALETTE.get(id, PALETTE[&"wh_dock"])
	var elite := room_type == &"elite" or room_type == &"boss" or room_type == &"miniboss"
	var keep := keepout(built)
	for room: Dictionary in built.get("rooms", []):
		var rot := rng.randi() % 4
		var layout_name: StringName = names[rng.randi() % names.size()]
		layouts[int(room["id"])] = layout_name
		var want := _want(room, rng, elite)
		var props := _prop_want(room, rng, pal)
		var put := _fill_room(
			built, room, rng, layout_name, rot, pal, want, props, elite, mouths, mask, blocked, covers, keep
		)
		if put < want:
			trimmed += 1
		_barrels(room, rng, pal, mouths, mask, blocked, covers, keep, elite)
	for hall: Dictionary in built.get("corridors", []):
		var want_h := rng.randi_range(Config.COVER_HALL_N.x, Config.COVER_HALL_N.y)
		var put_h := 0
		if want_h > 0:
			put_h = _fill_hall(hall, rng, pal, mouths, mask, blocked, covers, keep)
		if put_h < want_h:
			trimmed += 1
	_biome(covers, int(built.get("biome", 0)), room_type)
	built["blocked"] = { }
	for row: Dictionary in covers:
		built["blocked"][Vector2i(int(row["x"]), int(row["z"]))] = StringName(row["kind"])
	built["covers"] = covers
	built["cover_plan"] = true
	built["cover_trim"] = trimmed
	built["cover_layouts"] = layouts
	Archetypes.assemble(built, rng)
	_foreign(built, rng, covers)
	_stubs(built, rng)
	_strip_rest(built)


## Число укрытий без бочек.
static func counted_n(covers: Array) -> int:
	var n := 0
	for row: Dictionary in covers:
		if StringName(row.get("kind", &"")) == &"barrel":
			continue
		n += 1
	return n


## От первого устья можно дойти до остальных по полу, не заходя в узкие тупики.
static func aisle_ok(mask: Dictionary, blocked: Dictionary, mouths: Dictionary) -> bool:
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
			if seen.has(nxt) or not mask.has(nxt) or blocked.has(nxt):
				continue
			if not mouths.has(nxt) and not _wide_cell(mask, blocked, nxt):
				continue
			seen[nxt] = true
			q.append(nxt)
	for key: Vector2i in keys:
		if not seen.has(key):
			return false
	return true


## У клетки есть открытый сосед по стороне.
static func _wide_cell(mask: Dictionary, blocked: Dictionary, cell: Vector2i) -> bool:
	for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nxt := cell + step
		if mask.has(nxt) and not blocked.has(nxt):
			return true
	return false


## Клетки ближе COVER_DOOR_CLEAR_M к дверям и устьям коридоров.
static func keepout(built: Dictionary) -> Dictionary:
	var out: Dictionary = { }
	var step := Config.GRID_STEP
	var lim := Config.COVER_DOOR_CLEAR_M
	var anchors: Array[Vector2] = []
	for door: Dictionary in (
		built.get("player_doors", [])
		+ built.get("enemy_doors", [])
		+ ([built.get("entry_door", { })] if not (built.get("entry_door", { }) as Dictionary).is_empty() else [])
	):
		anchors.append(Vector2(float(int(door.get("x", 0))) * step, float(int(door.get("z", 0))) * step))
	var zone_of: Dictionary = built.get("zone_of", { })
	for hall: Dictionary in built.get("corridors", []):
		var cells: Dictionary = hall.get("cells", { })
		for cell: Vector2i in cells.keys():
			for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nxt := cell + dir
				if int(zone_of.get(nxt, -1)) < 0:
					continue
				if cells.has(nxt):
					continue
				anchors.append(Vector2(float(cell.x) * step, float(cell.y) * step))
				anchors.append(Vector2(float(nxt.x) * step, float(nxt.y) * step))
	var crate: Dictionary = built.get("kit_crate", { })
	if not crate.is_empty():
		anchors.append(Vector2(float(int(crate.get("x", 0))) * step, float(int(crate.get("z", 0))) * step))
	var reach := int(ceili(lim / step)) + 1
	var lim2 := lim * lim
	var seen: Dictionary = { }
	for a: Vector2 in anchors:
		var cx := int(round(a.x / step))
		var cz := int(round(a.y / step))
		for dz: int in range(-reach, reach + 1):
			for dx: int in range(-reach, reach + 1):
				var cell := Vector2i(cx + dx, cz + dz)
				if seen.has(cell):
					continue
				var p := Vector2(float(cell.x) * step, float(cell.y) * step)
				if p.distance_squared_to(a) < lim2:
					out[cell] = true
					seen[cell] = true
	return out


## Клетка в круге диаметром ARENA_CENTER_M от центра комнаты.
static func center_cell(room: Dictionary, cell: Vector2i) -> bool:
	var cx := float(int(room["x"])) + float(int(room["w"])) * 0.5
	var cz := float(int(room["z"])) + float(int(room["h"])) * 0.5
	var dx := (float(cell.x) + 0.5 - cx) * Config.GRID_STEP
	var dz := (float(cell.y) + 0.5 - cz) * Config.GRID_STEP
	var r := Config.ARENA_CENTER_M * 0.5
	return dx * dx + dz * dz < r * r


## Клетка свободна от keepout, зазора COVER_GAP_M до соседей и стен комнаты.
static func gap_ok(room: Dictionary, cell: Vector2i, blocked: Dictionary, keep: Dictionary) -> bool:
	if keep.has(cell):
		return false
	var foot := Config.COVER_BOX_SIZE.x
	var step := Config.GRID_STEP
	for other: Vector2i in blocked.keys():
		var dx := absi(cell.x - other.x)
		var dz := absi(cell.y - other.y)
		if dx == 0 and dz == 0:
			return false
		var dist := Vector2(float(dx), float(dz)).length() * step
		var gap := dist - foot
		if gap < 0.05:
			if dx + dz != 1:
				return false
		elif gap < Config.COVER_GAP_M:
			return false
	var left := float(cell.x - int(room["x"])) * step
	var right := float(int(room["x"]) + int(room["w"]) - 1 - cell.x) * step
	var north := float(cell.y - int(room["z"])) * step
	var south := float(int(room["z"]) + int(room["h"]) - 1 - cell.y) * step
	for g: float in [left, right, north, south]:
		if g > 0.05 and g < Config.COVER_GAP_M:
			return false
	return true


## Сколько укрытий хочет комната: крупная или элита — COVER_LARGE_N, иначе COVER_SMALL_N.
static func _want(room: Dictionary, rng: RandomNumberGenerator, elite: bool) -> int:
	if StringName(room.get("kind", &"")) == &"large" or elite:
		return rng.randi_range(Config.COVER_LARGE_N.x, Config.COVER_LARGE_N.y)
	return rng.randi_range(Config.COVER_SMALL_N.x, Config.COVER_SMALL_N.y)


## Сколько крупных объектов ставить. Без prop в палитре — ноль.
static func _prop_want(room: Dictionary, rng: RandomNumberGenerator, pal: Dictionary) -> int:
	if StringName(pal.get("prop", &"")) == &"":
		return 0
	if StringName(room.get("kind", &"")) == &"large":
		return rng.randi_range(1, 2)
	return rng.randi_range(0, 1)


## Ставит укрытия комнаты по слотам расстановки, затем случайными клетками до want.
static func _fill_room(
	built: Dictionary,
	room: Dictionary,
	rng: RandomNumberGenerator,
	layout_name: StringName,
	rot: int,
	pal: Dictionary,
	want: int,
	props: int,
	elite: bool,
	mouths: Dictionary,
	mask: Dictionary,
	blocked: Dictionary,
	covers: Array,
	keep: Dictionary,
) -> int:
	var slots: Array = _slots(layout_name, rot)
	var put := 0
	var props_left := props
	var roles: Array = (built.get("room_roles", { }) as Dictionary).get(int(room["id"]), [])
	var low_bias := roles.has(ROLE_FIRE)
	for slot: Dictionary in slots:
		if put >= want:
			break
		var cell := _uv_cell(room, float(slot["u"]), float(slot["v"]))
		if elite and center_cell(room, cell):
			continue
		if not _try_place(
			cell, mouths, mask, blocked, room, covers, pal, slot, low_bias, props_left > 0, keep
		):
			continue
		if bool(covers[covers.size() - 1].get("prop", false)):
			props_left -= 1
		put += 1
	for _n: int in 80:
		if put >= want:
			break
		var cell := Vector2i(
			int(room["x"]) + rng.randi() % maxi(1, int(room["w"])),
			int(room["z"]) + rng.randi() % maxi(1, int(room["h"])),
		)
		var slot := { "low": low_bias, "purpose": &"post", "prop": false }
		if elite and center_cell(room, cell):
			continue
		if not _try_place(cell, mouths, mask, blocked, room, covers, pal, slot, low_bias, false, keep):
			continue
		put += 1
	return put


## Пытается поставить одно низкое укрытие в коридор.
static func _fill_hall(
	hall: Dictionary,
	rng: RandomNumberGenerator,
	pal: Dictionary,
	mouths: Dictionary,
	mask: Dictionary,
	blocked: Dictionary,
	covers: Array,
	keep: Dictionary,
) -> int:
	var cells: Array = (hall.get("cells", { }) as Dictionary).keys()
	if cells.is_empty():
		return 0
	for _n: int in mini(8, cells.size()):
		var cell: Vector2i = cells[rng.randi() % cells.size()]
		if _try_place(
			cell, mouths, mask, blocked, { "id": -1, "x": 0, "z": 0, "w": 99, "h": 99 }, covers, pal,
			{ "low": true, "purpose": &"aisle", "prop": false }, true, false, keep
		):
			return 1
	return 0


## Ставит укрытие в клетку, если пол свободен, зазор есть и проходы остаются.
static func _try_place(
	cell: Vector2i,
	mouths: Dictionary,
	mask: Dictionary,
	blocked: Dictionary,
	room: Dictionary,
	covers: Array,
	pal: Dictionary,
	slot: Dictionary,
	low_bias: bool,
	allow_prop: bool,
	keep: Dictionary,
) -> bool:
	if not mask.has(cell) or blocked.has(cell) or mouths.has(cell):
		return false
	if not gap_ok(room, cell, blocked, keep):
		return false
	if _spans(room, blocked, cell):
		return false
	var trial := blocked.duplicate()
	trial[cell] = true
	if not aisle_ok(mask, trial, mouths):
		return false
	var kind := StringName(pal.get("high", &"box"))
	var prop_kind := StringName(pal.get("prop", &""))
	var is_prop := (
		allow_prop
		and bool(slot.get("prop", false))
		and (prop_kind == &"rack" or prop_kind == &"machine" or prop_kind == &"car")
	)
	if is_prop:
		kind = prop_kind
	elif bool(slot.get("low", false)) or low_bias:
		kind = StringName(pal.get("low", &"wood"))
	var row := {
		"x": cell.x,
		"z": cell.y,
		"kind": kind,
		"purpose": StringName(slot.get("purpose", &"post")),
		"prop": is_prop,
	}
	if is_prop:
		row["hp"] = Config.COVER_PROP_HP
		row["material_id"] = &"metal"
		row["ap_pierces"] = false
	blocked[cell] = kind
	covers.append(row)
	return true


## Новая клетка замыкает ряд укрытий от стены до стены внутри комнаты.
static func _spans(room: Dictionary, blocked: Dictionary, add: Vector2i) -> bool:
	var x0 := int(room["x"]) + 1
	var z0 := int(room["z"]) + 1
	var x1 := int(room["x"]) + int(room["w"]) - 1
	var z1 := int(room["z"]) + int(room["h"]) - 1
	if x1 <= x0 or z1 <= z0:
		return false
	var z := add.y
	var wall := true
	for x: int in range(x0, x1):
		var cell := Vector2i(x, z)
		if cell != add and not blocked.has(cell):
			wall = false
			break
	if wall:
		return true
	wall = true
	var x := add.x
	for zz: int in range(z0, z1):
		var cell2 := Vector2i(x, zz)
		if cell2 != add and not blocked.has(cell2):
			wall = false
			break
	return wall


## Обёртка center_cell для той же проверки центра.
static func _center_cell(room: Dictionary, cell: Vector2i) -> bool:
	return center_cell(room, cell)


## Клетка комнаты по долям u и v с отступом от края.
static func _uv_cell(room: Dictionary, u: float, v: float) -> Vector2i:
	var uw := maxi(1, int(room["w"]) - 3)
	var uh := maxi(1, int(room["h"]) - 3)
	return Vector2i(
		int(room["x"]) + 1 + int(round(clampf(u, 0.0, 1.0) * float(uw))),
		int(room["z"]) + 1 + int(round(clampf(v, 0.0, 1.0) * float(uh))),
	)


## Поворот долей u,v на четверть оборота.
static func _rot(u: float, v: float, rot: int) -> Vector2:
	match rot:
		1:
			return Vector2(1.0 - v, u)
		2:
			return Vector2(1.0 - u, 1.0 - v)
		3:
			return Vector2(v, 1.0 - u)
		_:
			return Vector2(u, v)


## Слоты выбранной расстановки после поворота.
static func _slots(layout_name: StringName, rot: int) -> Array:
	var raw: Array = []
	match layout_name:
		&"split":
			raw = [
				_s(0.12, 0.18, true, &"door", false),
				_s(0.88, 0.18, true, &"door", false),
				_s(0.12, 0.82, false, &"flank", true),
				_s(0.88, 0.82, false, &"flank", true),
				_s(0.20, 0.50, true, &"post", false),
				_s(0.80, 0.50, true, &"post", false),
				_s(0.35, 0.22, false, &"aisle", false),
				_s(0.65, 0.78, false, &"aisle", false),
				_s(0.08, 0.40, true, &"flank", false),
				_s(0.92, 0.60, true, &"flank", false),
			]
		&"corner":
			raw = [
				_s(0.08, 0.08, true, &"door", false),
				_s(0.92, 0.08, true, &"door", false),
				_s(0.08, 0.92, false, &"flank", true),
				_s(0.92, 0.92, false, &"flank", true),
				_s(0.22, 0.08, true, &"post", false),
				_s(0.78, 0.08, true, &"post", false),
				_s(0.08, 0.28, false, &"aisle", false),
				_s(0.92, 0.28, false, &"aisle", false),
				_s(0.30, 0.88, true, &"flank", false),
				_s(0.70, 0.88, true, &"flank", false),
			]
		&"cross":
			raw = [
				_s(0.50, 0.12, true, &"door", false),
				_s(0.50, 0.88, true, &"door", false),
				_s(0.12, 0.50, false, &"flank", true),
				_s(0.88, 0.50, false, &"flank", true),
				_s(0.28, 0.22, true, &"post", false),
				_s(0.72, 0.22, true, &"post", false),
				_s(0.28, 0.78, false, &"aisle", false),
				_s(0.72, 0.78, false, &"aisle", false),
				_s(0.18, 0.32, true, &"flank", false),
				_s(0.82, 0.68, true, &"flank", false),
			]
		&"flank":
			raw = [
				_s(0.10, 0.10, true, &"door", false),
				_s(0.90, 0.10, true, &"door", false),
				_s(0.10, 0.90, false, &"flank", true),
				_s(0.90, 0.90, false, &"flank", true),
				_s(0.08, 0.35, true, &"aisle", false),
				_s(0.92, 0.35, true, &"aisle", false),
				_s(0.08, 0.65, false, &"post", false),
				_s(0.92, 0.65, false, &"post", false),
				_s(0.22, 0.12, true, &"door", false),
				_s(0.78, 0.88, true, &"flank", false),
			]
		_:
			raw = [
				_s(0.18, 0.15, true, &"door", false),
				_s(0.82, 0.15, true, &"door", false),
				_s(0.18, 0.85, false, &"flank", true),
				_s(0.82, 0.85, false, &"flank", true),
				_s(0.18, 0.40, true, &"post", false),
				_s(0.82, 0.40, true, &"post", false),
				_s(0.18, 0.62, false, &"aisle", false),
				_s(0.82, 0.62, false, &"aisle", false),
				_s(0.35, 0.12, true, &"door", false),
				_s(0.65, 0.88, false, &"flank", false),
			]
	var out: Array = []
	for slot: Dictionary in raw:
		var p := _rot(float(slot["u"]), float(slot["v"]), rot)
		out.append(
			{
				"u": p.x,
				"v": p.y,
				"low": slot["low"],
				"purpose": slot["purpose"],
				"prop": slot["prop"],
			}
		)
	return out


## Одна запись слота: доли, низкое ли укрытие, назначение, крупный ли объект.
static func _s(u: float, v: float, low: bool, purpose: StringName, prop: bool) -> Dictionary:
	return { "u": u, "v": v, "low": low, "purpose": purpose, "prop": prop }


## Ставит бочки в углы комнаты, если палитра их разрешает.
static func _barrels(
	room: Dictionary,
	rng: RandomNumberGenerator,
	pal: Dictionary,
	mouths: Dictionary,
	mask: Dictionary,
	blocked: Dictionary,
	covers: Array,
	keep: Dictionary,
	elite: bool,
) -> void:
	if not bool(pal.get("barrel", false)):
		return
	var n := rng.randi_range(0, 2)
	var corners: Array[Vector2] = [Vector2(0.06, 0.06), Vector2(0.94, 0.06), Vector2(0.06, 0.94)]
	for i: int in n:
		var p: Vector2 = corners[i % corners.size()]
		var cell := _uv_cell(room, p.x, p.y)
		if not mask.has(cell) or blocked.has(cell) or mouths.has(cell):
			continue
		if elite and center_cell(room, cell):
			continue
		if not gap_ok(room, cell, blocked, keep):
			continue
		var trial := blocked.duplicate()
		trial[cell] = true
		if not aisle_ok(mask, trial, mouths):
			continue
		blocked[cell] = &"barrel"
		covers.append({ "x": cell.x, "z": cell.y, "kind": &"barrel", "purpose": &"flank" })


## Клетки, которые нельзя занимать: коридоры, двери, появление, рубильник.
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
	var sw: Variant = built.get("switch", { })
	if sw is Dictionary and not (sw as Dictionary).is_empty():
		out[Vector2i(int(sw.get("x", 0)), int(sw.get("z", 0)))] = true
	return out


## Назначает комнатам две роли. Отдых — не больше одной комнаты и не старт.
static func _roles(
	built: Dictionary,
	rng: RandomNumberGenerator,
	room_type: StringName,
	id: StringName,
) -> void:
	var rooms: Array = built.get("rooms", [])
	var out: Dictionary = { }
	var ordinary := room_type == &"combat" or room_type == &"elite"
	if not ordinary:
		built["room_roles"] = out
		return
	var hint: Array = Archetypes.role_hint(id)
	var rest_used := false
	var want_hz := bool(built.get("want_hazard", false))
	var hazard_room := -1
	if rooms.size() >= 2:
		var rolled := 1 + rng.randi() % maxi(1, rooms.size() - 1)
		if want_hz:
			hazard_room = rolled
	for room: Dictionary in rooms:
		var rid := int(room["id"])
		var a: StringName = hint[0] if hint.size() > 0 else ROLE_FIRE
		var b: StringName = hint[1] if hint.size() > 1 else ROLE_MELEE
		if a == ROLE_HAZARD:
			a = ROLE_FIRE
		if b == ROLE_HAZARD:
			b = ROLE_MELEE
		if rid == hazard_room:
			b = ROLE_HAZARD
			if a == b:
				a = ROLE_FIRE
		if a == ROLE_REST or b == ROLE_REST:
			var allow_rest := (not rest_used) and rooms.size() >= 4 and rid != int(built.get("start_room", 0))
			if not allow_rest:
				if a == ROLE_REST:
					a = ROLE_AMBUSH
				if b == ROLE_REST:
					b = ROLE_FIRE
			else:
				rest_used = true
		if a == b:
			b = ROLE_MELEE if a != ROLE_MELEE else ROLE_AMBUSH
		out[rid] = [a, b]
	built["room_roles"] = out


## В тупиковых комнатах с шансом STUB_REWARD_CHANCE кладёт награду в центр.
static func _stubs(built: Dictionary, rng: RandomNumberGenerator) -> void:
	var deg: Dictionary = { }
	for room: Dictionary in built.get("rooms", []):
		deg[int(room["id"])] = 0
	for hall: Dictionary in built.get("corridors", []):
		var a := int(hall.get("a", -1))
		var b := int(hall.get("b", -1))
		if deg.has(a):
			deg[a] = int(deg[a]) + 1
		if deg.has(b):
			deg[b] = int(deg[b]) + 1
	var loot: Array = []
	var kinds: Array[StringName] = [&"ammo", &"box", &"cache", &"kit"]
	for room: Dictionary in built.get("rooms", []):
		var rid := int(room["id"])
		if int(deg.get(rid, 0)) != 1:
			continue
		if rng.randf() >= Config.STUB_REWARD_CHANCE:
			continue
		var cell := Vector2i(int(room["x"]) + int(room["w"]) / 2, int(room["z"]) + int(room["h"]) / 2)
		var kind: StringName = kinds[rng.randi() % kinds.size()]
		loot.append({ "x": cell.x, "z": cell.y, "kind": kind, "room": rid })
	built["stub_loot"] = loot


## Убирает двери противника из комнат отдыха, если остаётся не меньше двух дверей.
static func _strip_rest(built: Dictionary) -> void:
	var roles: Dictionary = built.get("room_roles", { })
	var rest: Dictionary = { }
	for rid: Variant in roles.keys():
		if (roles[rid] as Array).has(ROLE_REST):
			rest[int(rid)] = true
	if rest.is_empty():
		return
	var zone_of: Dictionary = built.get("zone_of", { })
	var kept: Array = []
	for door: Dictionary in built.get("enemy_doors", []):
		var cell := Vector2i(int(door.get("x", 0)), int(door.get("z", 0)))
		var z := int(zone_of.get(cell, -1))
		if rest.has(z):
			continue
		kept.append(door)
	if kept.size() < 2:
		return
	built["enemy_doors"] = kept


## Подгоняет вид укрытия под биом и тип помещения.
static func _biome(covers: Array, biome: int, room_type: StringName) -> void:
	var elite := room_type == &"elite" or room_type == &"boss" or room_type == &"miniboss"
	var metal := 0
	for row: Dictionary in covers:
		if bool(row.get("prop", false)):
			continue
		var kind := StringName(row.get("kind", &"wood"))
		if kind == &"rack" or kind == &"machine" or kind == &"car":
			continue
		kind = Archetypes.fit_kind(kind, biome, room_type)
		row["kind"] = kind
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


## С шансом FOREIGN_WEIGHT помечает одно укрытие чужим элементом другого биома.
static func _foreign(built: Dictionary, rng: RandomNumberGenerator, covers: Array) -> void:
	if rng.randf() < Archetypes.FOREIGN_WEIGHT and not covers.is_empty():
		var foreign: Dictionary = Archetypes.pick_foreign(int(built.get("biome", 0)), rng)
		var slot: Dictionary = covers[rng.randi() % covers.size()]
		slot["foreign"] = true
		slot["foreign_from"] = foreign["from"]
		built["foreign"] = true
		built["foreign_from"] = foreign["from"]
		built["foreign_title"] = foreign["from_title"]
		built["foreign_at"] = Vector2i(int(slot.get("x", 0)), int(slot.get("z", 0)))
	else:
		built["foreign"] = false
