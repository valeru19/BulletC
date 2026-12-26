## Первитин: +20% на объект, затем 2 мин −20% от базы. Проверка, в игру не входит.
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const LoadoutScript := preload("res://scripts/runtime/loadout.gd")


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
	if bool(board.call(&"take_stim")):
		bad += _fail("вторая доза на том же объекте")
	board.call(&"stim_leave_floor")
	if not is_equal_approx(float(board.call(&"stim_speed")), 0.8):
		bad += _fail("отход не −20% от базы")
	if absf(float(board.get(&"stim_crash")) - Config.STIM_CRASH_TIME) > 0.01:
		bad += _fail("отход не 2 минуты")
	print("STIM bad=%d" % bad)
	if bad != 0:
		print("STIM_EXIT 1")
		quit(1)
		return true
	print("STIM_EXIT 0")
	quit(0)
	return true


func _fail(why: String) -> int:
	push_error(why)
	return 1
