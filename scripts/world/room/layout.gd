## Вход для остальной игры: make_map (карта трёх объектов) и make_arena (сетка одной комнаты).
## Сам расчёт — floor_map.gd и arena_stamp.gd. Не меш и не узел сцены.
## Док: docs/IMPLEMENTED.md › Мир и состояния
extends RefCounted

const FloorMap := preload("res://scripts/world/room/floor_map.gd")
const ArenaStamp := preload("res://scripts/world/room/arena_stamp.gd")

const ROOM_COMBAT: StringName = FloorMap.ROOM_COMBAT
const ROOM_ELITE: StringName = FloorMap.ROOM_ELITE
const ROOM_SHOP: StringName = FloorMap.ROOM_SHOP
const ROOM_CHEST: StringName = FloorMap.ROOM_CHEST
const ROOM_CACHE: StringName = FloorMap.ROOM_CACHE
const ROOM_REST: StringName = FloorMap.ROOM_REST
const ROOM_MINIBOSS: StringName = FloorMap.ROOM_MINIBOSS
const ROOM_BOSS: StringName = FloorMap.ROOM_BOSS


## Просит карту объектов у floor_map.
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


## Просит сетку помещения у arena_stamp. map_rng — поток карты для архетипа.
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
