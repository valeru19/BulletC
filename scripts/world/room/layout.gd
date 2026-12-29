## Вход для остальной игры: карта трёх объектов и сетка одной комнаты.
## Зовут flow и room_run.gd (вход в помещение). Сам расчёт — floor_map.gd и arena_stamp.gd.
## Док: docs/IMPLEMENTED.md
extends RefCounted

## Подключает floor_map.gd (карта слоёв объекта).
const FloorMap := preload("res://scripts/world/room/floor_map.gd")
## Подключает arena_stamp.gd (сборка сетки комнаты).
const ArenaStamp := preload("res://scripts/world/room/arena_stamp.gd")

## Тип помещения: обычная зачистка. Остальные константы — те же имена, что в floor_map.gd.
const ROOM_COMBAT: StringName = FloorMap.ROOM_COMBAT
## Тип помещения: усиленная зачистка.
const ROOM_ELITE: StringName = FloorMap.ROOM_ELITE
## Тип помещения: пункт снабжения.
const ROOM_SHOP: StringName = FloorMap.ROOM_SHOP
## Тип помещения: ящик снабжения.
const ROOM_CHEST: StringName = FloorMap.ROOM_CHEST
## Тип помещения: тайник.
const ROOM_CACHE: StringName = FloorMap.ROOM_CACHE
## Тип помещения: медпункт.
const ROOM_REST: StringName = FloorMap.ROOM_REST
## Тип помещения: командир группы.
const ROOM_MINIBOSS: StringName = FloorMap.ROOM_MINIBOSS
## Тип помещения: командир объекта.
const ROOM_BOSS: StringName = FloorMap.ROOM_BOSS


## Просит карту объектов у floor_map.gd (слои помещений до командира).
static func make_map(rng: RandomNumberGenerator) -> Dictionary:
	return FloorMap.make_map(rng)


## Проверяет, что карта доходит до босса.
static func map_reaches_boss(map: Dictionary) -> bool:
	return FloorMap.map_reaches_boss(map)


## В помещении этого типа есть бой.
static func fights(room_type: StringName) -> bool:
	return FloorMap.fights(room_type)


## Подпись помещения для двери и карты.
static func room_title(room_type: StringName, hidden: bool) -> String:
	return FloorMap.room_title(room_type, hidden)


## Просит сетку помещения у arena_stamp.gd (оркестр штампа). map_rng — поток карты для архетипа.
static func make_arena(
	rng: RandomNumberGenerator,
	biome: int,
	radius: int,
	exits: int,
	room_type: StringName = ROOM_COMBAT,
	map_rng: RandomNumberGenerator = null,
	want_hazard: int = -1,
) -> Dictionary:
	return ArenaStamp.make_arena(rng, biome, radius, exits, room_type, map_rng, want_hazard)
