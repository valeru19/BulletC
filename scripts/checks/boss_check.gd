## Громила ходит по дуге, вторая фаза зовёт свиту, сварщик на замахе не стоит.
## Док: docs/DESIGN_BIBLE.md › 8. Боссы. Проверка, в игру не входит
## Путеводитель: docs/CODE_GUIDE.md.
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const BossScript := preload("res://scripts/actors/boss.gd")
const PlayerScript := preload("res://scripts/actors/player.gd")
const RunnerScript := preload("res://scripts/actors/enemy_runner.gd")
const SpecialScript := preload("res://scripts/actors/enemy_special.gd")
const ShooterScript := preload("res://scripts/actors/enemy_shooter.gd")


class WavesStub:
	extends Node
	var calls: int = 0
	var kinds: Array[String] = []


	func spawn_extra(kind: String, _at: Vector3) -> void:
		calls += 1
		kinds.append(kind)


func _process(_delta: float) -> bool:
	var bad := 0
	bad += _orbit()
	bad += _phase()
	bad += _weld()
	bad += _rubble()
	bad += _hit()
	bad += _bite()
	print("BOSS bad=%d" % bad)
	if bad > 0:
		push_error("карточки боссов разошлись")
		quit(1)
		return true
	print("BOSS_EXIT 0")
	quit(0)
	return true


func _orbit() -> int:
	var player := _player(Vector3(0.0, 0.0, 7.0))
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


func _phase() -> int:
	var stub := WavesStub.new()
	stub.add_to_group(&"waves")
	root.add_child(stub)
	var player := _player(Vector3(0.0, 0.0, 6.0))
	var boss := _boss(&"stock", Vector3.ZERO)
	boss.set(&"hp", int(float(Config.BOSS_HP) * 0.5))
	boss.call(&"_physics_process", 0.05)
	if stub.calls != Config.STOCK_PHASE2.size():
		return _bad("вторая фаза громилы не позвала свиту")
	var pack := stub.kinds.has("charger") and stub.kinds.has("swarm")
	if not pack or not stub.kinds.has("shooter"):
		return _bad("свита громилы осталась из одних налётчиков")
	_clear()
	return 0


func _weld() -> int:
	var player := _player(Vector3(0.0, 0.0, 8.0))
	var boss := _boss(&"weld", Vector3.ZERO)
	boss.call(&"_begin", player)
	if StringName(boss.get(&"_attack")) != &"shot":
		return _bad("сварщик не начал шквал")
	boss.call(&"_physics_process", 0.05)
	if Vector2(boss.velocity.x, boss.velocity.z).length() < 0.2:
		return _bad("сварщик стоит на замахе шквала")
	_clear()
	return 0


func _rubble() -> int:
	var player := _player(Vector3(0.0, 0.0, 8.0))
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


func _hit() -> int:
	var player := _player(Vector3(0.0, 0.0, 2.0))
	var boss := _boss(&"stock", Vector3.ZERO)
	boss.call(&"_begin", player)
	var wind := float(boss.get(&"_wind"))
	boss.call(&"_physics_process", wind + 0.05)
	if int(player.get(&"hp")) >= Config.PLAYER_MAX_HP:
		return _bad("удар в зоне замаха не снял здоровье")
	_clear()
	player = _player(Vector3(0.0, 0.0, 8.0))
	boss = _boss(&"stock", Vector3.ZERO)
	boss.call(&"_begin", player)
	player.position = Vector3(6.0, 0.0, 8.0)
	wind = float(boss.get(&"_wind"))
	boss.call(&"_physics_process", wind + 0.05)
	for _step: int in 8:
		boss.call(&"_physics_process", 0.1)
	if int(player.get(&"hp")) < Config.PLAYER_MAX_HP:
		return _bad("таран достал игрока вне коридора")
	_clear()
	player = _player(Vector3(0.0, 0.0, 8.0))
	boss = _boss(&"weld", Vector3.ZERO)
	boss.call(&"_begin", player)
	wind = float(boss.get(&"_wind"))
	boss.call(&"_physics_process", wind + 0.05)
	boss.call(&"_physics_process", 0.1)
	if int(player.get(&"hp")) >= Config.PLAYER_MAX_HP:
		return _bad("шквал без пула пуль не снял здоровье")
	_clear()
	return 0


func _bite() -> int:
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
	var boss := _boss(&"stock", Vector3(20.0, 0.0, 20.0))
	boss.call(&"_arm", runner)
	boss.call(&"_arm", charger)
	boss.call(&"_arm", shooter)
	var runner_hit := int(round(float(Config.RUNNER_MELEE_DAMAGE) * Config.STOCK_ADD_HARM))
	var charger_hit := int(round(float(Config.CHARGER_HIT) * Config.STOCK_ADD_HARM))
	var shot_hit := int(round(float(Config.SHOOTER_DAMAGE) * Config.STOCK_ADD_HARM))
	if int(runner.get(&"melee_damage")) != runner_hit:
		return _bad("налётчик свиты бьёт как рядовой")
	if int(charger.get(&"melee_damage")) != charger_hit:
		return _bad("таран свиты бьёт как рядовой")
	if int(shooter.get(&"shot_damage")) != shot_hit:
		return _bad("стрелок свиты бьёт как рядовой")
	if float(runner.get(&"speed")) < Config.RUNNER_SPEED * Config.STOCK_ADD_PACE - 0.01:
		return _bad("свита не быстрее рядовых")
	_clear()
	return 0


func _player(at: Vector3) -> CharacterBody3D:
	var player := CharacterBody3D.new()
	player.set_script(PlayerScript)
	player.position = at
	root.add_child(player)
	player.set_physics_process(false)
	player.set_process(false)
	return player


func _boss(behavior: StringName, at: Vector3) -> CharacterBody3D:
	var boss := CharacterBody3D.new()
	boss.set_script(BossScript)
	boss.set(&"behavior", behavior)
	boss.set(&"hp", Config.BOSS_HP)
	boss.set(&"phases", 3)
	boss.position = at
	root.add_child(boss)
	boss.set_physics_process(false)
	return boss


func _clear() -> void:
	for child in root.get_children():
		child.free()


func _bad(text: String) -> int:
	push_error(text)
	return 1
