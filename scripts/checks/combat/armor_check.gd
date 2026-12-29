## Броня, пластины, порядок головы, потолок удара командира и тик горения.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd, harm.gd, enemy_profile.gd, bullet.gd, boss.gd.
## Док: docs/BALANCE.md.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает harm.gd (расчёт урона).
const Harm := preload("res://scripts/combat/harm.gd")
## Подключает enemy_profile.gd.
const Profile := preload("res://scripts/actors/enemies/roles/enemy_profile.gd")
## Подключает bullet.gd.
const BulletScript := preload("res://scripts/combat/bullet.gd")
## Подключает boss.gd.
const Boss := preload("res://scripts/actors/boss.gd")


## Гоняет формулу, пластины, голову, командиров и один тик горения.
func _process(_delta: float) -> bool:
	var bad := 0
	bad += _formula()
	bad += _plates()
	bad += _head_order()
	bad += _boss_kind()
	bad += _burn_once()
	print("ARMOR bad=%d" % bad)
	if bad > 0:
		push_error("броня разошлась с формулой")
		quit(1)
		return true
	print("ARMOR_EXIT 0")
	quit(0)
	return true


## Harm.resist для fmj, ap и burn; falloff в упор и на дальней точке; PLATE_FMJ.
func _formula() -> int:
	if not is_equal_approx(Harm.resist(0.6, &"fmj"), 0.4):
		push_error("FMJ не режет 60%% брони до 0.4")
		return 1
	if not is_equal_approx(Harm.resist(0.6, &"ap"), 1.0 - 0.6 * 0.3):
		push_error("AP не игнорирует 70%% брони")
		return 1
	if not is_equal_approx(Harm.resist(0.6, &"burn"), 1.0 - 0.6 * 0.5):
		push_error("горение не игнорирует половину брони")
		return 1
	if not is_equal_approx(Harm.falloff(0.0, 8.0, 22.0, 0.5), 1.0):
		push_error("в упор падение не 1")
		return 1
	if not is_equal_approx(Harm.falloff(22.0, 8.0, 22.0, 0.5), 0.5):
		push_error("на дальней точке падение не минимум")
		return 1
	if not is_equal_approx(Harm.plate_factor(&"fmj"), Config.PLATE_FMJ):
		push_error("множитель пластины")
		return 1
	return 0


## Живая пластина груди не пускает урон в здоровье; открытая зона даёт OPEN_ZONE.
func _plates() -> int:
	var body := CharacterBody3D.new()
	body.set_script(Profile)
	body.set(&"behavior", &"heavy")
	body.set(&"kind", &"heavy")
	body.set(&"hp", Config.HEAVY_HP)
	root.add_child(body)
	body.look_at(body.global_position + Vector3(0.0, 0.0, 4.0), Vector3.UP)
	var facing := -body.global_transform.basis.z
	Harm.strike(body, 20, -facing, &"fmj")
	if int(body.get(&"hp")) != Config.HEAVY_HP:
		push_error("живая пластина пропустила урон в тело")
		return 1
	body.set(&"plate_front", 0)
	body.set(&"front_open", true)
	var before := int(body.get(&"hp"))
	Harm.strike(body, 20, -facing, &"fmj")
	var open := int(round(20.0 * Harm.resist(Config.HEAVY_ARMOR, &"fmj") * Config.OPEN_ZONE))
	if before - int(body.get(&"hp")) != open:
		push_error(
			"открытая зона не дала x1.5, снято %d ждали %d" % [before - int(body.get(&"hp")), open]
		)
		return 1
	return 0


## Попадание в голову считается после брони, затем множитель головы.
func _head_order() -> int:
	var body := CharacterBody3D.new()
	body.set_script(Profile)
	body.set(&"behavior", &"runner")
	body.set(&"kind", &"runner")
	body.set(&"hp", 200)
	body.set(&"armor", 0.6)
	body.set(&"plate_front", 0)
	body.set(&"plate_side", 0)
	root.add_child(body)
	Harm.strike(body, 21, Vector3.FORWARD, &"fmj", true)
	var lost := 200 - int(body.get(&"hp"))
	var expect := maxi(
		1,
		int(round(float(maxi(1, int(round(21.0 * Harm.resist(0.6, &"fmj"))))) * 1.5)),
	)
	body.free()
	if lost != expect:
		push_error("голова не после брони: снято %d ждали %d" % [lost, expect])
		return 1
	return 0


## Прогоняет _one_real для boss_0 и mini_0.
func _boss_kind() -> int:
	if _one_real(&"boss_0", Config.BOSS_HP) != 0:
		return 1
	if _one_real(&"mini_0", Config.MINI_HP) != 0:
		return 1
	return 0


## Живой командир: AP до hurt, пластина, потолки BOSS_HIT_CAP и BOSS_HIT_CAP_WEAK.
func _one_real(kind: StringName, hp: int) -> int:
	var body := CharacterBody3D.new()
	body.set_script(Boss)
	body.set(&"kind", kind)
	body.set(&"hp", hp)
	body.set(&"phases", 2 if String(kind).begins_with("mini") else 3)
	root.add_child(body)
	body.set_physics_process(false)
	body.global_position = Vector3(0.0, 0.0, 0.0)
	if body.global_position.distance_to(Vector3(0.0, 0.0, 4.0)) > 0.01:
		body.look_at(body.global_position + Vector3(0.0, 0.0, 4.0), Vector3.UP)
	body.set(&"hp", hp)
	body.set(&"_max_hp", hp)
	body.set(&"plate_front", Config.BOSS_PLATE)
	body.set(&"plate_side", 0)
	var facing := -body.global_transform.basis.z
	var bullet := CharacterBody3D.new()
	bullet.set_script(BulletScript)
	root.add_child(bullet)
	bullet.set(&"from_player", true)
	bullet.set(&"_gun", &"rifle")
	bullet.set(&"damage", 20)
	bullet.set(&"is_ap", true)
	bullet.set(&"direction", -facing)
	bullet.set_meta(&"round_kind", "a")
	bullet.set_meta(&"born", body.global_position + Vector3(0.0, 0.0, 15.0))
	bullet.global_position = body.global_position + Vector3(0.0, Config.ENEMY_HEIGHT * 0.35, 0.0)
	bullet.call(&"_damage_once", body)
	bullet.free()
	if String(body.get(&"last_hit_kind")) != "ap":
		body.free()
		push_error("%s пуля не довела AP до hurt" % kind)
		return 1
	if int(body.get(&"hp")) != hp:
		body.free()
		push_error("%s пластина пропустила AP в тело" % kind)
		return 1
	body.call(&"take_damage", 1, &"ap")
	if String(body.get(&"last_hit_kind")) != "ap":
		body.free()
		push_error("%s take_damage подменил AP на fmj" % kind)
		return 1
	body.call(&"hurt", 999999, &"fmj", -facing)
	var cap4 := int(floor(float(hp) * Config.BOSS_HIT_CAP))
	if hp - int(body.get(&"hp")) > cap4:
		body.free()
		push_error("%s потолок 4%% не держится" % kind)
		return 1
	body.set(&"plate_front", 0)
	body.set(&"plate_side", 0)
	body.set(&"hp", hp)
	body.set(&"_max_hp", hp)
	body.call(&"hurt", 999999, &"fmj", -facing)
	var cap8 := int(floor(float(hp) * Config.BOSS_HIT_CAP_WEAK))
	if hp - int(body.get(&"hp")) > cap8 or int(body.get(&"hp")) <= 0:
		body.free()
		push_error("%s потолок 8%% или гибель с полного HP" % kind)
		return 1
	body.free()
	return 0


## Один тик горения снимает BURN_DPS с учётом брони burn.
func _burn_once() -> int:
	var body := CharacterBody3D.new()
	body.set_script(Profile)
	body.set(&"behavior", &"runner")
	body.set(&"kind", &"runner")
	body.set(&"hp", 200)
	body.set(&"armor", 0.6)
	root.add_child(body)
	Harm.ignite(body)
	Harm.burn_tick(body, 1.0)
	var tick := maxi(1, int(round(float(Config.BURN_DPS) * Harm.resist(0.6, &"burn"))))
	var lost := 200 - int(body.get(&"hp"))
	body.free()
	if lost != tick:
		push_error("горение срезало %d вместо одного тика %d" % [lost, tick])
		return 1
	return 0
