## Штамп одной комнаты: маска, укрытия, двери, опасности.
## Зовут layout.gd (вход для кода). extends RefCounted. Граф комнат — room_graph.gd.
## Док: docs/IMPLEMENTED.md
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает archetypes.gd (планы помещений).
const Archetypes := preload("res://scripts/data/archetypes.gd")
## Подключает room_shape.gd.
const RoomShape := preload("res://scripts/world/room/room_shape.gd")
## Подключает room_graph.gd.
const RoomGraph := preload("res://scripts/world/room/room_graph.gd")
## Подключает room_zones.gd.
const RoomZones := preload("res://scripts/world/room/room_zones.gd")
## Подключает stamp_cover.gd.
const StampCover := preload("res://scripts/world/room/stamp_cover.gd")
## Подключает stamp_doors.gd.
const StampDoors := preload("res://scripts/world/room/stamp_doors.gd")
## Подключает stamp_hazards.gd.
const StampHazards := preload("res://scripts/world/room/stamp_hazards.gd")
## Подключает stamp_validate.gd.
const StampValidate := preload("res://scripts/world/room/stamp_validate.gd")

## Шаблоны укрытий квадрата, те же что в stamp_cover.gd.
const _TEMPLATES: Array = StampCover.TEMPLATES
## Виды укрытий квадрата, те же что в stamp_cover.gd.
const _KINDS: Array[StringName] = StampCover.KINDS

## План дверей текущего сбора. Клетки проёмов и появления, пока штамп кладёт укрытия.
static var _plan: Dictionary = { }


## Собирает одну комнату: архетип, граф, зоны, двери, опасности, приёмка маски.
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


## Пишет двери квадрата через stamp_doors.gd (двери контура). Пустая маска — снимает укрытия с порогов.
static func _tag_doors(built: Dictionary, radius: int, exits: int) -> void:
	_plan = StampDoors.tag_doors(built, radius, exits, _plan)
	if (built.get("mask", { }) as Dictionary).is_empty():
		_strip_pads(built, radius)


## Ставит игрока на маску. Радиус в теле не используется.
static func _place_player(built: Dictionary, radius: int) -> void:
	_place_on_mask(built)
	var _r := radius


## Ставит игрока и награду на клетки пола через stamp_doors.gd.
static func _place_on_mask(built: Dictionary) -> void:
	StampDoors.place_on_mask(built)


## Приёмка маски, укрытий и дверей через stamp_validate.gd.
static func _shape_ok(built: Dictionary) -> bool:
	return StampValidate.shape_ok(built)


## Случайные двери квадрата через stamp_doors.gd.
static func _plan_doors(rng: RandomNumberGenerator, radius: int, exits: int) -> Dictionary:
	return StampDoors.plan_doors(rng, radius, exits)


## Допустимые сдвиги двери вдоль стороны квадрата.
static func _offsets(radius: int) -> Array[int]:
	return StampDoors.offsets(radius)


## Сдвиг двери, свободный на этой стене.
static func _free_offset(
	rng: RandomNumberGenerator,
	wall: StringName,
	taken: Dictionary,
	radius: int,
) -> int:
	return StampDoors.free_offset(rng, wall, taken, radius)


## Клетка двери на стороне квадрата.
static func _edge_cell(wall: StringName, offset: int, radius: int) -> Dictionary:
	return StampDoors.edge_cell(wall, offset, radius)


## Ближайшая свободная клетка пола от старта.
static func _nearest_open(mask: Dictionary, blocked: Dictionary, start: Vector2i) -> Dictionary:
	return StampDoors.nearest_open(mask, blocked, start)


## Клетка сразу внутри от двери.
static func _inward_cell(door: Dictionary, radius: int) -> Dictionary:
	return StampDoors.inward_cell(door, radius)


## Точка игрока напротив первой двери квадрата.
static func _spawn_across(door: Dictionary, radius: int) -> Dictionary:
	return StampDoors.spawn_across(door, radius)


## Снимает укрытия с порогов дверей квадрата.
static func _strip_pads(built: Dictionary, radius: int) -> void:
	StampCover.strip_pads(built, radius, _plan)


## Добавляет клетки архетипа к укрытиям квадрата.
static func _overlay(built: Dictionary, biome: int, radius: int, exits: int) -> void:
	StampCover.overlay(built, biome, radius, exits, _plan)


## Номер шаблона укрытий для объекта.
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


## Кладёт особые опасности через stamp_hazards.gd.
static func _spread(built: Dictionary, rng: RandomNumberGenerator) -> void:
	StampHazards.spread(built, rng, _plan)


## Собирает укрытия квадрата шаблонами stamp_cover.gd.
static func _compose(rng: RandomNumberGenerator, biome: int, radius: int, exits: int) -> Dictionary:
	return StampCover.compose(rng, biome, radius, exits, _plan)


## Запасной набор укрытий квадрата.
static func _fallback(biome: int, radius: int, exits: int) -> Dictionary:
	return StampCover.fallback(biome, radius, exits, _plan)


## Кладёт клетки шаблона укрытий.
static func _stamp(
	blocked: Dictionary,
	cells: Array,
	turns: int,
	mirror: bool,
	origin: Vector2i,
	radius: int,
) -> void:
	StampCover.stamp(blocked, cells, turns, mirror, origin, radius, _plan)


## Зеркалит укрытия квадрата по оси X.
static func _mirror(blocked: Dictionary, radius: int) -> void:
	StampCover.mirror(blocked, radius, _plan)


## Кладёт одно укрытие на клетку квадрата.
static func _put(blocked: Dictionary, x: int, z: int, radius: int, kind: StringName) -> void:
	StampCover.put(blocked, x, z, radius, kind, _plan)


## Клетка точки появления квадрата.
static func _spawn_cell(x: int, z: int, radius: int) -> bool:
	return StampCover.spawn_cell(x, z, radius)


## Набор укрытий проходит приёмку квадрата.
static func _accepts(
	blocked: Dictionary,
	biome: int,
	radius: int,
	exits: int,
	names: PackedStringArray,
) -> bool:
	return StampCover.accepts(blocked, biome, radius, exits, names, _plan)


## Ставит одну бочку рядом с укрытием.
static func _barrel(blocked: Dictionary, radius: int, rng: RandomNumberGenerator) -> bool:
	return StampCover.barrel(blocked, radius, rng, _plan)


## Собирает словарь штампа квадрата.
static func _pack(
	blocked: Dictionary,
	biome: int,
	radius: int,
	exits: int,
	names: PackedStringArray,
) -> Dictionary:
	return StampCover.pack(blocked, biome, radius, exits, names)


## Клетка занята игроком, дверью или проходом.
static func _reserved(x: int, z: int, radius: int) -> bool:
	return StampCover.reserved(x, z, radius, _plan)


## Клетка рядом с точкой игрока.
static func _near_player(x: int, z: int, radius: int) -> bool:
	return StampCover.near_player(x, z, radius, _plan)


## Клетка у порога двери.
static func _pad_cell(x: int, z: int, dx: int, dz: int, radius: int) -> bool:
	return StampCover.pad_cell(x, z, dx, dz, radius)


## Поворот клетки шаблона.
static func _rot(x: int, z: int, turns: int) -> Vector2i:
	return StampCover.rot(x, z, turns)


## Приёмка квадратной арены.
static func _valid(built: Dictionary, radius: int) -> bool:
	return StampValidate.valid(built, radius)


## Порог двери свободен от укрытий.
static func _pad_clear(blocked: Dictionary, x: int, z: int, radius: int) -> bool:
	return StampValidate.pad_clear(blocked, x, z, radius)


## Клетки квадрата, достижимые от старта.
static func _flood(blocked: Dictionary, radius: int, sx: int, sz: int) -> Dictionary:
	return StampValidate.flood(blocked, radius, sx, sz)


## Прямая между клетками не закрыта укрытием.
static func _sees(blocked: Dictionary, x0: int, z0: int, x1: int, z1: int) -> bool:
	return StampValidate.sees(blocked, x0, z0, x1, z1)


## Число групп соседних укрытий.
static func _clusters(blocked: Dictionary) -> int:
	return StampValidate.clusters(blocked)


## Доля укрытий с зеркальной парой.
static func _symmetry(blocked: Dictionary) -> float:
	return StampValidate.symmetry(blocked)
