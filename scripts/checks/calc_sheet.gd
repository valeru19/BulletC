## Бумажное время убийства по таблицам каталога против полос ориентира TTK.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd, catalog.gd, relics.gd, harm.gd.
## Док: docs/DESIGN_BIBLE.md › 5. Оружие › Ориентир TTK.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")
## Подключает relics.gd (карточки стволов).
const Relics := preload("res://scripts/data/relics.gd")
## Подключает harm.gd (расчёт урона).
const Harm := preload("res://scripts/combat/harm.gd")


## Печатает масштаб и строки TTK по видам; расхождение с полосой считает в CALC_DRIFT, выход всегда 0.
func _init() -> void:
	var bad := 0
	print(
		"CALC scale player=%d rifle=%d interval=%.2f hard_hp=%.2f"
		% [Config.PLAYER_MAX_HP, Config.AP_DAMAGE, Config.FIRE_INTERVAL, Config.HARD_HP]
	)
	bad += _row(&"swarm", &"smg", &"fmj", 0.20, 0.40)
	for kind: StringName in [&"runner", &"shooter", &"grenadier", &"charger"]:
		bad += _row(kind, &"rifle", &"fmj", 0.7, 1.2)
	for kind: StringName in [&"sapper", &"saboteur", &"medic", &"sniper", &"summoner"]:
		bad += _row(kind, &"rifle", &"fmj", 1.0, 1.8)
	bad += _row(&"heavy", &"machine_gun", &"fmj", 6.0, 8.0)
	bad += _row(&"heavy", &"machine_gun", &"ap", 2.5, 3.5)
	bad += _shield_face()
	bad += _shield_flank()
	bad += _row(&"elite", &"rifle", &"fmj", 8.0, 12.0)
	bad += _row(&"boss_0", &"rifle", &"fmj", 70.0, 120.0)
	bad += _row(&"boss_1", &"rifle", &"fmj", 70.0, 120.0)
	bad += _row(&"boss_2", &"rifle", &"fmj", 70.0, 120.0)
	bad += _row(&"mini_0", &"rifle", &"fmj", 25.0, 40.0)
	bad += _row(&"mini_1", &"rifle", &"fmj", 25.0, 40.0)
	bad += _row(&"mini_2", &"rifle", &"fmj", 25.0, 40.0)
	print(
		"CALC floors runner hp %d / %d / %d"
		% [_scaled(Config.RUNNER_HP, 0), _scaled(Config.RUNNER_HP, 1), _scaled(Config.RUNNER_HP, 2)]
	)
	print("CALC_DRIFT %d" % bad)
	print("CALC_EXIT 0")
	quit(0)


## Считает секунды убийства вида стволом и патроном; 1 если время вне полосы low–high.
func _row(kind: StringName, gun: StringName, ammo: StringName, low: float, high: float) -> int:
	var hp := int(Catalog.enemies()[kind]["hp"])
	var armor := _armor(kind)
	var per := _dealt(gun, ammo, armor)
	var interval := _interval(gun)
	var shots := int(ceil(float(hp) / float(maxi(1, per))))
	var seconds := float(maxi(0, shots - 1)) * interval
	var ok := 1 if seconds >= low and seconds <= high else 0
	print(
		"CALC TTK kind=%s gun=%s ammo=%s hp=%d per=%d hits=%d seconds=%.2f band=%.1f-%.1f ok=%d"
		% [kind, gun, ammo, hp, per, shots, seconds, low, high, ok]
	)
	return 0 if ok == 1 else 1


## Бумага щита в лицо: пул SHIELD_POOL плюс тело SHIELD_HP, полоса 5–7 с.
func _shield_face() -> int:
	var per := _dealt(&"rifle", &"fmj", 0.0)
	var shield_hits := int(ceil(float(Config.SHIELD_POOL) / float(per)))
	var body_hits := int(ceil(float(Config.SHIELD_HP) / float(per)))
	var shots := shield_hits + body_hits
	var seconds := float(maxi(0, shots - 1)) * Config.FIRE_INTERVAL
	var ok := 1 if seconds >= 5.0 and seconds <= 7.0 else 0
	print(
		(
			"CALC TTK kind=shield gun=rifle ammo=face hp=%d pool=%d "
			+ "hits=%d seconds=%.2f band=5.0-7.0 ok=%d"
		)
		% [Config.SHIELD_HP, Config.SHIELD_POOL, shots, seconds, ok]
	)
	return 0 if ok == 1 else 1


## Бумага щита сбоку: только SHIELD_HP, полоса 2–3 с.
func _shield_flank() -> int:
	var per := _dealt(&"rifle", &"fmj", 0.0)
	var shots := int(ceil(float(Config.SHIELD_HP) / float(per)))
	var seconds := float(maxi(0, shots - 1)) * Config.FIRE_INTERVAL
	var ok := 1 if seconds >= 2.0 and seconds <= 3.0 else 0
	print(
		(
			"CALC TTK kind=shield gun=rifle ammo=flank hp=%d per=%d "
			+ "hits=%d seconds=%.2f band=2.0-3.0 ok=%d"
		)
		% [Config.SHIELD_HP, per, shots, seconds, ok]
	)
	return 0 if ok == 1 else 1


## Урон одного попадания: карточка ствола, AP_DAMAGE_FACTOR для ap, затем Harm.resist.
func _dealt(gun: StringName, ammo: StringName, armor: float) -> int:
	var base := Config.AP_DAMAGE
	if gun != &"rifle":
		base = int(Relics.gun(gun).get("damage", 1))
	if ammo == &"ap":
		base = int(
			Relics.gun(gun).get("ap_damage", int(round(float(base) * Config.AP_DAMAGE_FACTOR)))
		)
	return maxi(1, int(round(float(base) * Harm.resist(armor, ammo))))


## Интервал выстрела: FIRE_INTERVAL у штурмовой, иначе interval (пауза) карточки.
func _interval(gun: StringName) -> float:
	if gun == &"rifle":
		return Config.FIRE_INTERVAL
	return float(Relics.gun(gun).get("interval", 1.0))


## Броня вида: HEAVY_ARMOR, ELITE_ARMOR или 0.
func _armor(kind: StringName) -> float:
	if kind == &"heavy":
		return Config.HEAVY_ARMOR
	if kind == &"elite":
		return Config.ELITE_ARMOR
	return 0.0


## Здоровье после FLOOR_HP объекта, не меньше 1.
func _scaled(hp: int, floor_index: int) -> int:
	return maxi(1, int(round(float(hp) * Config.FLOOR_HP[floor_index])))
