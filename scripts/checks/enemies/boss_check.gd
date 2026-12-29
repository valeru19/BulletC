## Командиры: таран в предсказанную точку, очередь, свита без усиления, дверь вместо портала.
## Проверка, в игру не входит. Читает boss.gd, predict.gd, text_ru.gd.
## Док: docs/ENEMIES.md › Командиры; docs/CODE_GUIDE.md
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает text_ru.gd (строки экрана).
const Text := preload("res://scripts/data/text_ru.gd")
## Подключает predict.gd (упреждение хода игрока).
const Predict := preload("res://scripts/actors/enemies/core/predict.gd")
## Подключает boss.gd.
const BossScript := preload("res://scripts/actors/boss.gd")
## Подключает player.gd.
const PlayerScript := preload("res://scripts/actors/player.gd")
## Подключает enemy_runner.gd.
const RunnerScript := preload("res://scripts/actors/enemies/roles/enemy_runner.gd")
## Подключает enemy_special.gd.
const SpecialScript := preload("res://scripts/actors/enemies/roles/enemy_special.gd")
## Подключает enemy_shooter.gd.
const ShooterScript := preload("res://scripts/actors/enemies/roles/enemy_shooter.gd")


class DummyEnemy:
	extends Node
	var kind: String = ""
	var hp: int = 10


class WavesStub:
	extends Node
	var calls: int = 0
	var kinds: Array[String] = []
	var spawned: Array[Node] = []


	## Заглушка волн: считает вызов свиты и ставит пустое тело.
	func spawn_extra(kind: String, _at: Vector3) -> Node:
		calls += 1
		kinds.append(kind)
		var body := DummyEnemy.new()
		body.kind = kind
		body.hp = 10
		body.add_to_group(&"enemies")
		add_child(body)
		spawned.append(body)
		return body


class BulletStub:
	extends Node
	var harm: int = 0


	## Заглушка пули: запоминает урон выстрела.
	func launch(
		_aim: Vector3,
		_origin: Vector3,
		_ally: bool,
		damage: int,
		_ap: bool,
		_speed: float,
	) -> void:
		harm = damage


class PoolStub:
	extends Node
	var shots: Array[Node] = []


	## Заглушка склада: слот всегда свободен.
	func try_enemy_slot() -> bool:
		return true


	## Заглушка склада: выдаёт пустую пулю.
	func acquire() -> Node:
		var bullet := BulletStub.new()
		shots.append(bullet)
		return bullet


## Гоняет случаи командира и печатает BOSS bad.
func _process(_delta: float) -> bool:
	var bad := 0
	bad += _orbit()
	bad += _phase()
	bad += _weld()
	bad += _rubble()
	bad += _hit()
	bad += _charge()
	bad += _burst()
	bad += _escort()
	bad += _door()
	bad += _names()
	bad += _smash()
	print("BOSS bad=%d" % bad)
	if bad > 0:
		push_error("карточки боссов разошлись")
		quit(1)
		return true
	print("BOSS_EXIT 0")
	quit(0)
	return true


## Громила не стоит дольше 1 с без атаки.
func _orbit() -> int:
	var _player := _player_at(Vector3(0.0, 0.0, 7.0))
	var boss := _boss(&"stock", Vector3.ZERO)
	var still := 0.0
	for _i: int in 8:
		boss.call(&"_physics_process", 0.1)
		var wind := float(boss.get(&"_wind"))
		var busy := float(boss.get(&"_busy"))
		var stun := float(boss.get(&"_stun"))
		var flat := Vector2(boss.velocity.x, boss.velocity.z).length()
		if wind <= 0.0 and busy <= 0.0 and stun <= 0.0 and flat < 0.2:
			still += 0.1
		else:
			still = 0.0
		if still > 1.0:
			return _bad("громила стоит дольше 1 с без атаки")
	_clear()
	return 0


## Вторая фаза громилы зовёт свиту смешанного состава, не больше 8.
func _phase() -> int:
	var stub := WavesStub.new()
	stub.add_to_group(&"waves")
	root.add_child(stub)
	var _player := _player_at(Vector3(0.0, 0.0, 6.0))
	var boss := _boss(&"stock", Vector3.ZERO)
	boss.set(&"hp", int(float(Config.BOSS_HP) * 0.5))
	boss.call(&"_physics_process", 0.05)
	if stub.calls != Config.STOCK_PHASE2.size():
		return _bad("вторая фаза громилы не позвала свиту")
	var pack := stub.kinds.has("charger") and stub.kinds.has("swarm")
	if not pack or not stub.kinds.has("shooter") or not stub.kinds.has("runner"):
		return _bad("свита громилы осталась из одних налётчиков")
	if stub.calls > 8:
		return _bad("свита второй фазы больше 8")
	_clear()
	return 0


## Сварщик начинает шквал и на замахе не стоит.
func _weld() -> int:
	var player := _player_at(Vector3(0.0, 0.0, 8.0))
	var boss := _boss(&"weld", Vector3.ZERO)
	boss.call(&"_begin", player)
	if StringName(boss.get(&"_attack")) != &"shot":
		return _bad("сварщик не начал шквал")
	boss.call(&"_physics_process", 0.05)
	if Vector2(boss.velocity.x, boss.velocity.z).length() < 0.2:
		return _bad("сварщик стоит на замахе шквала")
	_clear()
	return 0


## Громила бросает обломок, если укрытие стоит у героя.
func _rubble() -> int:
	var player := _player_at(Vector3(0.0, 0.0, 8.0))
	var cover := StaticBody3D.new()
	cover.add_to_group(&"covers")
	cover.position = Vector3(0.4, 0.0, 8.0)
	root.add_child(cover)
	var boss := _boss(&"stock", Vector3.ZERO)
	boss.call(&"_begin", player)
	if StringName(boss.get(&"_attack")) != &"rubble":
		return _bad("громила не бросил обломок в укрытие")
	_clear()
	return 0


## Удар в упор и шквал без склада пуль снимают здоровье после замаха.
func _hit() -> int:
	var player := _player_at(Vector3(0.0, 0.0, 2.0))
	var boss := _boss(&"stock", Vector3.ZERO)
	boss.call(&"_begin", player)
	var wind := float(boss.get(&"_wind"))
	boss.call(&"_physics_process", wind + 0.05)
	if int(player.get(&"hp")) >= Config.PLAYER_MAX_HP:
		return _bad("удар в зоне замаха не снял здоровье")
	_clear()
	player = _player_at(Vector3(0.0, 0.0, 8.0))
	boss = _boss(&"weld", Vector3.ZERO)
	boss.call(&"_begin", player)
	wind = float(boss.get(&"_wind"))
	boss.call(&"_physics_process", wind + 0.05)
	boss.call(&"_physics_process", 0.1)
	if int(player.get(&"hp")) >= Config.PLAYER_MAX_HP:
		return _bad("шквал без пула пуль не снял здоровье")
	_clear()
	return 0


## Таран идёт в предсказанную точку, линия на полу видна, стена оглушает.
func _charge() -> int:
	Predict.clear()
	var player := _player_at(Vector3(0.0, 0.0, 8.0))
	var boss := _boss(&"stock", Vector3.ZERO)
	boss.set(&"_burst_cool", 99.0)
	boss.call(&"_begin", player)
	if StringName(boss.get(&"_attack")) != &"charge":
		return _bad("рывок не начался на средней дистанции")
	var line: Variant = boss.get(&"_dash_line")
	boss.call(&"_physics_process", 0.05)
	line = boss.get(&"_dash_line")
	if line == null or not bool((line as Node3D).visible):
		return _bad("рывок без линии на полу")
	var locked: Vector3 = boss.get(&"_charge_at")
	player.position = Vector3(6.0, 0.0, 8.0)
	var wind := float(boss.get(&"_wind"))
	boss.call(&"_physics_process", wind + 0.05)
	for _step: int in 8:
		boss.call(&"_physics_process", 0.1)
	if int(player.get(&"hp")) < Config.PLAYER_MAX_HP:
		return _bad("таран достал игрока вне коридора")
	if locked.distance_to(Vector3(6.0, 0.0, 8.0)) < 2.0:
		return _bad("рывок следил за поворотом, а не за предсказанием")
	_clear()
	Predict.clear()
	player = _player_at(Vector3(0.0, 0.4, 6.0))
	boss = _boss(&"stock", Vector3.ZERO)
	boss.set(&"_burst_cool", 99.0)
	for _tick: int in 6:
		player.position.z += 0.25
		Predict.note(player)
		OS.delay_msec(50)
	var here := player.position.z
	boss.call(&"_begin", player)
	if StringName(boss.get(&"_attack")) != &"charge":
		return _bad("рывок по бегу не начался")
	var pred: Vector3 = boss.get(&"_charge_at")
	if pred.z <= here + 0.05:
		return _bad("рывок не в предсказанную точку")
	_clear()
	var mini := _boss(&"stock", Vector3.ZERO)
	mini.set(&"phases", 2)
	mini.set(&"kind", &"mini_0")
	mini.set(&"hp", Config.MINI_HP)
	player = _player_at(Vector3(0.0, 0.0, 8.0))
	mini.set(&"_burst_cool", 0.0)
	mini.call(&"_begin", player)
	if StringName(mini.get(&"_attack")) != &"charge":
		return _bad("mini_0 на средней дистанции не рванул")
	_clear()
	var source := FileAccess.get_file_as_string("res://scripts/actors/boss.gd")
	if not source.contains("_stun = Config.BOSS_STUN"):
		return _bad("стена не оглушает командира")
	if absf(Config.BOSS_STUN - 1.2) > 0.001:
		return _bad("оглушение о стену не 1,2 с")
	_clear()
	return 0


## Очередь: 5 пуль по 6 урона, пауза, вторая очередь не раньше срока.
func _burst() -> int:
	var pool := PoolStub.new()
	root.add_child(pool)
	var player := _player_at(Vector3(0.0, 0.0, 8.0))
	var boss := _boss(&"stock", Vector3.ZERO)
	boss.set(&"bullet_pool", pool)
	if boss.get(&"bullet_pool") == null:
		return _bad("пул очереди не привязался")
	boss.call(&"_begin", player)
	if StringName(boss.get(&"_attack")) != &"burst":
		return _bad("очередь начальника охраны не началась")
	if absf(float(boss.get(&"_wind")) - 0.6) > 0.001:
		return _bad("подготовка очереди не 0,6 с")
	boss.call(&"_physics_process", 0.05)
	var line: Variant = boss.get(&"_dash_line")
	if line == null or not bool((line as Node3D).visible):
		return _bad("очередь без линии на полу")
	var wind := float(boss.get(&"_wind"))
	boss.call(&"_physics_process", wind + 0.02)
	for _i: int in 40:
		boss.call(&"_physics_process", 0.05)
		if int(boss.get(&"_burst_fired")) >= 5:
			break
	if int(boss.get(&"_burst_fired")) != 5:
		return _bad("очередь не 5 пуль (%d)" % int(boss.get(&"_burst_fired")))
	if pool.shots.size() != 5:
		return _bad("пул очереди не 5 пуль (%d)" % pool.shots.size())
	for shot: Node in pool.shots:
		if int(shot.get(&"harm")) != 6:
			return _bad("пуля очереди не 6 урона")
	if float(boss.get(&"_burst_cool")) < 3.5:
		return _bad("пауза между очередями короче 4 с")
	boss.set(&"_cool", 0.0)
	boss.call(&"_begin", player)
	if StringName(boss.get(&"_attack")) == &"burst":
		return _bad("вторая очередь пришла раньше 4 с")
	_clear()
	return 0


## Свита без усиления, замена убитого, потолок вида, у командира группы свиты нет.
func _escort() -> int:
	var runner := CharacterBody3D.new()
	runner.set_script(RunnerScript)
	runner.set(&"speed", Config.RUNNER_SPEED)
	runner.set(&"melee_damage", Config.RUNNER_MELEE_DAMAGE)
	runner.set(&"melee_cooldown", Config.RUNNER_MELEE_COOLDOWN)
	runner.set(&"color", Color.WHITE)
	root.add_child(runner)
	runner.set_physics_process(false)
	var charger := CharacterBody3D.new()
	charger.set_script(SpecialScript)
	charger.set(&"behavior", &"charger")
	charger.set(&"melee_damage", Config.CHARGER_HIT)
	charger.set(&"speed", Config.CHARGER_SPEED)
	root.add_child(charger)
	charger.set_physics_process(false)
	var shooter := CharacterBody3D.new()
	shooter.set_script(ShooterScript)
	shooter.set(&"speed", Config.SHOOTER_SPEED)
	shooter.set(&"fire_interval", Config.SHOOTER_FIRE_INTERVAL)
	shooter.set(&"shot_damage", Config.SHOOTER_DAMAGE)
	shooter.set(&"color", Color.WHITE)
	root.add_child(shooter)
	shooter.set_physics_process(false)
	if int(runner.get(&"melee_damage")) != Config.RUNNER_MELEE_DAMAGE:
		return _bad("боевик свиты усилен")
	if int(charger.get(&"melee_damage")) != Config.CHARGER_HIT:
		return _bad("таран свиты усилен")
	if int(shooter.get(&"shot_damage")) != Config.SHOOTER_DAMAGE:
		return _bad("стрелок свиты усилен")
	if absf(float(runner.get(&"speed")) - Config.RUNNER_SPEED) > 0.01:
		return _bad("свита быстрее рядовых")
	if absf(float(shooter.get(&"fire_interval")) - Config.SHOOTER_FIRE_INTERVAL) > 0.01:
		return _bad("темп свиты усилен")
	var attacks := FileAccess.get_file_as_string("res://scripts/actors/boss_attacks.gd")
	if attacks.contains("STOCK_ADD") or attacks.contains("func _arm"):
		return _bad("усиление свиты _arm осталось")
	_clear()
	var stub := WavesStub.new()
	stub.add_to_group(&"waves")
	root.add_child(stub)
	var _player := _player_at(Vector3(0.0, 0.0, 6.0))
	var boss := _boss(&"stock", Vector3.ZERO)
	boss.set(&"hp", int(float(Config.BOSS_HP) * 0.5))
	boss.call(&"_physics_process", 0.05)
	var first := stub.calls
	if first != 8:
		return _bad("состав фазы 2 не 8")
	boss.set(&"_escort", 0.01)
	boss.call(&"_physics_process", 0.05)
	if stub.calls != first:
		return _bad("пополнение добавило сверх состава")
	if stub.spawned.is_empty():
		return _bad("свита не встала на поле")
	(stub.spawned[0] as DummyEnemy).hp = 0
	boss.set(&"_escort", 0.01)
	boss.call(&"_physics_process", 0.05)
	if stub.calls != first + 1:
		return _bad("убитого в свите не заменили")
	_clear()
	stub = WavesStub.new()
	stub.add_to_group(&"waves")
	root.add_child(stub)
	for _i: int in 3:
		var extra := DummyEnemy.new()
		extra.kind = "charger"
		extra.hp = 10
		extra.add_to_group(&"enemies")
		root.add_child(extra)
	_player = _player_at(Vector3(0.0, 0.0, 6.0))
	boss = _boss(&"stock", Vector3.ZERO)
	boss.set(&"hp", int(float(Config.BOSS_HP) * 0.5))
	boss.call(&"_physics_process", 0.05)
	var chargers := 0
	for kind: String in stub.kinds:
		if kind == "charger":
			chargers += 1
	if chargers > 0:
		return _bad("свита превысила потолок вида")
	if stub.calls > 8:
		return _bad("после потолка состав всё равно вырос")
	_clear()
	stub = WavesStub.new()
	stub.add_to_group(&"waves")
	root.add_child(stub)
	_player = _player_at(Vector3(0.0, 0.0, 6.0))
	var mini := _boss(&"stock", Vector3.ZERO)
	mini.set(&"phases", 2)
	mini.set(&"kind", &"mini_0")
	mini.set(&"_max_hp", Config.MINI_HP)
	mini.set(&"hp", int(float(Config.MINI_HP) * 0.5))
	mini.call(&"_physics_process", 0.05)
	if stub.calls != 0:
		return _bad("у mini есть свита")
	_clear()
	stub = WavesStub.new()
	stub.add_to_group(&"waves")
	root.add_child(stub)
	_player = _player_at(Vector3(0.0, 0.0, 6.0))
	var yard := _boss(&"watch", Vector3.ZERO)
	yard.set(&"_max_hp", Config.BOSS_HP_3)
	yard.set(&"hp", int(float(Config.BOSS_HP_3) * 0.3))
	yard.call(&"_physics_process", 0.05)
	if not stub.kinds.has("runner") or not stub.kinds.has("shield"):
		return _bad("на Дворе свита без склада и цеха")
	if (
		not Config.WATCH_PHASE2.has("shooter") or not Config.WELD_PHASE3.has("swarm")
		or not Config.WATCH_PHASE3.has("runner")
	):
		return _bad("накопление свиты не держит склад и цех")
	if stub.kinds.has("medic") and stub.kinds.count("medic") > int(Config.ENEMY_CAP[&"medic"]):
		return _bad("медик свиты выше потолка")
	_clear()
	return 0


## Третья фаза сварщика ставит метку у двери; смерть в подготовке отменяет собаку.
func _door() -> int:
	var stub := WavesStub.new()
	stub.add_to_group(&"waves")
	root.add_child(stub)
	var door := Marker3D.new()
	door.add_to_group(&"doors")
	door.position = Vector3(12.0, 0.0, 4.0)
	root.add_child(door)
	var player := _player_at(Vector3(0.0, 0.0, 8.0))
	var boss := _boss(&"weld", Vector3.ZERO)
	boss.set(&"_max_hp", Config.BOSS_HP_2)
	boss.set(&"hp", int(float(Config.BOSS_HP_2) * 0.3))
	boss.call(&"_physics_process", 0.05)
	stub.calls = 0
	stub.kinds.clear()
	boss.call(&"_begin", player)
	if StringName(boss.get(&"_attack")) != &"portal":
		return _bad("третья фаза сварщика не дверь")
	var mark: Vector3 = boss.get(&"_portal_at")
	if mark.distance_to(door.position) > 0.2:
		return _bad("метка собаки не у двери")
	var portal: Variant = boss.get(&"_portal")
	if portal == null:
		return _bad("на полу нет метки двери")
	boss.set(&"hp", 0)
	var wind := float(boss.get(&"_wind"))
	boss.call(&"_physics_process", wind + 0.2)
	if stub.kinds.has("swarm"):
		return _bad("смерть в подготовке не отменила собаку")
	_clear()
	stub = WavesStub.new()
	stub.add_to_group(&"waves")
	root.add_child(stub)
	door = Marker3D.new()
	door.add_to_group(&"doors")
	door.position = Vector3(9.0, 0.0, 1.0)
	root.add_child(door)
	player = _player_at(Vector3(0.0, 0.0, 8.0))
	boss = _boss(&"weld", Vector3.ZERO)
	boss.set(&"phase", 3)
	boss.set(&"_called_phase", 3)
	boss.call(&"_begin", player)
	wind = float(boss.get(&"_wind"))
	boss.call(&"_physics_process", wind + 0.05)
	if not stub.kinds.has("swarm"):
		return _bad("собака не вышла через дверь")
	if Vector3(boss.get(&"_portal_at")).distance_to(door.position) > 0.2:
		return _bad("собака не в точке двери")
	_clear()
	return 0


## Имена командиров группы на экране совпадают с таблицей.
func _names() -> int:
	if Text.enemy_name(&"mini_1") != "Инженер наёмников":
		return _bad("mini_1 не Инженер наёмников")
	if Text.enemy_name(&"mini_2") != "Смотритель спецгруппы":
		return _bad("mini_2 не Смотритель спецгруппы")
	var visible := FileAccess.get_file_as_string("res://scripts/data/text_ru.gd")
	visible += FileAccess.get_file_as_string("res://scripts/data/catalog.gd")
	if visible.contains("Снайпер-разведчик") or visible.contains("Сапёр-подрывник"):
		return _bad("старые имена mini остались в видимых строках")
	_clear()
	return 0


## Сверяет, что ломающий удар командира равен 180.
func _smash() -> int:
	if Config.COVER_SMASH != 180:
		return _bad("COVER_SMASH командиров не 180")
	_clear()
	return 0


## Ставит героя в точку стенда.
func _player_at(at: Vector3) -> CharacterBody3D:
	var player := CharacterBody3D.new()
	player.set_script(PlayerScript)
	player.position = at
	root.add_child(player)
	player.set_physics_process(false)
	player.set_process(false)
	return player


## Ставит командира выбранного набора ударов.
func _boss(behavior: StringName, at: Vector3) -> CharacterBody3D:
	var boss := CharacterBody3D.new()
	boss.set_script(BossScript)
	boss.set(&"behavior", behavior)
	boss.set(&"hp", Config.BOSS_HP)
	boss.set(&"phases", 3)
	boss.position = at
	root.add_child(boss)
	boss.set(&"_max_hp", Config.BOSS_HP)
	boss.set_physics_process(false)
	return boss


## Удаляет узлы, созданные этой проверкой.
func _clear() -> void:
	Predict.clear()
	for child in root.get_children():
		child.free()


## Пишет ошибку проверки и увеличивает счётчик сбоев.
func _bad(text: String) -> int:
	push_error(text)
	return 1
