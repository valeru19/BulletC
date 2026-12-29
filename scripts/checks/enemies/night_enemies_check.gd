## Три ночных случая: темнота, луч патруля, выстрел.
## Проверка, в игру не входит. Читает night.gd, catalog.gd.
## Док: docs/GLOSSARY.md; docs/CODE_GUIDE.md
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")
## Подключает night.gd.
const NightScript := preload("res://scripts/world/night/night.gd")

## Собранный мир.
var _world: Node3D
## Ночной режим стенда.
var _night: Node
## Герой стенда.
var _player: CharacterBody3D
## Служебное поле стенда проверки.
var _shooter: CharacterBody3D
## Служебное поле стенда проверки.
var _runner: CharacterBody3D
## Служебное поле стенда проверки.
var _sniper: CharacterBody3D
## Шаг прогона.
var _phase := 0
## Накопленное время.
var _acc := 0.0
## Журнал.
var _log: PackedStringArray = PackedStringArray()
## Служебное поле стенда проверки.
var _seen: Dictionary = { }
## Число ошибок.
var _bad := 0
## Выстрел стенда.
var _shot := false


## Крутит три ночных случая и печатает итог.
func _process(delta: float) -> bool:
	if _phase == 0:
		_build()
		Engine.time_scale = 8.0
		_phase = 1
		_setup_a()
		return false
	_acc += delta
	if _phase == 1:
		_sample("a")
		if not _shot and _acc >= 0.2:
			_shot = true
		if _acc >= 60.0:
			_judge_a()
			_acc = 0.0
			_log.clear()
			_seen.clear()
			_setup_b()
			_phase = 2
		return false
	if _phase == 2:
		_sample("b")
		if _acc >= 60.0:
			_judge_b()
			_acc = 0.0
			_log.clear()
			_seen.clear()
			_shot = false
			_setup_c()
			_phase = 3
		return false
	if _phase == 3:
		if not _shot and _acc >= 1.0:
			_night.call(&"hear_shot", _player.global_position)
			_shot = true
			print("t=1.0 event=shot")
		_sample("c")
		if _acc >= 60.0:
			_judge_c()
			Engine.time_scale = 1.0
			print("NIGHT_ENEMIES bad=%d events=%d" % [_bad, _log.size()])
			for line: String in _log:
				print(line)
			if _bad != 0:
				push_error("ночные враги разошлись с правилами")
				quit(1)
				return true
			print("NIGHT_ENEMIES_EXIT 0")
			quit(0)
			return true
	return false


## Ставит мир, ночь, героя и три тела.
func _build() -> void:
	_world = Node3D.new()
	root.add_child(_world)
	_night = Node.new()
	_night.set_script(NightScript)
	_world.add_child(_night)
	_night.set(&"test_on", true)
	_night.set(&"room_lit", false)
	_night.set(&"lamp_on", false)
	_night.set(&"battery", Config.FLASHLIGHT_BATTERY)
	_player = CharacterBody3D.new()
	_player.add_to_group(&"player")
	_player.collision_layer = Config.LAYER_PLAYER
	_player.collision_mask = 0
	_world.add_child(_player)
	_player.global_position = Vector3(0.0, 0.9, 0.0)
	_player.set_physics_process(false)
	_player.set_process(false)
	_shooter = _spawn(&"shooter")
	_runner = _spawn(&"runner")
	_sniper = _spawn(&"sniper")


## Создаёт тело вида по карточке catalog.gd и ставит его в мир проверки.
func _spawn(kind: StringName) -> CharacterBody3D:
	var row: Dictionary = Catalog.enemies()[kind]
	var body := CharacterBody3D.new()
	body.set_script(row["script"])
	body.set(&"kind", kind)
	if row.has("behavior"):
		body.set(&"behavior", row["behavior"])
	_world.add_child(body)
	body.set_process(false)
	body.set_physics_process(false)
	return body


## Темнота, луч выключен, тела далеко.
func _setup_a() -> void:
	_night.set(&"lamp_on", false)
	_player.global_position = Vector3(0.0, 0.9, 0.0)
	_player.look_at(Vector3(0.0, 0.9, 4.0), Vector3.UP)
	_place(_shooter, Vector3(0.0, 0.9, -16.0), Vector3(0.0, 0.9, -20.0))
	_place(_runner, Vector3(4.0, 0.9, -16.0), Vector3(4.0, 0.9, -20.0))
	_place(_sniper, Vector3(-4.0, 0.9, -16.0), Vector3(-4.0, 0.9, -20.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	_shooter.set(&"night_alert", false)
	_night.call(&"arm_patrol", _shooter, rng)
	_shooter.set(
		&"patrol_points",
		[Vector3(-2.0, 0.9, -16.0), Vector3(2.0, 0.9, -16.5), Vector3(0.0, 0.9, -17.0)],
	)


## Луч включён, стрелок смотрит на героя.
func _setup_b() -> void:
	_night.set(&"lamp_on", true)
	_player.global_position = Vector3(0.0, 0.9, 0.0)
	_player.look_at(Vector3(0.0, 0.9, 4.0), Vector3.UP)
	_place(_shooter, Vector3(0.0, 0.9, -8.0), Vector3(0.0, 0.9, 0.0))
	_place(_runner, Vector3(6.0, 0.9, -16.0), Vector3(6.0, 0.9, -20.0))
	_place(_sniper, Vector3(-6.0, 0.9, -16.0), Vector3(-6.0, 0.9, -20.0))
	_shooter.set(&"night_alert", false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	_night.call(&"arm_patrol", _shooter, rng)
	_shooter.set(&"patrol_points", [Vector3(0.0, 0.9, -8.0), Vector3(0.2, 0.9, -8.2)])


## Темнота, тела ближе, затем выстрел.
func _setup_c() -> void:
	_night.set(&"lamp_on", false)
	_player.global_position = Vector3(0.0, 0.9, 0.0)
	_place(_shooter, Vector3(0.0, 0.9, -8.0), Vector3(0.0, 0.9, -12.0))
	_place(_runner, Vector3(2.0, 0.9, -8.0), Vector3(2.0, 0.9, -12.0))
	_place(_sniper, Vector3(-8.0, 0.9, -16.0), Vector3(-8.0, 0.9, -20.0))
	_night.call(&"_set_flag", _shooter, &"night_alert", false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	_night.call(&"arm_patrol", _shooter, rng)
	_shooter.set_meta(&"patrol_points", [Vector3(-1.0, 0.9, -8.0), Vector3(1.0, 0.9, -8.5)])
	_shooter.set(&"patrol_points", _shooter.get_meta(&"patrol_points"))


## Ставит тело в точку и разворачивает к точке взгляда.
func _place(body: CharacterBody3D, at: Vector3, look: Vector3) -> void:
	body.global_position = at
	if at.distance_squared_to(look) > 0.01:
		body.look_at(look, Vector3.UP)


## Пишет, кто из тел обнаружил героя.
func _sample(tag: String) -> void:
	_night.set(&"_player", _player)
	for pack: Array in [[_shooter, "shooter"], [_runner, "runner"], [_sniper, "sniper"]]:
		var body: CharacterBody3D = pack[0]
		var name: String = pack[1]
		var reason := String(_night.call(&"detect_reason", body, _player))
		var key := "%s:%s" % [tag, name]
		if reason != "" and not bool(_seen.get(key, false)):
			_seen[key] = true
			var line := "t=%.1f scene=%s who=%s reason=%s patrol=%s" % [
				_acc,
				tag,
				name,
				reason,
				str(_night.call(&"on_patrol", body)),
			]
			_log.append(line)
			print(line)
	if bool(_night.call(&"on_patrol", _shooter)) and (_phase != 3 or _shot):
		_night.call(&"tick_night", _shooter, _player, Config.PATROL_SPEED)
	_night.call(&"_paint_enemies")


## В темноте стрелок и боевик не замечают; снайпер замечает; конус патруля включён.
func _judge_a() -> void:
	if bool(_seen.get("a:shooter", false)) or bool(_seen.get("a:runner", false)):
		_fail("в темноте без ПНВ обнаружили")
	if not bool(_seen.get("a:sniper", false)):
		_fail("ПНВ не обнаружил")
	else:
		print("ok a sniper nvg")
	var lamp := _shooter.get_node_or_null("PatrolLamp") as SpotLight3D
	if lamp != null and not lamp.visible and bool(_night.call(&"on_patrol", _shooter)):
		_fail("конус патруля выключен в патруле")


## Патруль замечает героя по лучу, конус гаснет.
func _judge_b() -> void:
	if not bool(_seen.get("b:shooter", false)):
		_fail("патруль не заметил по лучу")
		return
	var hit := false
	for line: String in _log:
		if line.contains("who=shooter") and line.contains("reason=ray"):
			hit = true
	if not hit:
		_fail("патруль не по лучу")
	if bool(_night.call(&"on_patrol", _shooter)):
		_fail("конус не погас после обнаружения")
	var lamp := _shooter.get_node_or_null("PatrolLamp") as SpotLight3D
	if lamp != null and lamp.visible:
		_fail("свет патруля после обнаружения")


## Выстрел даёт слух.
func _judge_c() -> void:
	var noise := false
	for line: String in _log:
		if line.contains("reason=noise"):
			noise = true
	if not noise:
		_fail("выстрел не дал слух")


## Пишет ошибку проверки и увеличивает счётчик сбоев.
func _fail(why: String) -> void:
	push_error(why)
	_bad += 1
