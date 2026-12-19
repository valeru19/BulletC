## Опасность биома. Сначала предупреждает, потом бьёт и игрока, и врагов.
## Док: docs/DESIGN_BIBLE.md › 1. Шкала, этажи, сложность
extends StaticBody3D

const Config := preload("res://scripts/data/config.gd")
const RunState := preload("res://scripts/runtime/run_state.gd")

var kind: StringName = &"plate"
var push: float = 1.0
var axis: float = 0.0
var armed: bool = true
var _clock: float = 0.0
var _fuse: float = 0.0
var _fusing: bool = false
var _scan: float = 0.0
var _mesh: MeshInstance3D
var _material: StandardMaterial3D
var _shadow: MeshInstance3D


## Собирает ловушку этажа и включает её вид.
func _ready() -> void:
	add_to_group(&"hazards")
	collision_layer = 0
	collision_mask = 0
	_build()


## Выключает ловушку после зачистки.
func disarm() -> void:
	armed = false
	if _material != null:
		_material.emission_energy_multiplier = 0.15


## Ловушка принимает урон и может погаснуть.
func take_damage(_amount: int) -> void:
	if kind == &"gas":
		_arm_fuse()


## Крутит плиту, газ, обломок или ленту.
func _physics_process(delta: float) -> void:
	if not armed or not RunState.is_running(get_tree()):
		return
	_clock += delta
	match kind:
		&"plate":
			_plate()
		&"fire":
			if _clock >= Config.HAZARD_FIRE_TICK:
				_clock = 0.0
				_hurt(Config.HAZARD_FIRE_DAMAGE, "лужа")
		&"gas":
			_gas(delta)
		&"debris":
			_debris()
		&"belt":
			_belt()


## Плита бьёт того, кто на ней стоит.
func _plate() -> void:
	var cycle := Config.HAZARD_PLATE_OFF + Config.HAZARD_PLATE_WARN + Config.HAZARD_PLATE_ON
	var at := fmod(_clock, cycle)
	var warning := at >= Config.HAZARD_PLATE_OFF and at < Config.HAZARD_PLATE_OFF + Config.HAZARD_PLATE_WARN
	var hot := at >= Config.HAZARD_PLATE_OFF + Config.HAZARD_PLATE_WARN
	_paint(Color(0.2, 0.85, 1.0) if warning or hot else Color(0.15, 0.25, 0.35), 2.4 if hot else 0.4)
	if hot and at - get_physics_process_delta_time() < Config.HAZARD_PLATE_OFF + Config.HAZARD_PLATE_WARN:
		_hurt(Config.HAZARD_PLATE_DAMAGE, "плита")


## Газ снимает здоровье тем, кто внутри.
func _gas(delta: float) -> void:
	_scan += delta
	if not _fusing and _scan >= 0.12:
		_scan = 0.0
		if _near_anybody(Config.HAZARD_GAS_RANGE):
			_arm_fuse()
	if not _fusing:
		return
	_fuse -= delta
	_paint(Color(1.0, 0.25, 0.15), 2.0 if fmod(_fuse, 0.16) > 0.08 else 0.3)
	if _fuse > 0.0:
		return
	var effects := get_tree().get_first_node_in_group(&"effects")
	if effects != null:
		effects.call(&"explode", global_position, self, 0.85)
	queue_free()


## Обломок падает по таймеру.
func _debris() -> void:
	var cycle := Config.HAZARD_DEBRIS_GAP + Config.HAZARD_DEBRIS_WARN
	var at := fmod(_clock, cycle)
	var falling := at >= Config.HAZARD_DEBRIS_GAP
	if _shadow != null:
		_shadow.visible = falling
	if falling and at - get_physics_process_delta_time() < Config.HAZARD_DEBRIS_GAP:
		_hurt(Config.HAZARD_DEBRIS_DAMAGE, "обломок")


## Лента толкает того, кто на ней стоит.
func _belt() -> void:
	var along := Vector3(push, 0.0, 0.0) if axis < 0.5 else Vector3(0.0, 0.0, push)
	var step := along * Config.HAZARD_BELT_PUSH * get_physics_process_delta_time()
	for body: Node3D in _bodies(Config.HAZARD_RADIUS):
		var actor := body as CharacterBody3D
		if actor != null:
			actor.move_and_collide(step)
		else:
			body.global_position += step
	if _clock >= Config.HAZARD_BELT_TICK:
		_clock = 0.0
		_hurt(Config.HAZARD_BELT_DAMAGE, "лента")


## Заводит таймер до удара.
func _arm_fuse() -> void:
	if _fusing:
		return
	_fusing = true
	_fuse = Config.HAZARD_GAS_FUSE


## Снимает здоровье тому, кто попал в ловушку.
func _hurt(amount: int, source: String) -> void:
	for body: Node3D in _bodies(Config.HAZARD_RADIUS):
		if body.is_in_group(&"player"):
			body.call(&"take_damage", amount, source)
		elif body.has_method(&"take_damage"):
			body.call(&"take_damage", amount)


## Кто-то есть в радиусе.
func _near_anybody(radius: float) -> bool:
	return not _bodies(radius).is_empty()


## Тела в радиусе: игрок и враги.
func _bodies(radius: float) -> Array[Node3D]:
	var found: Array[Node3D] = []
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player != null and _close(player, radius):
		found.append(player)
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Node3D
		if enemy != null and _close(enemy, radius):
			found.append(enemy)
	return found


## Тело внутри радиуса по полу.
func _close(body: Node3D, radius: float) -> bool:
	var offset := global_position - body.global_position
	offset.y = 0.0
	return offset.length() <= radius


## Собирает сетку под вид ловушки.
func _build() -> void:
	_material = StandardMaterial3D.new()
	_material.emission_enabled = true
	_mesh = MeshInstance3D.new()
	_mesh.material_override = _material
	add_child(_mesh)
	if kind == &"gas":
		collision_layer = Config.LAYER_COVER
		var shape_node := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = 0.28
		shape.height = 0.9
		shape_node.shape = shape
		shape_node.position.y = 0.45
		add_child(shape_node)
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.28
		mesh.bottom_radius = 0.28
		mesh.height = 0.9
		_mesh.mesh = mesh
		_mesh.position.y = 0.45
		_paint(Color(0.55, 0.75, 0.45), 0.5)
	elif kind == &"debris":
		var disc := CylinderMesh.new()
		disc.top_radius = 0.7
		disc.bottom_radius = 0.7
		disc.height = 0.05
		_shadow = MeshInstance3D.new()
		_shadow.mesh = disc
		var shade := StandardMaterial3D.new()
		shade.albedo_color = Color(0.02, 0.02, 0.03)
		_shadow.material_override = shade
		_shadow.position.y = 0.04
		_shadow.visible = false
		add_child(_shadow)
		_paint(Color(0.25, 0.25, 0.28), 0.2)
		var chip := BoxMesh.new()
		chip.size = Vector3(0.35, 0.15, 0.35)
		_mesh.mesh = chip
		_mesh.position.y = 0.1
	elif kind == &"belt":
		var box := BoxMesh.new()
		box.size = Vector3(1.6, 0.06, 0.7)
		_mesh.mesh = box
		_mesh.position.y = 0.04
		_paint(Color(0.85, 0.65, 0.15), 0.6)
	elif kind == &"fire":
		var disc := CylinderMesh.new()
		disc.top_radius = 0.75
		disc.bottom_radius = 0.75
		disc.height = 0.06
		_mesh.mesh = disc
		_mesh.position.y = 0.04
		_paint(Color(0.95, 0.35, 0.08), 1.4)
	else:
		var box := BoxMesh.new()
		box.size = Vector3(1.3, 0.08, 1.3)
		_mesh.mesh = box
		_mesh.position.y = 0.05
		_paint(Color(0.15, 0.25, 0.35), 0.4)


## Красит ловушку.
func _paint(color: Color, energy: float) -> void:
	if _material == null:
		return
	_material.albedo_color = color
	_material.emission = color
	_material.emission_energy_multiplier = energy
