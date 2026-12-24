## Аудит F: 14 рядовых, 60 с неподвижная цель и 60 с круг. time_scale 8.
## В игру не входит.
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const Catalog := preload("res://scripts/data/catalog.gd")
const TacticsScript := preload("res://scripts/world/tactics/tactics.gd")
const PoolScript := preload("res://scripts/combat/pool.gd")
const BulletScript := preload("res://scripts/combat/bullet.gd")
const PlayerScript := preload("res://scripts/actors/player.gd")
const EffectsScript := preload("res://scripts/fx/effects.gd")
const BusScript := preload("res://scripts/runtime/event_bus.gd")

const KINDS: Array[StringName] = [
	&"runner",
	&"shooter",
	&"swarm",
	&"charger",
	&"heavy",
	&"shield",
	&"grenadier",
	&"medic",
	&"saboteur",
	&"sapper",
	&"sniper",
	&"summoner",
	&"elite",
	&"officer",
]
const RUN_S := 60.0
const SCALE := 8.0

var _ki := 0
var _mode := 0
var _built := false
var _elapsed := 0.0
var _angle := 0.0
var _player: CharacterBody3D
var _body: Node
var _world: Node3D
var _pool: Node
var _hits := 0
var _hit_dmg := 0
var _idle_move := 0
var _idle_atk := 0
var _ticks := 0
var _start_hp := 0


func _process(delta: float) -> bool:
	if not _built:
		if _ki >= KINDS.size():
			Engine.time_scale = 1.0
			print("AUDIT_KINDS_EXIT 0")
			quit(0)
			return true
		_start_case()
		_built = true
		return false
	_drive(delta)
	_elapsed += delta
	_tick_idle()
	if _elapsed >= RUN_S:
		_report()
		_teardown()
		_mode += 1
		if _mode > 1:
			_mode = 0
			_ki += 1
		_built = false
		_elapsed = 0.0
	return false


func _start_case() -> void:
	Engine.time_scale = SCALE
	_hits = 0
	_hit_dmg = 0
	_idle_move = 0
	_idle_atk = 0
	_ticks = 0
	_angle = 0.0
	_world = Node3D.new()
	root.add_child(_world)
	current_scene = _world
	var bus := Node.new()
	bus.set_script(BusScript)
	_world.add_child(bus)
	bus.connect(&"entity_hit", _on_hit)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = Config.LAYER_WORLD
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 80.0)
	floor_shape.shape = box
	floor_shape.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_shape)
	_world.add_child(floor_body)
	var tactics := Node.new()
	tactics.set_script(TacticsScript)
	_world.add_child(tactics)
	tactics.call(&"bind", { "radius": 16 })
	_player = CharacterBody3D.new()
	_player.set_script(PlayerScript)
	_world.add_child(_player)
	_player.set_physics_process(false)
	_player.set_process(false)
	var weapon := _player.get_node_or_null("Weapon")
	if weapon != null:
		weapon.set_physics_process(false)
		weapon.set_process(false)
	_player.hp = 8000
	_start_hp = int(_player.hp)
	_player.global_position = Vector3(0.0, 0.9, 0.0)
	tactics.call(&"set_player", _player)
	var effects := Node.new()
	effects.set_script(EffectsScript)
	_world.add_child(effects)
	_pool = Node.new()
	_pool.set_script(PoolScript)
	_world.add_child(_pool)
	_pool.call(&"setup", Config.BULLET_POOL_LIMIT, _make_bullet.bind(_pool))
	_body = _spawn(KINDS[_ki], Vector3(0.0, 0.7, -8.0))
	print("AUDIT_KINDS start kind=%s mode=%s" % [KINDS[_ki], "still" if _mode == 0 else "circle"])


func _drive(delta: float) -> void:
	if _mode == 0:
		_player.global_position = Vector3(0.0, 0.9, 0.0)
		_player.velocity = Vector3.ZERO
		return
	var speed := Config.PLAYER_SPEED
	var radius := Config.CIRCLE_RADIUS
	_angle += delta * speed / radius
	_player.velocity = Vector3(-sin(_angle) * speed, 0.0, cos(_angle) * speed)
	_player.global_position = Vector3(cos(_angle) * radius, 0.9, sin(_angle) * radius)


func _tick_idle() -> void:
	if _body == null or not is_instance_valid(_body):
		return
	_ticks += 1
	var vel := Vector3.ZERO
	if _body is CharacterBody3D:
		vel = (_body as CharacterBody3D).velocity
	vel.y = 0.0
	if vel.length() < 0.15:
		_idle_move += 1
	var glow := false
	for key: StringName in [&"_wind", &"_telegraph", &"_line"]:
		var value: Variant = _body.get(key)
		if value != null and float(value) > 0.0:
			glow = true
	if not glow:
		_idle_atk += 1


func _on_hit(victim: StringName, source: StringName, _place: Vector3, damage: int) -> void:
	if victim != &"player":
		return
	_hits += 1
	_hit_dmg += damage
	source = source


func _report() -> void:
	var idle_m := 0.0
	var idle_a := 0.0
	if _ticks > 0:
		idle_m = float(_idle_move) / float(_ticks)
		idle_a = float(_idle_atk) / float(_ticks)
	print(
		(
			"AUDIT_KINDS kind=%s mode=%s attacks=%d dmg=%d hp_lost=%d "
			+ "idle_move=%.3f idle_atk=%.3f ticks=%d alive=%s"
		)
		% [
			KINDS[_ki],
			"still" if _mode == 0 else "circle",
			_hits,
			_hit_dmg,
			_start_hp - int(_player.hp),
			idle_m,
			idle_a,
			_ticks,
			str(_body != null and is_instance_valid(_body) and int(_body.get(&"hp")) > 0),
		]
	)


func _teardown() -> void:
	if is_instance_valid(_world):
		_world.queue_free()
	_body = null


func _spawn(kind: StringName, at: Vector3) -> Node:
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


func _make_bullet(pool: Node) -> Node:
	var bullet := CharacterBody3D.new()
	bullet.set_script(BulletScript)
	bullet.set(&"pool", pool)
	pool.add_child(bullet)
	return bullet
