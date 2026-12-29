## Разброс на ходу, доставание ствола, границы хода, хит-стоп, искры и тряска.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd, relics.gd, player.gd, main.gd, scene_context.gd.
## Док: docs/IMPLEMENTED.md › Оружие.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает relics.gd (карточки стволов).
const Relics := preload("res://scripts/data/relics.gd")
## Подключает player.gd.
const PlayerScript := preload("res://scripts/actors/player.gd")
## Подключает main.gd.
const MainScript := preload("res://scripts/main.gd")
## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")

## Огонь.
var _fire_down := false


## Собирает игрока и гоняет разброс, доставание, границы и камеру.
func _process(_delta: float) -> bool:
	for action: StringName in [&"fire", &"reload"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var player := CharacterBody3D.new()
	player.set_script(PlayerScript)
	root.add_child(player)
	player.set_physics_process(false)
	player.set_process(false)
	var weapon: Node = player.get_node("Weapon")
	weapon.set_physics_process(false)
	var pool := Pool.new()
	root.add_child(pool)
	weapon.call(&"set_pool", pool)
	var bad := 0
	bad += _spread(weapon, player)
	bad += _draw(weapon, pool)
	bad += _bounds(weapon)
	player.free()
	pool.free()
	bad += _camera_and_sparks()
	print("FEEL bad=%d" % bad)
	Engine.time_scale = 1.0
	if bad > 0:
		push_error("ощущение выстрела разошлось с проверкой")
		quit(1)
		return true
	print("FEEL_EXIT 0")
	quit(0)
	return true


## Этап 26: винтовка унаследовала почти нулевой разброс от хода (бывшая снайперка) — общий
## механизм разброса проверяем на ПП, у которого он заметен, а не на точном стволе.
func _spread(weapon: Node, player: CharacterBody3D) -> int:
	weapon.call(&"equip_slot", &"smg")
	weapon.set("spread", 0.0)
	player.velocity = Vector3(4.0, 0.0, 0.0)
	weapon.call(&"_physics_process", 1.0)
	var moved := float(weapon.get("spread"))
	if moved < 0.02:
		return _bad("разброс не растёт на ходу, сейчас %.3f" % moved)
	player.velocity = Vector3.ZERO
	weapon.call(&"_physics_process", 1.0)
	if float(weapon.get("spread")) >= moved - 0.01:
		return _bad("разброс не спадает в покое")
	weapon.set("spread", 0.0)
	_press_fire(true)
	weapon.call(&"_physics_process", 0.0)
	_press_fire(false)
	if float(weapon.get("spread")) < 0.01:
		return _bad("очередь не раздувает разброс")
	var peaked := float(weapon.get("spread"))
	weapon.call(&"_physics_process", 1.0)
	if float(weapon.get("spread")) >= peaked:
		return _bad("после очереди разброс не вернулся")
	return 0


## Этап 26: "sniper" слит в "rifle" (см. relics.gd), равно как и вызов equip_slot с одним ключом —
## слот теперь выбирается по классу ствола, не передаётся отдельным индексом.
func _draw(weapon: Node, pool: Pool) -> int:
	pool.shots.clear()
	_press_fire(false)
	weapon.call(&"_physics_process", 0.0)
	weapon.call(&"equip_slot", &"smg")
	weapon.call(&"equip_slot", &"rifle")
	var rounds := String(weapon.call(&"chamber"))
	if rounds == "":
		return _bad("винтовка досталась пустой")
	if not bool(weapon.call(&"drawing")):
		return _bad("смена ствола не начала доставание")
	_press_fire(true)
	weapon.call(&"_physics_process", 0.0)
	_press_fire(false)
	if String(weapon.call(&"chamber")) != rounds or not pool.shots.is_empty():
		return _bad("выстрел прошёл, пока ствол достаётся")
	weapon.call(&"_physics_process", float(Relics.feel(&"rifle").get("draw", 0.25)))
	if bool(weapon.call(&"drawing")):
		return _bad("доставание не кончилось")
	_press_fire(true)
	weapon.call(&"_physics_process", 0.0)
	_press_fire(false)
	if pool.shots.size() != 1 or String(weapon.call(&"chamber")) == rounds:
		return _bad("после доставания штурмовая не выстрелила")
	return 0


## Ход и поворот штурмовой и ПП, доставание штурмовой, интервал и трубка дробовика.
func _bounds(weapon: Node) -> int:
	if float(weapon.call(&"walk_scale")) > 0.921:
		return _bad("штурмовая идёт быстрее 0.92")
	if float(weapon.call(&"turn_rate")) < 13.9:
		return _bad("штурмовая крутится медленнее 14")
	weapon.call(&"equip_slot", &"smg")
	if float(weapon.call(&"turn_rate")) < 21.0 or float(weapon.call(&"walk_scale")) < 0.99:
		return _bad("ПП вышел из границ 22 рад/с и хода 1")
	if float(Relics.feel(&"rifle").get("draw", 1.0)) > 0.25:
		return _bad("доставание штурмовой длиннее 0.25")
	var shotgun: Dictionary = Relics.slot(&"shotgun")
	if not is_equal_approx(float(shotgun.get("interval", 0.0)), Config.SHOTGUN_FIRE_INTERVAL):
		return _bad("интервал дробовика не тестовые 0,375")
	if Config.SHOTGUN_TUBE != 10:
		return _bad("трубка дробовика не 10")
	return 0


## Нулевая тряска, потолок HIT_STOP_CAP, пул искр по качеству и тряска от взрыва.
func _camera_and_sparks() -> int:
	var leftover := _old_rig_calls()
	if leftover > 0:
		return leftover
	var main := Node3D.new()
	main.set_script(MainScript)
	root.add_child(main)
	current_scene = main
	var cam = null if SceneContext.current == null else SceneContext.current.rig
	if cam == null:
		return _bad("нет main.rig")
	main.call(&"apply_video", { "shake": 0.0, "fx": 0 })
	cam.add_kick(Vector3.RIGHT, 1.0)
	if float(cam.kick_length()) > 0.0001:
		return _bad("нулевая тряска толкнула камеру")
	cam.hit_stop(0.5)
	var stopped := float(cam.stop_seconds())
	if stopped > Config.HIT_STOP_CAP + 0.0001 or stopped <= 0.0:
		return _bad("хит-стоп не уложился в 0.07, сейчас %.3f" % stopped)
	OS.delay_msec(int(Config.HIT_STOP_CAP * 1000.0) + 20)
	cam.tick(0.016, true)
	if not is_equal_approx(Engine.time_scale, 1.0):
		return _bad("после хит-стопа time_scale=%.3f" % Engine.time_scale)
	var effects := main.get_node("Effects")
	var before := int(effects.call(&"spark_spawns"))
	effects.call(&"impact", Vector3.ZERO, &"metal")
	if int(effects.call(&"spark_spawns")) != before:
		return _bad("качество 0 родило искру")
	effects.call(&"set_quality", 1)
	for _i: int in 40:
		effects.call(&"impact", Vector3.ZERO, &"concrete")
	if int(effects.call(&"spark_live")) > Config.SPARK_CAP_MID:
		return _bad("пул искр качества 1 выше 12")
	effects.call(&"set_quality", 2)
	for _i: int in 40:
		effects.call(&"impact", Vector3.ZERO, &"wood")
	if int(effects.call(&"spark_live")) > Config.SPARK_CAP_HIGH:
		return _bad("пул искр качества 2 выше 24")
	main.call(&"apply_video", { "shake": 1.0, "fx": 1 })
	effects.call(&"explode", Vector3.ZERO, main, 1.0, 0)
	if float(cam.shake) <= 0.0:
		return _bad("взрыв не тряхнул камеру")
	return 0


## Нажимает или отпускает действие fire (огонь), если состояние изменилось.
func _press_fire(down: bool) -> void:
	if down == _fire_down:
		return
	_fire_down = down
	if down:
		Input.action_press(&"fire")
	else:
		Input.action_release(&"fire")


## Печатает ошибку и возвращает 1.
func _bad(text: String) -> int:
	push_error(text)
	return 1


## В игровых скриптах нет старых has_method-адресов камеры.
func _old_rig_calls() -> int:
	var needles := PackedStringArray([
		"has_method(&\"add_shake\")",
		"has_method(&\"add_kick\")",
		"has_method(&\"hit_stop\")",
		"has_method(&\"micro_slow\")",
		"has_method(&\"bump_glow\")",
		"has_method(&\"kick_length\")",
		"has_method(&\"stop_seconds\")",
	])
	var hits := 0
	var dir := DirAccess.open("res://scripts")
	if dir == null:
		return _bad("нет scripts для поиска старых вызовов")
	hits = _scan_dir("res://scripts", needles)
	if hits > 0:
		return _bad("старый адрес камеры: %d" % hits)
	return 0


## Считает вхождения needles в .gd вне папки проверок.
func _scan_dir(path: String, needles: PackedStringArray) -> int:
	var hits := 0
	var dir := DirAccess.open(path)
	if dir == null:
		return 0
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if name.begins_with("."):
			name = dir.get_next()
			continue
		var child := path.path_join(name)
		if dir.current_is_dir():
			if name != "checks":
				hits += _scan_dir(child, needles)
		elif name.ends_with(".gd"):
			var body := FileAccess.get_file_as_string(child)
			for needle: String in needles:
				if body.contains(needle):
					hits += 1
		name = dir.get_next()
	return hits


## Пул-заглушка: копит флаги бронебойности выстрелов.
class Pool extends Node:
	var shots: Array[bool] = []


	## Отдаёт новую оболочку, привязанную к этому пулу.
	func acquire() -> Node:
		var shell := Shell.new()
		shell.pool = self
		return shell


## Оболочка пули: записывает, был ли выстрел бронебойным.
class Shell extends Node:
	var pool: Pool


	## Пишет armor_piercing в shots пула.
	func launch(_forward, _origin, armor_piercing: bool, _damage, _alive, _speed) -> void:
		if pool != null:
			pool.shots.append(armor_piercing)
