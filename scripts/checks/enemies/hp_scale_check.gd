## Шкала здоровья рядовых: FLOOR_HP по объектам и HARD_HP на повышенной; попадания штурмовой.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd.
## Док: docs/ENEMIES.md.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")


## Сверяет FLOOR_HP, HARD_HP, SWARM_HP и число попаданий штурмовой по складу и двору.
func _init() -> void:
	var bad := 0
	if (
		Config.FLOOR_HP.size() != 3 or not is_equal_approx(float(Config.FLOOR_HP[0]), 1.0)
		or not is_equal_approx(float(Config.FLOOR_HP[1]), 1.1)
		or not is_equal_approx(float(Config.FLOOR_HP[2]), 1.25)
	):
		push_error("FLOOR_HP не 1.0 / 1.1 / 1.25")
		bad += 1
	if not is_equal_approx(Config.HARD_HP, 1.2):
		push_error("HARD_HP не 1.2")
		bad += 1
	if Config.SWARM_HP != 10:
		push_error("собаки не 10 HP")
		bad += 1
	var src := FileAccess.get_file_as_string("res://scripts/data/config.gd")
	if src.contains("1.35") and src.contains("HARD_HP"):
		var hard_line := src.substr(src.find("const HARD_HP"), 40)
		if hard_line.contains("1.35"):
			push_error("старый HARD_HP 1.35 остался")
			bad += 1
	var warehouse := _hp(0, false)
	var yard := _hp(2, false)
	var yard_hard := _hp(2, true)
	var hits_wh := _hits(warehouse, Config.AP_DAMAGE)
	var hits_y := _hits(yard, Config.AP_DAMAGE)
	var hits_yh := _hits(yard_hard, Config.AP_DAMAGE)
	print(
		"HP_SCALE warehouse=%d hits=%d yard=%d hits=%d yard_hard=%d hits=%d"
		% [warehouse, hits_wh, yard, hits_y, yard_hard, hits_yh]
	)
	if warehouse != Config.RUNNER_HP or hits_wh != 3:
		push_error("склад стандарт: ждали 30 HP и 3 попадания штурмовой")
		bad += 1
	if yard != 38 or hits_y != 4:
		push_error("двор стандарт: ждали 38 HP и 4 попадания, есть %d / %d" % [yard, hits_y])
		bad += 1
	if yard_hard != 45 or hits_yh != 5:
		push_error(
			"двор повышенная: ждали 45 HP и 5 попаданий, есть %d / %d" % [yard_hard, hits_yh]
		)
		bad += 1
	print("HP_SCALE bad=%d" % bad)
	if bad > 0:
		quit(1)
		return
	print("HP_SCALE_EXIT 0")
	quit(0)


## Здоровье боевика после FLOOR_HP объекта и HARD_HP при повышенной сложности.
func _hp(floor_index: int, hard: bool) -> int:
	var m := float(Config.FLOOR_HP[floor_index])
	if hard:
		m *= Config.HARD_HP
	return maxi(1, int(round(float(Config.RUNNER_HP) * m)))


## Сколько попаданий урона dmg нужно, чтобы снять hp.
func _hits(hp: int, dmg: int) -> int:
	return int(ceili(float(hp) / float(dmg)))
