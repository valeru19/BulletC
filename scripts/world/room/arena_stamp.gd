## Клетки одной помещения: укрытия, двери, точки выхода врагов. Оркестратор штампа.
## Док: docs/IMPLEMENTED.md › Мир и состояния
extends RefCounted

const Config := preload("res://scripts/data/config.gd")
const Archetypes := preload("res://scripts/data/archetypes.gd")
const RoomShape := preload("res://scripts/world/room/room_shape.gd")
const RoomGraph := preload("res://scripts/world/room/room_graph.gd")
const RoomZones := preload("res://scripts/world/room/room_zones.gd")
const StampCover := preload("res://scripts/world/room/stamp_cover.gd")
const StampDoors := preload("res://scripts/world/room/stamp_doors.gd")
const StampHazards := preload("res://scripts/world/room/stamp_hazards.gd")
const StampValidate := preload("res://scripts/world/room/stamp_validate.gd")

const _TEMPLATES: Array = StampCover.TEMPLATES
const _KINDS: Array[StringName] = StampCover.KINDS

## План дверей текущего сбора. Клетки проёмов и спавна, пока штамп кладёт укрытия.
static var _plan: Dictionary = { }


## Собирает одну помещение: маска формы, укрытия, двери на контуре.
static func make_arena(
	rng: RandomNumberGenerator,
	biome: int,
	radius: int,
	exits: int,
	room_type: StringName = &"combat",
	map_rng: RandomNumberGenerator = null,
	want_hazard: int = -1,
) -> Dictionary:
	var map_stream: RandomNumberGenerator = map_rng if map_rng != null else rng
	var built := {
		"biome": biome,
		"radius": radius,
		"covers": [],
		"blocked": { },
		"player": { "x": 0, "z": 0 },
		"doors": [],
		"spawns": [],
		"reward": { "x": 0, "z": 0 },
		"names": PackedStringArray(["форма"]),
		"ok": false,
		"attempts": 1,
		"first_why": "",
		"room_type": room_type,
		"mask": { },
		"cores": { },
	}
	Archetypes.apply(built, biome, room_type, map_stream)
	_flag_hazard(built, rng, room_type, want_hazard)
	RoomGraph.apply(built, rng, room_type)
	RoomShape.snap_covers(built)
	var all_doors: Array = (built.get("player_doors", []) as Array) + (
		built.get("enemy_doors", []) as Array
	)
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
	if int(built.get("layout_ver", 0)) < 2:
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


static func _tag_doors(built: Dictionary, radius: int, exits: int) -> void:
	_plan = StampDoors.tag_doors(built, radius, exits, _plan)
	if (built.get("mask", { }) as Dictionary).is_empty():
		_strip_pads(built, radius)


static func _place_player(built: Dictionary, radius: int) -> void:
	_place_on_mask(built)
	var _r := radius


static func _place_on_mask(built: Dictionary) -> void:
	StampDoors.place_on_mask(built)


static func _shape_ok(built: Dictionary) -> bool:
	return StampValidate.shape_ok(built)


static func _plan_doors(rng: RandomNumberGenerator, radius: int, exits: int) -> Dictionary:
	return StampDoors.plan_doors(rng, radius, exits)


static func _offsets(radius: int) -> Array[int]:
	return StampDoors.offsets(radius)


static func _free_offset(
	rng: RandomNumberGenerator,
	wall: StringName,
	taken: Dictionary,
	radius: int,
) -> int:
	return StampDoors.free_offset(rng, wall, taken, radius)


static func _edge_cell(wall: StringName, offset: int, radius: int) -> Dictionary:
	return StampDoors.edge_cell(wall, offset, radius)


static func _nearest_open(mask: Dictionary, blocked: Dictionary, start: Vector2i) -> Dictionary:
	return StampDoors.nearest_open(mask, blocked, start)


static func _inward_cell(door: Dictionary, radius: int) -> Dictionary:
	return StampDoors.inward_cell(door, radius)


static func _spawn_across(door: Dictionary, radius: int) -> Dictionary:
	return StampDoors.spawn_across(door, radius)


static func _strip_pads(built: Dictionary, radius: int) -> void:
	StampCover.strip_pads(built, radius, _plan)


static func _overlay(built: Dictionary, biome: int, radius: int, exits: int) -> void:
	StampCover.overlay(built, biome, radius, exits, _plan)


static func _pick_template(rng: RandomNumberGenerator, biome: int) -> int:
	return StampCover.pick_template(rng, biome)


## Флаг «Опасной зоны» с карты или, без карты, от кода без лишнего броска rng.
static func _flag_hazard(
	built: Dictionary,
	rng: RandomNumberGenerator,
	room_type: StringName,
	want_hazard: int,
) -> void:
	var ordinary := room_type == &"combat" or room_type == &"elite"
	if not ordinary:
		built["want_hazard"] = false
		return
	if want_hazard >= 0:
		built["want_hazard"] = want_hazard != 0
		return
	var mix := int(rng.seed) ^ (int(built.get("biome", 0)) * 10007)
	built["want_hazard"] = (mix & 1) == 0


static func _spread(built: Dictionary, rng: RandomNumberGenerator) -> void:
	StampHazards.spread(built, rng, _plan)


static func _compose(rng: RandomNumberGenerator, biome: int, radius: int, exits: int) -> Dictionary:
	return StampCover.compose(rng, biome, radius, exits, _plan)


static func _fallback(biome: int, radius: int, exits: int) -> Dictionary:
	return StampCover.fallback(biome, radius, exits, _plan)


static func _stamp(
	blocked: Dictionary,
	cells: Array,
	turns: int,
	mirror: bool,
	origin: Vector2i,
	radius: int,
) -> void:
	StampCover.stamp(blocked, cells, turns, mirror, origin, radius, _plan)


static func _mirror(blocked: Dictionary, radius: int) -> void:
	StampCover.mirror(blocked, radius, _plan)


static func _put(blocked: Dictionary, x: int, z: int, radius: int, kind: StringName) -> void:
	StampCover.put(blocked, x, z, radius, kind, _plan)


static func _spawn_cell(x: int, z: int, radius: int) -> bool:
	return StampCover.spawn_cell(x, z, radius)


static func _accepts(
	blocked: Dictionary,
	biome: int,
	radius: int,
	exits: int,
	names: PackedStringArray,
) -> bool:
	return StampCover.accepts(blocked, biome, radius, exits, names, _plan)


static func _barrel(blocked: Dictionary, radius: int, rng: RandomNumberGenerator) -> bool:
	return StampCover.barrel(blocked, radius, rng, _plan)


static func _pack(
	blocked: Dictionary,
	biome: int,
	radius: int,
	exits: int,
	names: PackedStringArray,
) -> Dictionary:
	return StampCover.pack(blocked, biome, radius, exits, names)


static func _reserved(x: int, z: int, radius: int) -> bool:
	return StampCover.reserved(x, z, radius, _plan)


static func _near_player(x: int, z: int, radius: int) -> bool:
	return StampCover.near_player(x, z, radius, _plan)


static func _pad_cell(x: int, z: int, dx: int, dz: int, radius: int) -> bool:
	return StampCover.pad_cell(x, z, dx, dz, radius)


static func _rot(x: int, z: int, turns: int) -> Vector2i:
	return StampCover.rot(x, z, turns)


static func _valid(built: Dictionary, radius: int) -> bool:
	return StampValidate.valid(built, radius)


static func _pad_clear(blocked: Dictionary, x: int, z: int, radius: int) -> bool:
	return StampValidate.pad_clear(blocked, x, z, radius)


static func _flood(blocked: Dictionary, radius: int, sx: int, sz: int) -> Dictionary:
	return StampValidate.flood(blocked, radius, sx, sz)


static func _sees(blocked: Dictionary, x0: int, z0: int, x1: int, z1: int) -> bool:
	return StampValidate.sees(blocked, x0, z0, x1, z1)


static func _clusters(blocked: Dictionary) -> int:
	return StampValidate.clusters(blocked)


static func _symmetry(blocked: Dictionary) -> float:
	return StampValidate.symmetry(blocked)
