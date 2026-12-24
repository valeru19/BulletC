## Применение аптечки по H: 0,5 с нельзя стрелять, перезаряжать и уклоняться.
## Не узел: герой зовёт tick из своего кадра. Расход и +HP в конце. Урон не сбрасывает.
## Док: docs/IMPLEMENTED.md › Прокачка
extends RefCounted

const Config := preload("res://scripts/data/config.gd")

var left: float = 0.0


## Идёт применение.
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
