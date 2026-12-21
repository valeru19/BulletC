## Брошенная граната. Летит по дуге GRENADE_TIME, затем просит эффекты взорваться.
## Док: docs/DESIGN_BIBLE.md › 5. Оружие › Гранатомёт
## Мир помещения. Ставит main.gd при входе.
extends Node3D

const Config := preload("res://scripts/data/config.gd")
const RunState := preload("res://scripts/runtime/run_state.gd")

var _from: Vector3
var _to: Vector3
var _age: float = 0.0
var _spent: bool = false
var _blast_damage: int = 0
var _blast_radius: float = 0.0
var _cover_damage: int = 0
var incendiary: bool = false


## Собирает сетку гранаты.
func _ready() -> void:
	add_to_group(&"grenades")
	var mesh_node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.18
	mesh.height = 0.36
	mesh_node.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Config.ENEMY_BULLET_COLOR
	material.emission_enabled = true
	material.emission = Config.ENEMY_BULLET_COLOR
	mesh_node.material_override = material
	add_child(mesh_node)


## Бросает гранату по дуге в точку.
func launch(
	from_position: Vector3,
	to_position: Vector3,
	blast_damage: int = 0,
	blast_radius: float = 0.0,
	cover_damage: int = 0,
) -> void:
	_from = from_position
	_to = to_position
	_blast_damage = blast_damage
	_blast_radius = blast_radius
	_cover_damage = cover_damage
	_from.y = Config.BULLET_HEIGHT
	_to.y = 0.2
	global_position = _from


## Летит и взрывается в конце дуги.
func _physics_process(delta: float) -> void:
	if _spent or not _match_running():
		return
	_age += delta
	var ratio: float = clampf(_age / Config.GRENADE_TIME, 0.0, 1.0)
	var flat := _from.lerp(_to, ratio)
	flat.y += sin(ratio * PI) * 2.2
	global_position = flat
	if ratio < 1.0:
		return
	_spent = true
	var effects := get_tree().get_first_node_in_group(&"effects")
	if effects != null and _blast_damage > 0:
		effects.call(&"explode_tuned", _to, self, _blast_radius, _blast_damage, _cover_damage)
	elif effects != null:
		effects.call("explode", _to, self)
	queue_free()


## Бой идёт, взрыв имеет смысл.
func _match_running() -> bool:
	return RunState.is_running(get_tree())
