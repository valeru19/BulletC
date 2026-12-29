## Первитин: ускорение на объект, отход после ухода, новая доза, запрет в Осаде.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd и loadout.gd.
## Док: docs/BALANCE.md.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает loadout.gd.
const LoadoutScript := preload("res://scripts/runtime/loadout.gd")


## Берёт дозу, сверяет множители, отход, повторную дозу, сейв и запрет в Осаде.
func _process(_delta: float) -> bool:
	var bad := 0
	var board := Node.new()
	board.set_script(LoadoutScript)
	root.add_child(board)
	if not is_equal_approx(float(board.call(&"stim_speed")), 1.0):
		bad += _fail("без дозы множитель не 1")
	if not bool(board.call(&"take_stim")):
		bad += _fail("первитин не взялся")
	if not is_equal_approx(float(board.call(&"stim_speed")), 1.2):
		bad += _fail("на объекте не +20%")
	if not is_equal_approx(float(board.call(&"stim_reload")), 1.0 / 1.2):
		bad += _fail("перезарядка на дозе не быстрее")
	var span := float(board.call(&"dodge_span"))
	if absf(span - Config.DODGE_COOLDOWN / 1.2) > 0.01:
		bad += _fail("стамины рывка на дозе не короче")
	if String(board.call(&"stim_label")) != "Первитин":
		bad += _fail("подпись HUD не Первитин")
	if bool(board.call(&"take_stim")):
		bad += _fail("вторая доза на том же объекте")
	board.call(&"stim_leave_floor")
	if not is_equal_approx(float(board.call(&"stim_speed")), 0.8):
		bad += _fail("отход не −20% от базы")
	if absf(float(board.get(&"stim_crash")) - Config.STIM_CRASH_TIME) > 0.01:
		bad += _fail("отход не 2 минуты")
	if not String(board.call(&"stim_label")).begins_with("Отход"):
		bad += _fail("подпись HUD не Отход")
	if not bool(board.call(&"take_stim")):
		bad += _fail("новая доза не сняла отход")
	if float(board.get(&"stim_crash")) > 0.0:
		bad += _fail("отход остался после новой дозы")
	if not is_equal_approx(float(board.call(&"stim_speed")), 1.2):
		bad += _fail("после новой дозы не +20%")
	var packed: Dictionary = board.call(&"export_state")
	if int(packed.get("stim_floor", -2)) < 0:
		bad += _fail("сейв не пишет объект первитина")
	bad += _siege_ban()
	print("STIM bad=%d" % bad)
	if bad != 0:
		print("STIM_EXIT 1")
		quit(1)
		return true
	print("STIM_EXIT 0")
	quit(0)
	return true


## При активной осаде take_stim не срабатывает.
func _siege_ban() -> int:
	var siege := Node.new()
	siege.set_script(DummySiege)
	siege.add_to_group(&"siege")
	root.add_child(siege)
	var board := Node.new()
	board.set_script(LoadoutScript)
	root.add_child(board)
	if bool(board.call(&"take_stim")):
		return _fail("первитин взялся в Осаде")
	return 0


## Печатает ошибку и возвращает 1.
func _fail(why: String) -> int:
	push_error(why)
	return 1


## Заглушка осады: active всегда истина.
class DummySiege extends Node:
	## Осада считается включённой.
	func active() -> bool:
		return true
