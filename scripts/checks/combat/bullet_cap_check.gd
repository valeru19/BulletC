## Потолок чужих пуль 40: пик живых, пропуски, кадр.
## Проверка, в игру не входит.
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const Catalog := preload("res://scripts/data/catalog.gd")
const PoolScript := preload("res://scripts/combat/pool.gd")
const BulletScript := preload("res://scripts/combat/bullet.gd")
const PlayerScript := preload("res://scripts/actors/player.gd")
const TacticsScript := preload("res://scripts/world/tactics/tactics.gd")

const MIX: Array[StringName] = [
	&"heavy",
	&"heavy",
	&"shooter",
	&"shooter",
	&"shooter",
	&"shooter",
	&"elite",
	&"elite",
	&"shield",
	&"officer",
	&"sniper",
	&"sniper",
	&"grenadier",
	&"grenadier",
]

var _built := false
var _elapsed := 0.0
var _peak := 0
var _pool: Node
var _player: CharacterBody3D
var _bodies: Array[Node] = []
var _phys: Array[float] = []


func _process(delta: float) -> bool:
	if not _built:
		_boot()
		_built = true
		return false
	_elapsed += delta
	_drive()
	_phys.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
	var live := int(_pool.call(&"enemy_live"))
	if live > _peak:
		_peak = live
	if _elapsed < 3.0:
		return false
	var skips := int(_pool.get(&"enemy_skips"))
	var frame := 0.0
	if not _phys.is_empty():
		for ms: float in _phys:
			if ms > frame:
				frame = ms
	print(
		"BULLET_CAP peak_live=%d skips=%d cap=%d frame_ms=%.2f"
		% [_peak, skips, Config.ENEMY_BULLET_CAP, frame]
	)
	if Config.ENEMY_BULLET_CAP != 40:
		push_error("ENEMY_BULLET_CAP не 40")
		quit(1)
		return true
	if skips > 0:
		push_error("пропуски из-за потолка пуль: %d" % skips)
		quit(1)
		return true
	print("BULLET_CAP_EXIT 0")
	quit(0)
	return true


func _boot() -> void:
	var world := Node3D.new()
	world.name = "BulletCap"
	root.add_child(world)
	current_scene = world
	_pool = Node.new()
	_pool.set_script(PoolScript)
	world.add_child(_pool)
	_pool.call(&"setup", Config.BULLET_POOL_LIMIT, _make_bullet.bind(_pool))
	var tactics := Node.new()
	tactics.set_script(TacticsScript)
	world.add_child(tactics)
	tactics.call(&"bind", { "radius": 20 })
	_player = CharacterBody3D.new()
	_player.set_script(PlayerScript)
	world.add_child(_player)
	_player.set_physics_process(false)
	_player.set_process(false)
	var weapon := _player.get_node_or_null("Weapon")
	if weapon != null:
		weapon.set_physics_process(false)
		weapon.set_process(false)
	_player.global_position = Vector3(0.0, 0.9, 0.0)
	tactics.call(&"set_player", _player)
	for index: int in MIX.size():
		var yaw := TAU * float(index) / float(MIX.size())
		var body := _spawn(MIX[index], Vector3(cos(yaw) * 10.0, 0.7, sin(yaw) * 10.0))
		if body != null:
			_bodies.append(body)
	tactics.call(&"step")


func _drive() -> void:
	for body: Node in _bodies:
		if body == null or not is_instance_valid(body):
			continue
		var dir: Vector3 = _player.global_position - (body as Node3D).global_position
		dir.y = 0.0
		if dir.length_squared() < 0.01:
			continue
		dir = dir.normalized()
		if body.has_method(&"_gun_shot"):
			body.set(&"_aim_dir", dir)
			body.call(&"_gun_shot", 4, 0.0)
		elif body.has_method(&"_shoot"):
			body.call(&"_shoot", dir)
		elif body.has_method(&"_fire"):
			body.call(&"_fire", dir)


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
	if row.has("fire_interval"):
		body.set(&"fire_range", float(row["fire_range"]))
		body.set(&"fire_interval", float(row["fire_interval"]))
		body.set(&"hunt_interval", float(row["hunt_interval"]))
		body.set(&"shot_damage", int(row["shot_damage"]))
		body.set(&"retarget_interval", float(row["retarget_interval"]))
	if row.has("uses_pool") and bool(row["uses_pool"]):
		body.set(&"bullet_pool", _pool)
	if kind == &"shooter" or kind == &"sniper":
		body.set(&"bullet_pool", _pool)
	body.position = at
	current_scene.add_child(body)
	body.set_physics_process(false)
	return body


func _make_bullet(pool: Node) -> Node:
	var bullet := CharacterBody3D.new()
	bullet.set_script(BulletScript)
	bullet.set(&"pool", pool)
	pool.add_child(bullet)
	return bullet
