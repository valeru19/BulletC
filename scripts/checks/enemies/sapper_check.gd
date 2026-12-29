## Подрывник: замах sapper_blast, смерть в замахе отменяет взрыв, иначе взрыв после замаха.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd, catalog.gd, player.gd.
## Док: docs/ENEMIES.md.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")
## Подключает player.gd.
const PlayerScript := preload("res://scripts/actors/player.gd")


## Сверяет длительность замаха, отмену смертью и взрыв после замаха.
func _process(_delta: float) -> bool:
	var bad := 0
	if not is_equal_approx(Config.attack_warn(&"sapper_blast"), 0.45):
		push_error("замах подрывника не 0,45 с")
		bad += 1
	bad += _cancel()
	bad += _boom()
	print("SAPPER bad=%d" % bad)
	if bad > 0:
		quit(1)
		return true
	print("SAPPER_EXIT 0")
	quit(0)
	return true


## Смерть во время телеграфа не ставит _exploded.
func _cancel() -> int:
	var player := _player()
	var body := _sapper()
	for _i: int in 8:
		body.call(&"_physics_process", 0.05)
	if float(body.get(&"_telegraph")) <= 0.0 or not bool(body.get(&"_armed")):
		return _fail("нет телеграфа перед взрывом")
	body.call(&"take_damage", 999)
	if bool(body.get(&"_exploded")):
		return _fail("смерть в замахе всё равно взорвала")
	player.free()
	return 0


## После полного замаха подрывник взрывается.
func _boom() -> int:
	var player := _player()
	var body := _sapper()
	for _i: int in 20:
		if not is_instance_valid(body):
			break
		body.call(&"_physics_process", 0.05)
	if is_instance_valid(body) and not bool(body.get(&"_exploded")):
		return _fail("подрывник не взорвался после замаха")
	player.free()
	return 0


## Создаёт подрывника в начале координат.
func _sapper() -> CharacterBody3D:
	var row: Dictionary = Catalog.enemies()[&"sapper"]
	var body := CharacterBody3D.new()
	body.set_script(row["script"])
	body.set(&"kind", &"sapper")
	body.set(&"behavior", &"sapper")
	body.set(&"hp", 45)
	body.set(&"speed", 4.2)
	body.set(&"color", row["color"])
	root.add_child(body)
	body.global_position = Vector3.ZERO
	body.set_physics_process(false)
	return body


## Создаёт игрока рядом с подрывником.
func _player() -> CharacterBody3D:
	var player := CharacterBody3D.new()
	player.set_script(PlayerScript)
	player.add_to_group(&"player")
	root.add_child(player)
	player.global_position = Vector3(0.0, 0.9, 1.0)
	player.set_physics_process(false)
	return player


## Печатает ошибку и возвращает 1.
func _fail(text: String) -> int:
	push_error(text)
	return 1
