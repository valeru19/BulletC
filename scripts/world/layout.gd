## Вход в карту этажа и в сетку комнаты. Сами шаги лежат в floor_map.gd и arena_stamp.gd.
## Док: docs/IMPLEMENTED.md › Мир и состояния
extends RefCounted

const FloorMap := preload("res://scripts/world/floor_map.gd")
const ArenaStamp := preload("res://scripts/world/arena_stamp.gd")

const ROOM_COMBAT: StringName = FloorMap.ROOM_COMBAT
const ROOM_ELITE: StringName = FloorMap.ROOM_ELITE
const ROOM_SHOP: StringName = FloorMap.ROOM_SHOP
const ROOM_CHEST: StringName = FloorMap.ROOM_CHEST
const ROOM_ALTAR: StringName = FloorMap.ROOM_ALTAR
const ROOM_EVENT: StringName = FloorMap.ROOM_EVENT
const ROOM_REST: StringName = FloorMap.ROOM_REST
const ROOM_MINIBOSS: StringName = FloorMap.ROOM_MINIBOSS
const ROOM_BOSS: StringName = FloorMap.ROOM_BOSS


## Просит карту этажей у floor_map.
static func make_map(rng: RandomNumberGenerator) -> Dictionary:
	return FloorMap.make_map(rng)


## Проверяет, что карта доходит до босса.
static func map_reaches_boss(map: Dictionary) -> bool:
	return FloorMap.map_reaches_boss(map)


## В комнате этого типа есть бой.
static func fights(room_type: StringName) -> bool:
	return FloorMap.fights(room_type)


## Подпись комнаты для двери и карты.
static func room_title(room_type: StringName, hidden: bool) -> String:
	return FloorMap.room_title(room_type, hidden)


## Переписывает концы этажей под бесконечный режим.
static func open_endless(map: Dictionary) -> void:
	FloorMap.open_endless(map)


## Добавляет этаж бесконечного режима.
static func grow(map: Dictionary, rng: RandomNumberGenerator, floor_index: int) -> void:
	FloorMap.grow(map, rng, floor_index)


## Просит сетку комнаты у arena_stamp.
static func make_arena(rng: RandomNumberGenerator, biome: int, radius: int, exits: int) -> Dictionary:
	return ArenaStamp.make_arena(rng, biome, radius, exits)
