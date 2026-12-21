## Игрок бежит по кругу 40 с: углы врагов, хвост, наложения, урон, кадр.
## Проверка, в игру не входит. Цели CIRCLE_* калибруются при ручном тесте.
## Док: docs/ENEMIES.md › Как они думают
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const Catalog := preload("res://scripts/data/catalog.gd")
const TacticsScript := preload("res://scripts/world/tactics.gd")
const PoolScript := preload("res://scripts/combat/pool.gd")
const BulletScript := preload("res://scripts/combat/bullet.gd")
const CoverScript := preload("res://scripts/world/cover.gd")
const PlayerScript := preload("res://scripts/actors/player.gd")
const EffectsScript := preload("res://scripts/fx/effects.gd")

const MIX: Array[StringName] = [
	&"runner", &"runner", &"runner", &"runner", &"runner", &"runner",
	&"swarm", &"swarm", &"swarm", &"swarm", &"swarm", &"swarm",
	&"charger", &"charger",
	&"shooter", &"shooter", &"shooter",
	&"sniper", &"sniper",
	&"grenadier",
]

## Снято headless на коде до каркаса FA (слои без враг-враг, без слотов).
const BEFORE: Dictionary = {
	"angle_std": 48.87,
	"rear_share": 0.238,
	"rear_near": 0.31,
	"overlap": 12,
	"damage": 0,
	"phys40": 7.54,
	"phys90": 8.68,
}

var _built := false
var _phase := 0
var _elapsed := 0.0
var _angle := 0.0
var _player: CharacterBody3D
var _tactics: Node
var _pool: Node
var _bodies: Array[Node] = []
var _dummies: Array[Node] = []
var _start_hp := 0
var _samples := 0
var _frames := 0
var _angle_sum := 0.0
var _angle_sq := 0.0
var _rear_hits := 0
var _rear_near_sum := 0.0
var _overlap_last := 0
var _phys40: Array[float] = []
var _phys90: Array[float] = []
var _label := "after"


func _process(delta: float) -> bool:
	if not _built:
		_build()
		_built = true
		return false
	match _phase:
		0:
			_drive_circle(delta)
			_elapsed += delta
			if _elapsed >= Config.CIRCLE_CHECK_TIME:
				_print_circle()
				_elapsed = 0.0
				_phase = 1
				_pad_live(Config.PERF_LIVE)
		1:
			_drive_circle(delta)
			_phys40.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
			_elapsed += delta
			if _elapsed >= 3.0:
				_elapsed = 0.0
				_phase = 2
				_pad_bodies(Config.PERF_BODIES)
		2:
			_drive_circle(delta)
			_phys90.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
			_elapsed += delta
			if _elapsed >= 3.0:
				_finish()
				return true
	return false


func _build() -> void:
	if OS.get_environment("ANTI_CIRCLE_LABEL") == "before":
		_label = "before"
	var world := Node3D.new()
	world.name = "AntiCircle"
	root.add_child(world)
	current_scene = world
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = Config.LAYER_WORLD
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 80.0)
	floor_shape.shape = box
	floor_shape.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_shape)
	world.add_child(floor_body)
	_tactics = Node.new()
	_tactics.set_script(TacticsScript)
	world.add_child(_tactics)
	_tactics.call(&"bind", {"radius": 16})
	_player = CharacterBody3D.new()
	_player.set_script(PlayerScript)
	world.add_child(_player)
	_player.set_physics_process(false)
	_player.set_process(false)
	var weapon := _player.get_node_or_null("Weapon")
	if weapon != null:
		weapon.set_physics_process(false)
		weapon.set_process(false)
	_player.hp = 400
	_start_hp = int(_player.hp)
	_tactics.call(&"set_player", _player)
	for index: int in 4:
		var cover := StaticBody3D.new()
		cover.set_script(CoverScript)
		var yaw := TAU * float(index) / 4.0 + 0.4
		cover.position = Vector3(cos(yaw) * 12.0, 0.0, sin(yaw) * 12.0)
		world.add_child(cover)
	var effects := Node.new()
	effects.set_script(EffectsScript)
	world.add_child(effects)
	var pool := Node.new()
	pool.set_script(PoolScript)
	world.add_child(pool)
	pool.call(&"setup", Config.BULLET_POOL_LIMIT, _make_bullet.bind(pool))
	_pool = pool
	for index: int in MIX.size():
		var yaw := TAU * float(index) / float(MIX.size())
		var body := _spawn(MIX[index], Vector3(cos(yaw) * 14.0, 0.7, sin(yaw) * 14.0))
		if body != null:
			_bodies.append(body)
	print("ANTI_CIRCLE start label=%s live=%d mask_move=%d" % [_label, _bodies.size(), Config.MASK_MOVE])


func _drive_circle(delta: float) -> void:
	var speed := Config.PLAYER_SPEED
	var radius := Config.CIRCLE_RADIUS
	_angle += delta * speed / radius
	var pos := Vector3(cos(_angle) * radius, 0.9, sin(_angle) * radius)
	_player.velocity = Vector3(-sin(_angle) * speed, 0.0, cos(_angle) * speed)
	_player.global_position = pos
	if _phase != 0:
		return
	if _elapsed < 1.0:
		return
	_sample()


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


func _overlap_pairs() -> int:
	var pairs := 0
	var n := _bodies.size()
	for i: int in n:
		var a := _bodies[i]
		if a == null or not is_instance_valid(a):
			continue
		var pa := (a as Node3D).global_position
		var ra := _radius(a)
		for j: int in range(i + 1, n):
			var b := _bodies[j]
			if b == null or not is_instance_valid(b):
				continue
			var pb := (b as Node3D).global_position
			var rb := _radius(b)
			var dist := Vector2(pa.x - pb.x, pa.z - pb.z).length()
			var touch := ra + rb
			if dist < touch - 0.2 * minf(ra, rb):
				pairs += 1
	return pairs


func _radius(body: Node) -> float:
	for child: Node in body.get_children():
		if child is CollisionShape3D:
			var shape := (child as CollisionShape3D).shape
			if shape is CapsuleShape3D:
				return (shape as CapsuleShape3D).radius
			if shape is SphereShape3D:
				return (shape as SphereShape3D).radius
	return Config.body_radius(StringName(str(body.get(&"kind"))))


func _print_circle() -> void:
	var mean := 0.0
	var std_rad := 0.0
	if _samples > 1:
		mean = _angle_sum / float(_samples)
		std_rad = sqrt(maxf(0.0, _angle_sq / float(_samples) - mean * mean))
	var std_deg := rad_to_deg(std_rad)
	var rear := 0.0
	if _samples > 0:
		rear = float(_rear_hits) / float(_samples)
	var near := 0.0
	if _frames > 0:
		near = _rear_near_sum / float(_frames)
	var dmg := _start_hp - int(_player.hp)
	print("ANTI_CIRCLE %s angle_std_deg=%.2f rear_share=%.3f rear_near=%.2f overlap_pairs=%d damage=%d samples=%d live=%d" % [
		_label, std_deg, rear, near, _overlap_last, dmg, _samples, _alive_count()
	])
	print("ANTI_CIRCLE %s targets std>=%.0f rear<%.2f near<=%.1f overlap<=%d dmg>=%d calibrate=%s" % [
		_label, Config.CIRCLE_ANGLE_STD, Config.CIRCLE_REAR_SHARE, Config.CIRCLE_REAR_NEAR,
		Config.CIRCLE_OVERLAP_PAIRS, Config.CIRCLE_DAMAGE_MIN, str(Config.CIRCLE_CALIBRATE)
	])
	if _label == "after" and float(BEFORE.get("angle_std", -1.0)) >= 0.0:
		print("ANTI_CIRCLE before angle_std_deg=%.2f rear_share=%.3f rear_near=%.2f overlap_pairs=%d damage=%d phys40_ms=%.2f phys90_ms=%.2f" % [
			float(BEFORE["angle_std"]), float(BEFORE["rear_share"]), float(BEFORE["rear_near"]),
			int(BEFORE["overlap"]), int(BEFORE["damage"]), float(BEFORE["phys40"]), float(BEFORE["phys90"])
		])


func _alive_count() -> int:
	var n := 0
	for body: Node in _bodies:
		if body != null and is_instance_valid(body) and int(body.get(&"hp")) > 0:
			n += 1
	return n


func _pad_live(want: int) -> void:
	var extra: Array[StringName] = [&"runner", &"shooter", &"swarm", &"heavy"]
	var cursor := 0
	while _bodies.size() < want:
		var yaw := TAU * float(_bodies.size()) / float(want)
		var kind: StringName = extra[cursor % extra.size()]
		cursor += 1
		var body := _spawn(kind, Vector3(cos(yaw) * 15.0, 0.7, sin(yaw) * 15.0))
		if body == null:
			break
		_bodies.append(body)


func _pad_bodies(want: int) -> void:
	var scene := current_scene
	while _bodies.size() + _dummies.size() < want:
		var i := _dummies.size()
		var yaw := TAU * float(i) / 24.0
		var dummy := CharacterBody3D.new()
		dummy.collision_layer = Config.LAYER_ENEMY
		dummy.collision_mask = Config.MASK_MOVE
		dummy.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
		var shape_node := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = Config.ENEMY_RADIUS
		cap.height = Config.ENEMY_HEIGHT
		shape_node.shape = cap
		dummy.add_child(shape_node)
		dummy.position = Vector3(cos(yaw) * 8.0 + float(i / 24) * 1.2, 0.7, sin(yaw) * 8.0)
		scene.add_child(dummy)
		_dummies.append(dummy)


func _spawn(kind: StringName, at: Vector3) -> Node:
	var row: Dictionary = Catalog.ENEMIES[kind]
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
	current_scene.add_child(body)
	return body


func _make_bullet(pool: Node) -> Node:
	var bullet := CharacterBody3D.new()
	bullet.set_script(BulletScript)
	bullet.set(&"pool", pool)
	pool.add_child(bullet)
	return bullet


func _mean(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	var sum := 0.0
	for value: float in values:
		sum += value
	return sum / float(values.size())


func _worst(values: Array[float]) -> float:
	var best := 0.0
	for value: float in values:
		if value > best:
			best = value
	return best


func _finish() -> void:
	print("ANTI_CIRCLE %s phys40_avg_ms=%.2f phys40_worst_ms=%.2f phys90_avg_ms=%.2f phys90_worst_ms=%.2f live=%d dummies=%d" % [
		_label, _mean(_phys40), _worst(_phys40), _mean(_phys90), _worst(_phys90), _bodies.size(), _dummies.size()
	])
	print("ANTI_CIRCLE_EXIT 0")
	quit(0)
