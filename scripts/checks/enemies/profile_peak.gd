## Профиль кадра: 20, 30, 40 и 50 живых тел, 6 с после прогрева.
## Проверка, в игру не входит. Читает tactics.gd, catalog.gd, sound.gd.
## Док: docs/AUDIT_F_G_H.md › P1
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")
## Подключает tactics.gd.
const TacticsScript := preload("res://scripts/world/tactics/tactics.gd")
## Подключает predict.gd (упреждение хода игрока).
const Predict := preload("res://scripts/actors/enemies/core/predict.gd")
## Подключает steer.gd (ход и взгляд противника).
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")
## Подключает effects.gd.
const EffectsScript := preload("res://scripts/fx/effects.gd")
## Подключает sound.gd.
const SoundScript := preload("res://scripts/fx/sound.gd")
## Подключает pool.gd.
const PoolScript := preload("res://scripts/combat/pool.gd")
## Подключает bullet.gd.
const BulletScript := preload("res://scripts/combat/bullet.gd")
## Подключает cover.gd.
const CoverScript := preload("res://scripts/world/cover/cover.gd")
## Подключает player.gd.
const PlayerScript := preload("res://scripts/actors/player.gd")
## Подключает door.gd.
const DoorScript := preload("res://scripts/world/room/door.gd")
## Подключает room_bench.gd.
const PeakRoom := preload("res://scripts/world/room/room_bench.gd")
## Подключает cover_fade.gd.
const FadeScript := preload("res://scripts/world/cover/cover_fade.gd")

## Служебное поле стенда проверки.
const MIX: Array[StringName] = [
	&"runner",
	&"runner",
	&"runner",
	&"shooter",
	&"shooter",
	&"heavy",
	&"shield",
	&"grenadier",
	&"medic",
	&"sniper",
	&"sapper",
	&"saboteur",
	&"summoner",
	&"charger",
	&"swarm",
	&"swarm",
]

## Служебное поле стенда проверки.
const SIZES: Array[int] = [20, 30, 40, 50]
## Служебное поле стенда проверки.
const FORMS: Array[StringName] = [&"ring", &"maze", &"cross"]
## Постоянная проверки: миллисекунды.
const RUN_MS: int = 6000
## Постоянная проверки: миллисекунды.
const WARM_MS: int = 800

## Служебное поле стенда проверки.
var _si := 0
## Служебное поле стенда проверки.
var _cases: Array = []
## Служебное поле стенда проверки.
var _built := false
## Прогон начат.
var _started := 0
## Служебное поле стенда проверки.
var _angle := 0.0
## Герой стенда.
var _player: CharacterBody3D
## Тактика стенда.
var _tactics: Node
## Собранный мир.
var _world: Node3D
## Склад пуль стенда.
var _pool: Node
## Служебное поле стенда проверки.
var _sound: Node
## Тела противника.
var _bodies: Array[Node] = []
## Служебное поле стенда проверки.
var _physics: Array[float] = []
## Служебное поле стенда проверки.
var _cpu: Array[float] = []
## Миллисекунды.
var _proc_ms: Array[float] = []
## Служебное поле стенда проверки.
var _tick: Array[float] = []
## Накопленное время.
var _parts_acc: Dictionary = { }
## Счётчик.
var _parts_n := 0
## Служебное поле стенда проверки.
var _gap := false


## Крутит случаи 20/30/40/50 тел, печатает профиль, выходит.
func _process(delta: float) -> bool:
	if _gap:
		_gap = false
		return false
	if not _built:
		if _cases.is_empty():
			for form: StringName in FORMS:
				for n: int in SIZES:
					_cases.append({ "form": form, "n": n, "hard": false })
			_cases.append({ "form": &"ring", "n": int(Config.ROOM_BODIES[2]), "hard": true })
		if _si >= _cases.size():
			print("PROFILE_PEAK_EXIT 0")
			quit(0)
			return true
		_build(_cases[_si])
		_built = true
		_started = Time.get_ticks_msec()
		return false
	_drive(delta)
	var now := Time.get_ticks_msec()
	if now - _started < WARM_MS:
		return false
	var phys := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	var proc := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	_physics.append(phys)
	_proc_ms.append(proc)
	_cpu.append(phys + proc)
	if _tactics != null:
		_tick.append(float(_tactics.get(&"last_tick_ms")))
		_add_parts(_tactics.get(&"last_parts"))
	if now - _started < RUN_MS:
		return false
	_report(_cases[_si])
	_teardown()
	_si += 1
	_built = false
	return false


## Ставит героя и n тел выбранной формы.
func _build(case: Dictionary) -> void:
	var goal := int(case.get("n", 20))
	var form := StringName(case.get("form", &"ring"))
	_physics.clear()
	_cpu.clear()
	_proc_ms.clear()
	_tick.clear()
	_parts_acc.clear()
	_parts_n = 0
	_bodies.clear()
	_world = Node3D.new()
	_world.name = "ProfilePeak"
	root.add_child(_world)
	current_scene = _world
	var layout: Dictionary = PeakRoom.make(form)
	var room: Dictionary = PeakRoom.stamp(_world, layout, true)
	_tactics = Node.new()
	_tactics.set_script(TacticsScript)
	_world.add_child(_tactics)
	_tactics.call(&"bind", layout)
	_player = CharacterBody3D.new()
	_player.set_script(PlayerScript)
	_player.add_to_group(&"player")
	_world.add_child(_player)
	_player.set_physics_process(false)
	_player.set_process(false)
	var weapon := _player.get_node_or_null("Weapon")
	if weapon != null:
		weapon.set_physics_process(false)
		weapon.set_process(false)
	_player.hp = 4000
	_tactics.call(&"set_player", _player)
	var cam := Camera3D.new()
	cam.add_to_group(&"camera")
	_world.add_child(cam)
	cam.position = Vector3(0.0, 18.0, 12.0)
	cam.look_at(Vector3.ZERO)
	var effects := Node.new()
	effects.set_script(EffectsScript)
	_world.add_child(effects)
	_sound = Node.new()
	_sound.set_script(SoundScript)
	_world.add_child(_sound)
	_pool = Node.new()
	_pool.set_script(PoolScript)
	_world.add_child(_pool)
	_pool.call(&"setup", Config.BULLET_POOL_LIMIT, _make_bullet.bind(_pool))
	var pads: Array[Vector3] = PeakRoom.pads(layout, goal)
	for index: int in goal:
		var kind: StringName = MIX[index % MIX.size()]
		_spawn(kind, pads[index % pads.size()])
		if _tactics != null and _bodies.size() > 0:
			_tactics.call(&"register_body", _bodies[_bodies.size() - 1])
	print(
		"PROFILE start form=%s n=%d live=%d walls=%d kits=%d hazards=%d hard=%s"
		% [
			String(form),
			goal,
			_bodies.size(),
			int(room.get("walls", 0)),
			int(room.get("kits", 0)),
			int(room.get("hazards", 0)),
			str(bool(case.get("hard", false))),
		]
	)


## Ведёт героя по кругу.
func _drive(delta: float) -> void:
	_angle += delta * 0.9
	var speed := 4.2
	_player.velocity = Vector3(-sin(_angle) * speed, 0.0, cos(_angle) * speed)
	_player.global_position = Vector3(cos(_angle) * 5.0, 0.9, sin(_angle) * 5.0)
	if _player.hp < 200:
		_player.hp = 4000


## Копит доли времени кадра по частям.
func _add_parts(raw: Variant) -> void:
	if not (raw is Dictionary):
		return
	_parts_n += 1
	var row: Dictionary = raw
	for key: Variant in row.keys():
		_parts_acc[key] = float(_parts_acc.get(key, 0.0)) + float(row[key])


## Печатает среднее и хвост процессора и физики.
func _report(case: Dictionary) -> void:
	var n := int(case.get("n", 0))
	var form := String(case.get("form", &""))
	var cpu := _avg(_cpu)
	print(
		(
			"PROFILE form=%s n=%d hard=%s frames=%d live=%d "
			+ "phys_mean=%.2f phys_p95=%.2f phys_max=%.2f "
			+ "cpu_mean=%.2f cpu_p95=%.2f process_mean=%.2f tactics_mean=%.3f"
		)
		% [
			form,
			n,
			str(bool(case.get("hard", false))),
			_physics.size(),
			_bodies.size(),
			_avg(_physics),
			_pct(_physics, 0.95),
			_maxv(_physics),
			cpu,
			_pct(_cpu, 0.95),
			_avg(_proc_ms),
			_avg(_tick),
		]
	)
	var t0 := Time.get_ticks_usec()
	for body: Node in _bodies:
		if not is_instance_valid(body):
			continue
		if body is CharacterBody3D:
			Steer.apart(body as CharacterBody3D)
	var apart_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	for body: Node in _bodies:
		if not is_instance_valid(body) or _player == null:
			continue
		Predict.point(body, _player, Config.LEAD_RUNNER, body.get_instance_id())
	var pred_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	for body: Node in _bodies:
		if not is_instance_valid(body):
			continue
		if body is Node3D:
			Steer.sees(body as Node3D, _player.global_position)
	var sees_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	var fade := _world.get_tree().get_first_node_in_group(&"cover_fade")
	if fade != null and fade.has_method(&"scan_now"):
		fade.call(&"scan_now")
	var fade_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	var pairs := int(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS))
	print(
		"PROFILE article apart_ms=%.3f predict_ms=%.3f sees_ms=%.3f fade_ms=%.3f pairs=%d"
		% [apart_ms, pred_ms, sees_ms, fade_ms, pairs]
	)
	if _parts_n > 0:
		print(
			"PROFILE tactics prune=%.3f slots=%.3f fire=%.3f tokens=%.3f paths=%.3f"
			% [
				float(_parts_acc.get("prune", 0.0)) / float(_parts_n),
				float(_parts_acc.get("slots", 0.0)) / float(_parts_n),
				float(_parts_acc.get("fire", 0.0)) / float(_parts_n),
				float(_parts_acc.get("tokens", 0.0)) / float(_parts_n),
				float(_parts_acc.get("paths", 0.0)) / float(_parts_n),
			]
		)
	print(
		"PROFILE share phys=%.0f%% process=%.0f%% tactics=%.0f%%"
		% [
			100.0 * _avg(_physics) / maxf(cpu, 0.001),
			100.0 * _avg(_proc_ms) / maxf(cpu, 0.001),
			100.0 * _avg(_tick) / maxf(cpu, 0.001),
		]
	)


## Глушит звук и снимает тела случая.
func _teardown() -> void:
	if _sound != null and is_instance_valid(_sound) and _sound.has_method(&"shutdown"):
		_sound.call(&"shutdown")
	for body: Node in _bodies:
		if is_instance_valid(body):
			body.free()
	_bodies.clear()
	if is_instance_valid(_world):
		_world.free()
	_world = null
	_tactics = null
	_player = null
	_pool = null
	_sound = null
	_gap = true


## Создаёт тело вида по карточке catalog.gd и ставит его в мир проверки.
func _spawn(kind: StringName, at: Vector3) -> void:
	var row: Dictionary = Catalog.enemies()[kind]
	var body := CharacterBody3D.new()
	body.set_script(row["script"])
	body.set(&"kind", kind)
	body.set(&"hp", int(row["hp"]))
	body.set(&"speed", float(row["speed"]))
	body.set(&"color", row["color"])
	if row.has("behavior"):
		body.set(&"behavior", row["behavior"])
	if row.has("hunt_speed"):
		body.set(&"hunt_speed", float(row["hunt_speed"]))
	if row.has("melee_damage"):
		body.set(&"melee_damage", int(row["melee_damage"]))
		body.set(&"melee_range", float(row["melee_range"]))
		body.set(&"melee_cooldown", float(row["melee_cooldown"]))
	if row.has("fire_interval"):
		body.set(&"fire_range", float(row["fire_range"]))
		body.set(&"fire_interval", float(row["fire_interval"]))
		body.set(&"hunt_interval", float(row["hunt_interval"]))
		body.set(&"shot_damage", int(row["shot_damage"]))
		body.set(&"retarget_interval", float(row["retarget_interval"]))
		body.set(&"bullet_pool", _pool)
	if bool(row.get("uses_pool", false)):
		body.set(&"bullet_pool", _pool)
	body.position = at
	_world.add_child(body)
	_bodies.append(body)


## Фабрика тела пули для склада проверки.
func _make_bullet(pool: Node) -> Node:
	var bullet := CharacterBody3D.new()
	bullet.set_script(BulletScript)
	bullet.set(&"pool", pool)
	pool.add_child(bullet)
	return bullet


## Среднее по списку замеров.
func _avg(rows: Array[float]) -> float:
	if rows.is_empty():
		return 0.0
	var s := 0.0
	for v: float in rows:
		s += v
	return s / float(rows.size())


## Наибольшее значение списка.
func _maxv(rows: Array[float]) -> float:
	var m := 0.0
	for v: float in rows:
		m = maxf(m, v)
	return m


## Значение на заданной доле отсортированного списка.
func _pct(rows: Array[float], p: float) -> float:
	if rows.is_empty():
		return 0.0
	var copy := rows.duplicate()
	copy.sort()
	var i := clampi(int(float(copy.size() - 1) * p), 0, copy.size() - 1)
	return copy[i]
