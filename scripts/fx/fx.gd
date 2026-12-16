## Одна картинка из пула. Летит со своей скоростью и возвращается в пул.
extends Node3D

const Config := preload("res://scripts/data/config.gd")

var pool: Node = null
var _life: float = 0.0
var _kind: StringName = &"spark"
var _velocity: Vector3 = Vector3.ZERO
var _mesh: MeshInstance3D


func _ready() -> void:
	_mesh = MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.06
	mesh.height = 0.12
	_mesh.mesh = mesh
	var material := StandardMaterial3D.new()
	material.emission_enabled = true
	material.emission_energy_multiplier = 2.0
	_mesh.material_override = material
	add_child(_mesh)


func launch(kind: StringName, place: Vector3, color: Color, impulse: Vector3, life: float) -> void:
	_kind = kind
	_life = life
	_velocity = impulse
	visible = true
	global_position = place
	var material := _mesh.material_override as StandardMaterial3D
	material.albedo_color = color
	material.emission = color
	_mesh.scale = Vector3(0.35, 0.35, 0.7) if kind == &"casing" or kind == &"chunk" else Vector3.ONE
	_mesh.position = Vector3.ZERO


func _physics_process(delta: float) -> void:
	_life -= delta
	if _kind == &"spark" or _kind == &"chip" or _kind == &"casing" or _kind == &"chunk":
		_velocity.y -= 6.0 * delta
		global_position += _velocity * delta
		_mesh.scale = Vector3.ONE * clampf(_life / Config.FX_LIFETIME, 0.25, 1.0)
	if _life > 0.0:
		return
	if pool != null:
		pool.call("release", self)
	else:
		queue_free()
