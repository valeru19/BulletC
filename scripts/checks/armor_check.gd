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
		push_error("открытая зона не дала x1.5, снято %d ждали %d" % [before - int(body.get(&"hp")), open])
		return 1
	return 0
