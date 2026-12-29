## Применение аптечки героя: на время нельзя стрелять, перезаряжать и уклоняться.
## Не узел. player.gd (герой) зовёт begin и tick из своего кадра. Расход аптечки и лечение — в конце таймера. Урон таймер не сбрасывает.
## Док: docs/IMPLEMENTED.md
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")

## Секунды до конца применения. Ноль — аптечку сейчас не применяют.
var left: float = 0.0


## Идёт применение аптечки: ствол и рывок героя смотрят сюда.
func busy() -> bool:
	return left > 0.0


## Старт, если есть аптечка и здоровье не полное.
func begin(player: Node, board: Node) -> bool:
	if busy():
		return false
	if player == null or board == null:
		return false
	if int(player.get(&"hp")) >= int(player.call(&"max_hp")):
		return false
	if int(board.get(&"kits")) <= 0:
		return false
	left = Config.KIT_USE_TIME
	return true


## Шаг таймера. В конце снимает аптечку и лечит.
func tick(player: Node, board: Node, delta: float) -> void:
	if left <= 0.0:
		return
	left = maxf(0.0, left - delta)
	if left > 0.0:
		return
	if board == null or player == null:
		return
	if not bool(board.call(&"spend_kit")):
		return
	player.call(&"heal", Config.KIT_HEAL)
