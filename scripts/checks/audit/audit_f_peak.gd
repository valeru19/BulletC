## Аудит кадра: 8 с живых тел на потолках склада, цеха и двора.
## Проверка, в игру не входит. Гонять отдельно, без окна. Мерит шаг физики и время кадра.
## Док: docs/AUDIT_F_G_H.md
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")
## Подключает layout.gd.
const Layout := preload("res://scripts/world/room/layout.gd")
## Подключает director.gd.
const Director := preload("res://scripts/world/tactics/director.gd")
## Подключает tactics.gd.
const TacticsScript := preload("res://scripts/world/tactics/tactics.gd")
## Подключает predict.gd (упреждение хода игрока).
const Predict := preload("res://scripts/actors/enemies/core/predict.gd")
## Подключает pool.gd.
const PoolScript := preload("res://scripts/combat/pool.gd")
## Подключает bullet.gd.
const BulletScript := preload("res://scripts/combat/bullet.gd")
## Подключает cover.gd.
const CoverScript := preload("res://scripts/world/cover/cover.gd")
## Подключает player.gd.
const PlayerScript := preload("res://scripts/actors/player.gd")
## Подключает effects.gd.
const EffectsScript := preload("res://scripts/fx/effects.gd")
## Подключает sound.gd.
const SoundScript := preload("res://scripts/fx/sound.gd")
## Подключает event_bus.gd.
const BusScript := preload("res://scripts/runtime/event_bus.gd")

## Служебное поле стенда проверки.
const NAMES: Array[String] = ["склад", "цех", "двор"]

## Служебное поле стенда проверки.
var _floor := 0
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
var _physics: Array[float] = []
## Служебное поле стенда проверки.
var _cpu: Array[float] = []
## Служебное поле стенда проверки.
var _ticks: Array[float] = []


## Собирает потолок объекта, копит кадры, печатает отчёт, затем выход.
func _process(delta: float) -> bool:
	if not _built:
		if _floor >= 3:
			print("AUDIT_PEAK_EXIT 0")
			quit(0)
			return true
		_build(_floor)
		_built = true
		_started = Time.get_ticks_msec()
		return false
	_drive(delta)
	var physics_ms := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	var process_ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	_physics.append(physics_ms)
	_cpu.append(process_ms + physics_ms)
	if _tactics != null:
		_ticks.append(float(_tactics.get(&"last_tick_ms")))
	if Time.get_ticks_msec() - _started < 8000:
		return false
	_report()
	_teardown()
	_floor += 1
	_built = false
	return false


## Ставит героя, тактику и тела на потолок живых этого объекта.
func _build(floor_index: int) -> void:
	_physics.clear()
	_cpu.clear()
	_ticks.clear()
	_angle = 0.0
	_world = Node3D.new()
	root.add_child(_world)
	current_scene = _world
	var bus := Node.new()
	bus.set_script(BusScript)
	_world.add_child(bus)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = Config.LAYER_WORLD
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 80.0)
	floor_shape.shape = box
	floor_shape.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_shape)
	_world.add_child(floor_body)
	_tactics = Node.new()
	_tactics.set_script(TacticsScript)
	_world.add_child(_tactics)
	_tactics.call(&"bind", { "radius": 16 })
	_player = CharacterBody3D.new()
	_player.set_script(PlayerScript)
	_world.add_child(_player)
	_player.set_physics_process(false)
	_player.set_process(false)
	_player.hp = 4000
	_tactics.call(&"set_player", _player)
	for index: int in 4:
		var cover := StaticBody3D.new()
		cover.set_script(CoverScript)
		var yaw := TAU * float(index) / 4.0
		cover.position = Vector3(cos(yaw) * 10.0, 0.0, sin(yaw) * 10.0)
		_world.add_child(cover)
	var effects := Node.new()
	effects.set_script(EffectsScript)
	_world.add_child(effects)
	var sound := Node.new()
	sound.set_script(SoundScript)
	_world.add_child(sound)
	_pool = Node.new()
	_pool.set_script(PoolScript)
	_world.add_child(_pool)
	_pool.call(&"setup", Config.BULLET_POOL_LIMIT, _make_bullet.bind(_pool))
	var kinds := _mix(floor_index)
	for index: int in kinds.size():
		var spin := TAU * float(index) / float(maxi(1, kinds.size()))
		_spawn(kinds[index], Vector3(cos(spin) * 12.0, 0.7, sin(spin) * 12.0))
	print("AUDIT_PEAK start floor=%d live=%d" % [floor_index, kinds.size()])


## Набирает виды пачек director.gd до потолка живых.
func _mix(floor_index: int) -> Array[StringName]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9 + floor_index
	var waves: Array = Director.plan(Layout.ROOM_COMBAT, floor_index, rng)
	var cap := int(Config.ROOM_LIVE_CAP[floor_index])
	if cap <= 0:
		cap = int(Config.ROOM_BODIES[floor_index])
	var out: Array[StringName] = []
	for wave: Variant in waves:
		if not (wave is Array):
			continue
		for item: Variant in wave:
			out.append(StringName(str(item)))
			if out.size() >= cap:
				return out
	return out


## Ведёт героя по кругу, чтобы тела двигались.
func _drive(delta: float) -> void:
	var speed := Config.PLAYER_SPEED
	var radius := 6.0
	_angle += delta * speed / radius
	_player.global_position = Vector3(cos(_angle) * radius, 0.9, sin(_angle) * radius)
	Predict.note(_player)


## Печатает среднее, хвост и максимум шага физики и кадра.
func _report() -> void:
	print(
		(
			"AUDIT_PEAK floor=%d name=%s n=%d phys_mean=%.2f phys_p95=%.2f "
			+ "phys_max=%.2f cpu_mean=%.2f tactics_mean=%.2f"
		)
		% [
			_floor,
			NAMES[_floor],
			_physics.size(),
			_avg(_physics),
			_pct(_physics, 0.95),
			_maxv(_physics),
			_avg(_cpu),
			_avg(_ticks),
		]
	)


## Среднее по списку замеров. Пустой список даёт ноль.
func _avg(rows: Array[float]) -> float:
	if rows.is_empty():
		return 0.0
	var s := 0.0
	for v: float in rows:
		s += v
	return s / float(rows.size())


## Наибольшее значение списка замеров.
func _maxv(rows: Array[float]) -> float:
	var m := 0.0
	for v: float in rows:
		if v > m:
			m = v
	return m


## Значение на заданной доле отсортированного списка.
func _pct(rows: Array[float], p: float) -> float:
	if rows.is_empty():
		return 0.0
	var copy: Array[float] = rows.duplicate()
	copy.sort()
	var i := clampi(int(round(float(copy.size() - 1) * p)), 0, copy.size() - 1)
	return copy[i]


## Снимает мир проверки и очищает списки тел.
func _teardown() -> void:
	if is_instance_valid(_world):
		_world.queue_free()


## Создаёт тело вида по карточке catalog.gd и ставит его в мир проверки.
func _spawn(kind: StringName, at: Vector3) -> void:
	if not Catalog.enemies().has(kind):
		return
	var row: Dictionary = Catalog.enemies()[kind]
	var body := CharacterBody3D.new()
	body.set_script(row["script"])
	body.set(&"kind", kind)
	body.set(&"hp", int(row["hp"]))
	body.set(&"speed", float(row["speed"]))
	body.set(&"color", row["color"])
	if row.has("behavior"):
		body.set(&"behavior", row["behavior"])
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


## Фабрика тела пули для склада проверки.
func _make_bullet(pool: Node) -> Node:
	var bullet := CharacterBody3D.new()
	bullet.set_script(BulletScript)
	bullet.set(&"pool", pool)
	pool.add_child(bullet)
	return bullet
