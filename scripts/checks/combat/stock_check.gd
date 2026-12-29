## Потолки запаса FMJ, AP, зажигательных и HE; ящик зачистки потолок не режет.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd и weapon.gd.
## Док: docs/BALANCE.md.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает weapon.gd (ствол в руках).
const WeaponScript := preload("res://scripts/combat/weapons/weapon.gd")


## Сверяет потолки STOCK_* и трубку дробовика, затем набор патронов сверх потолка и ящик зачистки.
func _process(_delta: float) -> bool:
	var bad := 0
	if Config.STOCK_FMJ_CAP != 400 or Config.STOCK_AP_CAP != 120:
		bad += _fail("потолки FMJ/AP не 400/120")
	if Config.STOCK_FIRE_CAP != 120 or Config.STOCK_HE_CAP != 40:
		bad += _fail("потолки огня/HE не 120/40")
	if Config.SHOTGUN_TUBE != 10:
		bad += _fail("трубка дробовика не 10")
	if not is_equal_approx(Config.SHOTGUN_FIRE_INTERVAL, 0.375):
		bad += _fail("интервал дробовика не 0,375")
	if not is_equal_approx(Config.SHOTGUN_SHELL_TIME, 0.45):
		bad += _fail("долгая гильза не 0,45")
	if not is_equal_approx(Config.SHOTGUN_FAST_SHELL_TIME, 0.35):
		bad += _fail("короткая гильза не 0,35")
	var weapon := Node.new()
	weapon.set_script(WeaponScript)
	root.add_child(weapon)
	weapon.set_physics_process(false)
	weapon.call(&"reset_slots")
	weapon.call(&"apply_start", &"rifle")
	weapon.call(&"add_gun_ammo", &"rifle", 1000)
	if int(weapon.call(&"slot_rounds", 1).y) > Config.STOCK_FMJ_CAP:
		bad += _fail("FMJ выше 400")
	weapon.call(&"add_special", &"rifle", &"ap", 500)
	if int(weapon.call(&"special_stock", &"rifle", &"ap")) != Config.STOCK_AP_CAP:
		bad += _fail("AP не обрезался до 120")
	weapon.call(&"add_special", &"rifle", &"fire", 500)
	if int(weapon.call(&"special_stock", &"rifle", &"fire")) != Config.STOCK_FIRE_CAP:
		bad += _fail("зажигательные не обрезались до 120")
	weapon.call(&"add_special", &"rifle", &"ap", 50, true)
	if int(weapon.call(&"special_stock", &"rifle", &"ap")) <= Config.STOCK_AP_CAP:
		bad += _fail("ящик зачистки обрезал AP потолком")
	print("STOCK bad=%d" % bad)
	if bad != 0:
		print("STOCK_EXIT 1")
		quit(1)
		return true
	print("STOCK_EXIT 0")
	quit(0)
	return true


## Печатает ошибку и возвращает 1.
func _fail(why: String) -> int:
	push_error(why)
	return 1
