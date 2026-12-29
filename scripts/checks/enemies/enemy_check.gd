## Медик не лечит горящего, радист не стоит, заряд сбивается, снайпер замахивается, жетоны третьего объекта.
## Проверка, в игру не входит. Читает enemy_special.gd, charge.gd, tactics.gd.
## Док: docs/DESIGN_BIBLE.md › 6. Враги; docs/CODE_GUIDE.md
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает enemy_special.gd.
const Special := preload("res://scripts/actors/enemies/roles/enemy_special.gd")
## Подключает player.gd.
const PlayerScript := preload("res://scripts/actors/player.gd")
## Подключает charge.gd (заряд опасности).
const ChargeScript := preload("res://scripts/world/hazards/charge.gd")
## Подключает tactics.gd.
const TacticsScript := preload("res://scripts/world/tactics/tactics.gd")


## Гоняет медика, радиста, заряд, снайпера и жетоны.
func _process(_delta: float) -> bool:
	var bad := 0
	bad += _medic()
	bad += _radio()
	bad += _charge()
	bad += _marksman()
	bad += _tokens()
	print("ENEMY bad=%d" % bad)
	if bad > 0:
		push_error("карточки врагов разошлись")
		quit(1)
		return true
	print("ENEMY_EXIT 0")
	quit(0)
	return true


## Медик лечит раненого и не лечит горящего.
func _medic() -> int:
	var player := _player(Vector3(0, 0, 6))
	var medic := _special(&"medic", Vector3.ZERO)
	medic.set(&"_wait", 0.0)
	var wounded := _special(&"runner", Vector3(1.2, 0, 0))
	wounded.set(&"hp", 10)
	wounded.set(&"_max_hp", 30)
	medic.call(&"_physics_process", 0.05)
	if int(wounded.get(&"hp")) <= 10:
		return _bad("медик не лечит раненого")
	var burning := _special(&"runner", Vector3(-1.2, 0, 0))
	burning.set(&"hp", 10)
	burning.set(&"_max_hp", 30)
	burning.set_meta(&"burn", 2.0)
	medic.set(&"_wait", 0.0)
	medic.set(&"_channel", 0.0)
	medic.set(&"_patient", burning)
	medic.call(&"_heal", burning)
	if int(burning.get(&"hp")) != 10:
		return _bad("медик лечит горящего")
	_free_all()
	return 0


## Замах портала 1,5 с. Радист не стоит дольше 1,2 с без каста.
func _radio() -> int:
	if not is_equal_approx(Config.attack_warn(&"summon_portal"), 1.5):
		return _bad("маркер радиста не 1.5 с")
	var player := _player(Vector3(0, 0, 5))
	var radio := _special(&"summoner", Vector3.ZERO)
	radio.set(&"_wait", 20.0)
	var still := 0.0
	for _i: int in 16:
		radio.call(&"_physics_process", 0.1)
		var flat := Vector2(radio.velocity.x, radio.velocity.z).length()
		if flat < 0.2:
			still += 0.1
		else:
			still = 0.0
		if still > 1.2:
			return _bad("радист стоит дольше 1.2 с без каста")
	_free_all()
	return 0


## Фитиль 3 с. Попадание сбивает заряд.
func _charge() -> int:
	var charge := Node3D.new()
	charge.set_script(ChargeScript)
	root.add_child(charge)
	if not is_equal_approx(float(charge.get(&"life")), 3.0):
		return _bad("фитиль не 3 с")
	charge.call(&"take_damage", 1)
	if not charge.is_queued_for_deletion():
		return _bad("выстрел не сбил заряд")
	return 0


## Снайпер начинает лазер и не стоит дольше 1,2 с без замаха.
func _marksman() -> int:
	var player := _player(Vector3(0, 0, 8))
	var body := _special(&"sniper", Vector3.ZERO)
	var still := 0.0
	var wound := 0.0
	for _i: int in 30:
		body.call(&"_physics_process", 0.1)
		wound = float(body.get(&"_wind"))
		if wound >= 0.4:
			break
		var flat := Vector2(body.velocity.x, body.velocity.z).length()
		if flat < 0.2 and wound <= 0.0 and float(body.get(&"_sniper_reload")) <= 0.0:
			still += 0.1
		else:
			still = 0.0
		if still > 1.2:
			return _bad("марксман стоит дольше 1.2 с без замаха")
	if wound < 0.4:
		return _bad("марксман не начал лазер")
	_free_all()
	return 0


## На третьем объекте жетонов ближнего боя 8.
func _tokens() -> int:
	var flow := Node.new()
	flow.add_to_group(&"flow")
	flow.set_meta(&"floor_index", 2)
	root.add_child(flow)
	var tactics := Node.new()
	tactics.set_script(TacticsScript)
	root.add_child(tactics)
	var player := Node3D.new()
	player.add_to_group(&"player")
	root.add_child(player)
	var bodies: Array[Node3D] = []
	for index: int in 10:
		var body := Node3D.new()
		body.set_meta(&"kind", &"runner")
		body.set_meta(&"hp", 1)
		root.add_child(body)
		body.global_position = Vector3(0, 0, 1.0 + float(index) * 0.05)
		tactics.call(&"register_body", body)
		bodies.append(body)
	tactics.call(&"step")
	var granted := 0
	for body: Node3D in bodies:
		if bool(tactics.call(&"allow_melee", body)):
			granted += 1
	if granted != 8:
		return _bad("на третьем этаже ближних не 8, а %d" % granted)
	return 0


## Ставит героя в точку стенда.
func _player(at: Vector3) -> CharacterBody3D:
	var player := CharacterBody3D.new()
	player.set_script(PlayerScript)
	player.position = at
	root.add_child(player)
	player.set_physics_process(false)
	player.set_process(false)
	return player


## Ставит особое тело выбранного поведения.
func _special(behavior: StringName, at: Vector3) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.set_script(Special)
	body.set(&"behavior", behavior)
	body.set(&"hp", 40)
	body.set(&"speed", 3.0)
	body.position = at
	root.add_child(body)
	body.set_physics_process(false)
	return body


## Удаляет узлы, созданные этой проверкой.
func _free_all() -> void:
	for child in root.get_children():
		child.free()


## Пишет ошибку проверки и увеличивает счётчик сбоев.
func _bad(text: String) -> int:
	push_error(text)
	return 1
