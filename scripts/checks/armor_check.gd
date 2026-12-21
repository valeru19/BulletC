## Броня, пластины, щит и падение урона на дистанции.
## Проверка, в игру не входит. Док: docs/BALANCE.md
## Док: docs/DESIGN_BIBLE.md › 2. Броня, пластины, щит, падение, огонь. Проверка, в игру не входит
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const Harm := preload("res://scripts/combat/harm.gd")
const Profile := preload("res://scripts/actors/enemy_profile.gd")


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


func _boss_kind() -> int:
	var Boss := load("res://scripts/actors/boss.gd")
	var boss := CharacterBody3D.new()
	boss.set_script(Boss)
	boss.set(&"kind", &"boss_0")
	boss.set(&"hp", 1400)
	boss.set(&"_max_hp", 1400)
	root.add_child(boss)
	boss.set_physics_process(false)
	boss.global_position = Vector3(0.0, 0.0, 0.0)
	if boss.global_position.distance_to(Vector3(0.0, 0.0, 4.0)) > 0.01:
		boss.look_at(boss.global_position + Vector3(0.0, 0.0, 4.0), Vector3.UP)
	boss.set(&"hp", 1400)
	boss.set(&"_max_hp", 1400)
	boss.set(&"plate_front", 40)
	boss.set(&"plate_side", 0)
	var facing := -boss.global_transform.basis.z
	boss.call(&"hurt", 20, &"ap", -facing)
	if String(boss.get(&"last_hit_kind")) != "ap":
		boss.free()
		push_error("hurt не записал kind ap")
		return 1
	if int(boss.get(&"hp")) != 1400:
		boss.free()
		push_error("пластина командира пропустила удар в тело")
		return 1
	if int(boss.get(&"plate_front")) >= 40:
		boss.free()
		push_error("AP не дошёл до пластины командира")
		return 1
	boss.call(&"take_damage", 1, &"ap")
	if String(boss.get(&"last_hit_kind")) != "ap":
		boss.free()
		push_error("take_damage подменил AP на fmj")
		return 1
	boss.set(&"plate_front", 0)
	boss.set(&"plate_side", 0)
	var before := int(boss.get(&"hp"))
	boss.call(&"hurt", 999, &"ap", -facing)
	var lost := before - int(boss.get(&"hp"))
	var cap := int(floor(1400.0 * Config.BOSS_HIT_CAP_WEAK))
	boss.free()
	if lost > cap:
		push_error("потолок 8%% не держится: %d > %d" % [lost, cap])
		return 1
	return 0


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
