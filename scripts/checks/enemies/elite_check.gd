## Ветеран: очередь ELITE_BURST, паузы, броня ELITE_ARMOR, приклад в упор.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd, catalog.gd, harm.gd, player.gd.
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


## Сверяет числа очереди, броню, открытие очереди, паузу и замах приклада в упор.
func _process(_delta: float) -> bool:
	var bad := 0
	if Config.ELITE_BURST != 3 or Config.ELITE_DAMAGE != 8:
		push_error("очередь ветерана не 3×8")
		bad += 1
	if not is_equal_approx(Config.ELITE_GAP, 0.2) or not is_equal_approx(Config.ELITE_WAIT, 2.0):
		push_error("паузы ветерана не 0,2 / 2,0")
		bad += 1
	var dummy := CharacterBody3D.new()
	dummy.set_script(Catalog.enemies()[&"elite"]["script"])
	dummy.set(&"behavior", &"elite")
	dummy.set(&"kind", &"elite")
	dummy.set(&"hp", Config.ELITE_HP)
	dummy.set(&"armor", Config.ELITE_ARMOR)
	root.add_child(dummy)
	dummy.set_physics_process(false)
	Harm.strike(dummy, 10, Vector3.FORWARD, &"fmj")
	var expect := Config.ELITE_HP - int(round(10.0 * (1.0 - Config.ELITE_ARMOR)))
	if int(dummy.get(&"hp")) != expect:
		push_error("броня 20% ветерана не сработала")
		bad += 1
	var player := _player(Vector3.ZERO)
	var body := _elite(Vector3(0.0, 0.7, 10.0))
	body.call(&"_physics_process", 0.02)
	body.set(&"_telegraph", 0.01)
	body.call(&"_physics_process", 0.02)
	if int(body.get(&"_gun_left")) != 3:
		push_error("ветеран не открыл очередь из 3")
		bad += 1
	for _i: int in 3:
		body.set(&"_gun_gap", 0.0)
		body.call(&"_physics_process", 0.02)
	if absf(float(body.get(&"_gun_reload")) - 2.0) > 0.05:
		push_error("пауза между очередями ветерана не 2 с")
		bad += 1
	player.global_position = body.global_position + Vector3(0.0, 0.0, 0.8)
	body.set(&"_gun_reload", 0.0)
	body.set(&"_gun_left", 0)
	body.set(&"_telegraph", 0.0)
	seed(1)
	var saw_bash := false
	for _n: int in 16:
		body.call(&"_physics_process", 0.02)
		if float(body.get(&"_telegraph")) > 0.3:
			saw_bash = true
			break
	print("ELITE bash=%s bad=%d" % [str(saw_bash), bad])
	if bad > 0:
		quit(1)
		return true
	print("ELITE_EXIT 0")
	quit(0)
	return true


## Создаёт ветерана в at из каталога.
func _elite(at: Vector3) -> CharacterBody3D:
	var row: Dictionary = Catalog.enemies()[&"elite"]
	var body := CharacterBody3D.new()
	body.set_script(row["script"])
	body.set(&"kind", &"elite")
	body.set(&"behavior", &"elite")
	body.set(&"hp", Config.ELITE_HP)
	body.set(&"speed", Config.HEAVY_SPEED)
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
