## Шесть независимых генераторов от кода операции: карта, арена, враги, добыча, события, косметика.
## Чтение карты не сдвигает врагов. flow.gd открывает потоки при старте операции.
## Док: docs/IMPLEMENTED.md › Мир и состояния
extends RefCounted

## Генератор карты объектов и помещений.
var map := RandomNumberGenerator.new()
## Генератор раскладки арены.
var arena := RandomNumberGenerator.new()
## Генератор состава противника.
var enemy := RandomNumberGenerator.new()
## Генератор добычи и ящиков.
var loot := RandomNumberGenerator.new()
## Генератор событий помещения.
var event := RandomNumberGenerator.new()
## Генератор косметики, не влияющей на бой.
var cosmetic := RandomNumberGenerator.new()


## Шесть генераторов от одного зерна: карта, арены, враги, добыча, события, косметика.
func open(seed_value: int) -> void:
	map.seed = seed_value
	arena.seed = seed_value ^ 0x9E3779B9
	enemy.seed = seed_value ^ 0x85EBCA6B
	loot.seed = seed_value ^ 0xC2B2AE35
	event.seed = seed_value ^ 0x27D4EB2F
	cosmetic.seed = seed_value ^ 0x165667B1


## Ноль заменяет случайным ненулевым зерном.
static func resolve(requested: int) -> int:
	if requested > 0:
		return requested
	var roll := RandomNumberGenerator.new()
	roll.seed = int(Time.get_unix_time_from_system() * 1000.0) ^ randi()
	return int(roll.randi() % 2147483646) + 1
