## Аудит круга: 40 с на составе склада, цеха и двора из director.gd (состав пачек).
## Проверка, в игру не входит. Собирает арену, гоняет круг игрока и печатает метрики.
## Док: docs/AUDIT_F_G_H.md; docs/ENEMIES.md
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
## Подключает event_bus.gd.
const BusScript := preload("res://scripts/runtime/event_bus.gd")

## Служебное поле стенда проверки.
const FLOORS: Array[int] = [0, 1, 2]
## Служебное поле стенда проверки.
const NAMES: Array[String] = ["склад", "цех", "двор"]

## Номер шага.
var _floor_i := 0
## Служебное поле стенда проверки.
var _built := false
## Прошедшее время стенда.
var _elapsed := 0.0
## Служебное поле стенда проверки.
var _angle := 0.0
## Герой стенда.
var _player: CharacterBody3D
## Тактика стенда.
var _tactics: Node
## Склад пуль стенда.
var _pool: Node
## Собранный мир.
var _world: Node3D
## Тела противника.
var _bodies: Array[Node] = []
## Здоровье.
var _start_hp := 0
## Служебное поле стенда проверки.
var _samples := 0
## Служебное поле стенда проверки.
var _frames := 0
## Сумма.
var _angle_sum := 0.0
## Служебное поле стенда проверки.
var _angle_sq := 0.0
## Попадания.
var _rear_hits := 0
## Сумма.
var _rear_near_sum := 0.0
## Служебное поле стенда проверки.
var _overlap_last := 0
## Служебное поле стенда проверки.
var _kinds: Array[StringName] = []


## Крутит объекты по очереди: сборка, круг, отчёт, затем выход.
func _process(delta: float) -> bool:
	if not _built:
		if _floor_i >= FLOORS.size():
			print("AUDIT_CIRCLE_EXIT 0")
			quit(0)
			return true
		_build_floor(FLOORS[_floor_i])
		_built = true
		return false
	_drive(delta)
	_elapsed += delta
	if _elapsed >= Config.CIRCLE_CHECK_TIME:
		_report()
		_teardown()
		_floor_i += 1
		_built = false
		_elapsed = 0.0
	return false


## Собирает мир объекта: герой, склад пуль, пачка из director.gd.
func _build_floor(floor_index: int) -> void:
	_world = Node3D.new()
	_world.name = "AuditCircle"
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
	var weapon := _player.get_node_or_null("Weapon")
	if weapon != null:
		weapon.set_physics_process(false)
		weapon.set_process(false)
	_player.hp = 4000
	_start_hp = int(_player.hp)
	_tactics.call(&"set_player", _player)
	for index: int in 4:
		var cover := StaticBody3D.new()
		cover.set_script(CoverScript)
		var yaw := TAU * float(index) / 4.0 + 0.4
		cover.position = Vector3(cos(yaw) * 12.0, 0.0, sin(yaw) * 12.0)
		_world.add_child(cover)
	var effects := Node.new()
	effects.set_script(EffectsScript)
	_world.add_child(effects)
	_pool = Node.new()
	_pool.set_script(PoolScript)
	_world.add_child(_pool)
	_pool.call(&"setup", Config.BULLET_POOL_LIMIT, _make_bullet.bind(_pool))
	_kinds = _mix(floor_index)
	_bodies.clear()
	for index: int in _kinds.size():
		var spin := TAU * float(index) / float(maxi(1, _kinds.size()))
		var body := _spawn(_kinds[index], Vector3(cos(spin) * 14.0, 0.7, sin(spin) * 14.0))
		if body != null:
			_bodies.append(body)
	_samples = 0
	_frames = 0
	_angle_sum = 0.0
	_angle_sq = 0.0
	_rear_hits = 0
	_rear_near_sum = 0.0
	_overlap_last = 0
	_angle = 0.0
	print(
		"AUDIT_CIRCLE start floor=%d name=%s live=%d kinds=%s"
		% [floor_index, NAMES[floor_index], _bodies.size(), ",".join(_kind_counts())]
	)


## Набирает виды пачек director.gd до потолка живых этого объекта.
func _mix(floor_index: int) -> Array[StringName]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42 + floor_index * 17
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


## Считает, сколько тел каждого вида стоит в текущей пачке.
func _kind_counts() -> PackedStringArray:
	var bag: Dictionary = { }
	for kind: StringName in _kinds:
		bag[kind] = int(bag.get(kind, 0)) + 1
	var lines: PackedStringArray = PackedStringArray()
	for key: Variant in bag.keys():
		lines.append("%s:%d" % [str(key), int(bag[key])])
	return lines


## Ведёт героя по кругу заданного радиуса.
func _drive(delta: float) -> void:
	var speed := Config.PLAYER_SPEED
	var radius := Config.CIRCLE_RADIUS
	_angle += delta * speed / radius
	_player.velocity = Vector3(-sin(_angle) * speed, 0.0, cos(_angle) * speed)
	_player.global_position = Vector3(cos(_angle) * radius, 0.9, sin(_angle) * radius)
	if _elapsed < 1.0:
		return
	_sample()


## Копит углы тел вокруг героя, долю сзади и ближний хвост.
func _sample() -> void:
	var origin := _player.global_position
	var face := Vector2(-sin(_angle), cos(_angle))
	if face.length_squared() < 0.0001:
		return
	face = face.normalized()
	var rear_near := 0
	for body: Node in _bodies:
		if body == null or not is_instance_valid(body) or int(body.get(&"hp")) <= 0:
			continue
		var offset: Vector3 = (body as Node3D).global_position - origin
		offset.y = 0.0
		if offset.length_squared() < 0.0001:
			continue
		var dir := Vector2(offset.x, offset.z).normalized()
		var rel := atan2(face.x * dir.y - face.y * dir.x, face.dot(dir))
		_angle_sum += rel
		_angle_sq += rel * rel
		_samples += 1
		if absf(rel) > PI * 0.75:
			_rear_hits += 1
			if offset.length() <= 2.0:
				rear_near += 1
	_frames += 1
	_rear_near_sum += float(rear_near)
	if _elapsed >= Config.CIRCLE_OVERLAP_AFTER:
		_overlap_last = _overlap_pairs()


## Считает пары тел ближе 0,5 м на полу.
func _overlap_pairs() -> int:
	var pairs := 0
	var n := _bodies.size()
	for i: int in n:
		var a := _bodies[i]
		if a == null or not is_instance_valid(a):
			continue
		var pa := (a as Node3D).global_position
		for j: int in range(i + 1, n):
			var b := _bodies[j]
			if b == null or not is_instance_valid(b):
				continue
			var pb := (b as Node3D).global_position
			var dist := Vector2(pa.x - pb.x, pa.z - pb.z).length()
			if dist < 0.5:
				pairs += 1
	return pairs


## Печатает разброс углов, долю сзади, хвост, наложения и урон.
func _report() -> void:
	var std_deg := 0.0
	if _samples > 1:
		var mean := _angle_sum / float(_samples)
		std_deg = rad_to_deg(sqrt(maxf(0.0, _angle_sq / float(_samples) - mean * mean)))
	var rear := 0.0
	if _samples > 0:
		rear = float(_rear_hits) / float(_samples)
	var near := 0.0
	if _frames > 0:
		near = _rear_near_sum / float(_frames)
	print(
		(
			"AUDIT_CIRCLE floor=%d name=%s live=%d std=%.2f rear=%.3f near=%.2f "
			+ "overlap=%d dmg=%d samples=%d"
		)
		% [
			FLOORS[_floor_i],
			NAMES[_floor_i],
			_alive(),
			std_deg,
			rear,
			near,
			_overlap_last,
			_start_hp - int(_player.hp),
			_samples,
		]
	)


## Сколько тел пачки ещё живы.
func _alive() -> int:
	var n := 0
	for body: Node in _bodies:
		if body != null and is_instance_valid(body) and int(body.get(&"hp")) > 0:
			n += 1
	return n


## Снимает мир проверки и очищает списки тел.
func _teardown() -> void:
	if is_instance_valid(_world):
		_world.queue_free()
	_bodies.clear()


## Создаёт тело вида по карточке catalog.gd и ставит его в мир проверки.
func _spawn(kind: StringName, at: Vector3) -> Node:
	if not Catalog.enemies().has(kind):
		return null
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
	return body


## Фабрика тела пули для склада проверки.
func _make_bullet(pool: Node) -> Node:
	var bullet := CharacterBody3D.new()
	bullet.set_script(BulletScript)
	bullet.set(&"pool", pool)
	pool.add_child(bullet)
	return bullet
