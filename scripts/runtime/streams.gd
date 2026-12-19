## Шесть потоков случайных чисел одного сида: карта, арена, враги, лут, событие, косметика.
## Док: docs/IMPLEMENTED.md › Мир и состояния
extends RefCounted

## Шесть независимых потоков от одного показанного сида.
## Чтение карты не сдвигает врагов. Ноль сюда не приходит: его заменяет resolve.

var map := RandomNumberGenerator.new()
var arena := RandomNumberGenerator.new()
var enemy := RandomNumberGenerator.new()
var loot := RandomNumberGenerator.new()
var event := RandomNumberGenerator.new()
var cosmetic := RandomNumberGenerator.new()


## Шесть генераторов от одного сида: карта, арены, враги, лут, события, косметика.
func open(seed_value: int) -> void:
	map.seed = seed_value
	arena.seed = seed_value ^ 0x9E3779B9
	enemy.seed = seed_value ^ 0x85EBCA6B
	loot.seed = seed_value ^ 0xC2B2AE35
	event.seed = seed_value ^ 0x27D4EB2F
	cosmetic.seed = seed_value ^ 0x165667B1


## Ноль заменяет случайным ненулевым сидом.
static func resolve(requested: int) -> int:
	if requested > 0:
		return requested
	var roll := RandomNumberGenerator.new()
	roll.seed = int(Time.get_unix_time_from_system() * 1000.0) ^ randi()
	return int(roll.randi() % 2147483646) + 1


## Сид дня по UTC.
static func daily_seed() -> int:
	var day := int(Time.get_unix_time_from_system()) / 86400
	var roll := RandomNumberGenerator.new()
	roll.seed = day + 17
	return int(roll.randi() % 2147483646) + 1
