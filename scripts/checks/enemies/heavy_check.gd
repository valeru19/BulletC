## Тяжёлый: замах очереди, длина очереди HEAVY_BURST, перезарядка, сброс очереди в упор.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd, catalog.gd, player.gd.
## Док: docs/ENEMIES.md.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")
## Подключает player.gd.
const PlayerScript := preload("res://scripts/actors/player.gd")


## Сверяет отсутствие heavy_stomp, замах, очередь, перезарядку и сброс в упор.
func _process(_delta: float) -> bool:
	var bad := 0
	if Config.TELEGRAPHS.has(&"heavy_stomp"):
		push_error("heavy_stomp ещё в TELEGRAPHS")
		bad += 1
	if not is_equal_approx(Config.attack_warn(&"heavy_burst"), 0.7):
		push_error("подготовка тяжёлого не 0,7 с")
		bad += 1
	var player := _player(Vector3.ZERO)
	var body := _heavy(Vector3(0.0, 0.7, 12.0))
	body.call(&"_physics_process", 0.02)
	if float(body.get(&"_telegraph")) < 0.6:
		push_error("тяжёлый не начал замах очереди")
		bad += 1
	body.set(&"_telegraph", 0.01)
	body.call(&"_physics_process", 0.02)
	if int(body.get(&"_gun_left")) != Config.HEAVY_BURST:
		push_error("очередь тяжёлого не 12")
		bad += 1
	var gap := 0
	for _i: int in 12:
		body.set(&"_gun_gap", 0.0)
		body.call(&"_physics_process", 0.02)
		gap += 1
	if int(body.get(&"_gun_left")) != 0:
		push_error("очередь не расстреляна")
		bad += 1
	if absf(float(body.get(&"_gun_reload")) - Config.HEAVY_RELOAD) > 0.05:
		push_error("перезарядка тяжёлого не 2,5 с")
		bad += 1
	body.set(&"_gun_reload", 0.0)
	body.set(&"_gun_left", 6)
	player.global_position = body.global_position + Vector3(0.0, 0.0, 1.0)
	body.call(&"_physics_process", 0.05)
	if int(body.get(&"_gun_left")) != 0:
		push_error("в упор тяжёлый не бросил очередь")
		bad += 1
	print("HEAVY shots=%d bad=%d" % [gap, bad])
	if bad > 0:
		quit(1)
		return true
	print("HEAVY_EXIT 0")
	quit(0)
	return true


## Создаёт тяжёлого в at из каталога.
func _heavy(at: Vector3) -> CharacterBody3D:
	var row: Dictionary = Catalog.enemies()[&"heavy"]
	var body := CharacterBody3D.new()
	body.set_script(row["script"])
	body.set(&"kind", &"heavy")
	body.set(&"behavior", &"heavy")
	body.set(&"hp", Config.HEAVY_HP)
	body.set(&"speed", Config.HEAVY_SPEED)
	body.set(&"color", row["color"])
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
