## Щит: опускается на очереди и после неё, в упор кулак, сбоку и в спину пул не ест удар.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd, catalog.gd, harm.gd, player.gd, enemy_profile.gd.
## Док: docs/ENEMIES.md.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")
## Подключает harm.gd (расчёт урона).
const Harm := preload("res://scripts/combat/harm.gd")
## Подключает player.gd.
const PlayerScript := preload("res://scripts/actors/player.gd")
## Подключает enemy_profile.gd.
const Profile := preload("res://scripts/actors/enemies/roles/enemy_profile.gd")


## Гоняет замах очереди, окно после очереди, перезарядку, кулак в упор и фланг.
func _process(_delta: float) -> bool:
	var bad := 0
	if not is_equal_approx(Config.attack_warn(&"shield_burst"), 0.5):
		push_error("подготовка щита не 0,5 с")
		bad += 1
	var player := _player(Vector3(0.0, 0.9, 8.0))
	var body := _shield_body(Vector3.ZERO)
	body.look_at(player.global_position, Vector3.UP)
	body.set(&"_telegraph", 0.5)
	body.call(&"_physics_process", 0.02)
	if bool(body.get(&"shield_raised")) != false:
		push_error("щит не опустился перед очередью")
		bad += 1
	body.set(&"_telegraph", 0.01)
	body.call(&"_physics_process", 0.02)
	if int(body.get(&"_gun_left")) != Config.SHIELD_BURST:
		push_error("очередь щита не 3")
		bad += 1
	for _i: int in 3:
		body.set(&"_gun_gap", 0.0)
		body.call(&"_physics_process", 0.02)
	if absf(float(body.get(&"_hang")) - Config.SHIELD_HANG) > 0.05:
		push_error("окно после очереди не 1 с")
		bad += 1
	if bool(body.get(&"shield_raised")):
		push_error("щит поднят в окне после очереди")
		bad += 1
	body.set(&"_hang", 0.01)
	body.call(&"_physics_process", 0.02)
	if absf(float(body.get(&"_gun_reload")) - Config.SHIELD_RELOAD) > 0.05:
		push_error("перезарядка щита не 2,5 с")
		bad += 1
	player.global_position = body.global_position + Vector3(0.0, 0.0, 0.8)
	body.set(&"_gun_reload", 0.0)
	body.set(&"_gun_left", 0)
	body.set(&"_telegraph", 0.0)
	body.set(&"_hang", 0.0)
	body.call(&"_physics_process", 0.02)
	if float(body.get(&"_telegraph")) < 0.3:
		push_error("в упор щит не замахнулся кулаком")
		bad += 1
	bad += _flank()
	print("SHIELD bad=%d" % bad)
	if bad > 0:
		quit(1)
		return true
	print("SHIELD_EXIT 0")
	quit(0)
	return true


## Удар в лицо ест пул щита; удар в спину снимает здоровье.
func _flank() -> int:
	var face := CharacterBody3D.new()
	face.set_script(Profile)
	face.set(&"behavior", &"shield")
	face.set(&"kind", &"shield")
	face.set(&"hp", Config.SHIELD_HP)
	root.add_child(face)
	face.set_physics_process(false)
	face.set(&"shield_hp", Config.SHIELD_POOL)
	face.set(&"shield_raised", true)
	face.look_at(face.global_position + Vector3(0.0, 0.0, 4.0), Vector3.UP)
	var facing := -face.global_transform.basis.z
	Harm.strike(face, 6, -facing, &"fmj")
	if int(face.get(&"hp")) != Config.SHIELD_HP:
		push_error("фланг: лицо сняло HP")
		return 1
	Harm.strike(face, 6, facing, &"fmj")
	if int(face.get(&"hp")) != Config.SHIELD_HP - 6:
		push_error("спина щита защищает")
		return 1
	return 0


## Создаёт щитоносца в at из каталога.
func _shield_body(at: Vector3) -> CharacterBody3D:
	var row: Dictionary = Catalog.enemies()[&"shield"]
	var body := CharacterBody3D.new()
	body.set_script(row["script"])
	body.set(&"kind", &"shield")
	body.set(&"behavior", &"shield")
	body.set(&"hp", Config.SHIELD_HP)
	body.set(&"speed", Config.SHIELD_SPEED)
	body.set(&"color", row["color"])
	body.set(&"melee_damage", 12)
	body.set(&"melee_range", 1.3)
	body.set(&"melee_cooldown", 1.0)
	root.add_child(body)
	body.global_position = at
	body.set_physics_process(false)
	return body


## Создаёт игрока в at в группе player.
func _player(at: Vector3) -> CharacterBody3D:
	var player := CharacterBody3D.new()
	player.set_script(PlayerScript)
	player.add_to_group(&"player")
	root.add_child(player)
	player.global_position = at
	player.set_physics_process(false)
	return player
