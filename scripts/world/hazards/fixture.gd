## Турель помещения или рубильник [E]. Рубильник гасит турели (в ночи ещё приглушает свет комнаты).
## После зачистки турели молчат. Расстановку якорей тоже делает этот файл. Не плита/лужа
## (hazard.gd).
## Док: docs/DESIGN_BIBLE.md › 1. Шкала, объекты, сложность
extends StaticBody3D

const Config := preload("res://scripts/data/config.gd")
const RunState := preload("res://scripts/runtime/run_state.gd")
const HazardScript := preload("res://scripts/world/hazards/hazard.gd")
const SceneContext := preload("res://scripts/runtime/scene_context.gd")

var mode: StringName = &"switch"
var hp: int = 4
var _used: bool = false
var _calm: bool = false
var _clock: float = 0.0
var _aiming: bool = false
var _aim_player: bool = false
var _aim: Vector3 = Vector3.FORWARD
var _laser: MeshInstance3D


## Собирает рубильник или турель помещения.
func _ready() -> void:
	if mode == &"gate":
		add_to_group(&"gates")
		collision_layer = Config.LAYER_WORLD
		collision_mask = 0
		_box(Vector3(1.55, 1.6, 0.28), Color(0.55, 0.6, 0.7))
	elif mode == &"turret":
		add_to_group(&"hazards")
		add_to_group(&"fixtures")
		collision_layer = Config.LAYER_COVER
		collision_mask = 0
		hp = Config.TURRET_HP
		_box(Vector3(0.45, 0.7, 0.45), Color(0.35, 0.85, 0.95))
	else:
		add_to_group(&"fixtures")
		collision_layer = 0
		collision_mask = 0
		_box(Vector3(0.35, 0.9, 0.25), Color(0.95, 0.85, 0.2))


## Гасит лазер турели.
func _exit_tree() -> void:
	if _laser != null:
		_laser.queue_free()


## Турель ломается от урона, рубильник нет.
func take_damage(amount: int) -> void:
	if mode != &"turret" or hp <= 0:
		return
	hp -= amount
	if hp <= 0:
		queue_free()


## Турель ищет цель, рубильник ждёт игрока.
func _physics_process(delta: float) -> void:
	if not RunState.is_running(get_tree()):
		return
	if mode == &"switch":
		_switch()
	elif mode == &"turret" and not _calm:
		_turret(delta)


## Игрок дёрнул рубильник: дверь или событие помещения.
func _switch() -> void:
	if _used:
		return
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		return
	var offset := global_position - player.global_position
	offset.y = 0.0
	if offset.length() > 2.0 or not Input.is_action_just_pressed(&"interact"):
		return
	_used = true
	var run = null if SceneContext.current == null else SceneContext.current.room_run
	if run != null:
		run.pull_switch(global_position)


## После зачистки турель больше не стреляет.
func calm() -> void:
	_calm = true
	_aiming = false
	_aim_player = false
	_show_laser(false)


## Ловушки, створ, рубильник и турель из штампа помещения.
static func place(host: Node3D, layout: Dictionary) -> void:
	for hazard: Dictionary in layout.get("hazards", []):
		var body := StaticBody3D.new()
		body.set_script(HazardScript)
		body.set(&"kind", StringName(hazard.get("kind", &"plate")))
		body.position = cell_at(hazard)
		host.add_child(body)
	add(host, &"gate", layout.get("gate", { }))
	add(host, &"switch", layout.get("switch", { }))
	add(host, &"turret", layout.get("turret", { }))


## Один рубильник, створ или турель в клетку.
static func add(host: Node3D, mode: StringName, cell: Dictionary) -> void:
	if cell.is_empty():
		return
	var body := StaticBody3D.new()
	body.set_script(preload("res://scripts/world/hazards/fixture.gd"))
	body.set(&"mode", mode)
	body.position = cell_at(cell)
	host.add_child(body)


static func cell_at(cell: Dictionary, y: float = 0.0) -> Vector3:
	return Vector3(float(cell["x"]) * Config.GRID_STEP, y, float(cell["z"]) * Config.GRID_STEP)


## Доворот и выстрел турели по игроку или по врагу, если она союзная.
func _turret(delta: float) -> void:
	_clock += delta
	var warn := Config.TURRET_PLAYER_WARN if _aim_player else Config.TURRET_WARN
	if _aiming:
		_show_laser(true)
		if _clock < warn:
			return
		_aiming = false
		_clock = 0.0
		_show_laser(false)
		_shoot()
		return
	if _clock < Config.TURRET_GAP:
		return
	var target := _best_target()
	if target == null:
		return
	var aim := target.global_position - global_position
	aim.y = 0.0
	if aim.length_squared() < 0.01:
		return
	_aim = aim.normalized()
	_aim_player = target.is_in_group(&"player")
	_aiming = true
	_clock = 0.0


## Один выстрел турели.
func _shoot() -> void:
	var pool := get_tree().get_first_node_in_group(&"weapon")
	var bullets: Node = null
	if pool != null:
		bullets = pool.get("_pool")
	if bullets == null:
		var waves := get_tree().get_first_node_in_group(&"waves")
		if waves != null:
			bullets = waves.get("_pool")
	if bullets == null:
		_splash()
		return
	var bullet := bullets.call(&"acquire") as Node
	if bullet == null:
		_splash()
		return
	var origin := global_position + _aim * 0.5
	origin.y = Config.BULLET_HEIGHT
	var harm := Config.TURRET_PLAYER_DAMAGE if _aim_player else Config.TURRET_DAMAGE
	bullet.call(&"launch", _aim, origin, false, harm, not _aim_player, 26.0)


## Вспышка выстрела турели.
func _splash() -> void:
	var target := _nearest_enemy()
	if target != null and _aim.dot((target.global_position - global_position).normalized()) > 0.8:
		target.call(&"take_damage", Config.TURRET_DAMAGE)


## Игрок важнее, иначе ближайший видимый враг.
func _best_target() -> Node3D:
	if _calm:
		return null
	var player := _player_body()
	if player != null:
		return player
	return _nearest_enemy()


## Тело игрока, если оно на сцене.
func _player_body() -> Node3D:
	return get_tree().get_first_node_in_group(&"player") as Node3D


## Ближайший живой враг для союзной турели.
func _nearest_enemy() -> Node3D:
	var best: Node3D = null
	var score := 14.0
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Node3D
		if enemy == null:
			continue
		var distance := global_position.distance_to(enemy.global_position)
		if distance < score:
			score = distance
			best = enemy
	return best


## Показывает лазер турели перед выстрелом.
func _show_laser(show: bool) -> void:
	if not show and _laser == null:
		return
	if _laser == null:
		_laser = MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.04, 0.04, 1.0)
		_laser.mesh = box
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.4, 0.95, 1.0)
		material.emission_enabled = true
		material.emission = Color(0.4, 0.95, 1.0)
		_laser.material_override = material
		get_tree().current_scene.add_child(_laser)
	_laser.visible = show
	if not show:
		return
	var from := global_position
	from.y = 0.8
	var to := from + _aim * 6.0
	_laser.global_position = (from + to) * 0.5
	_laser.look_at(to, Vector3.UP)
	_laser.scale = Vector3(1.0, 1.0, from.distance_to(to))


## Ставит коробку сетки этого цвета.
func _box(size: Vector3, color: Color) -> void:
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	shape_node.shape = shape
	shape_node.position.y = size.y * 0.5
	add_child(shape_node)
	var mesh_node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_node.mesh = mesh
	mesh_node.position.y = size.y * 0.5
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 0.6
	mesh_node.material_override = material
	add_child(mesh_node)
