## Сущность: граната в полёте (ручная G или выстрел гранатомёта). Летит по дуге, затем взрыв через
## effects.
## Не склад пуль. Урон по укрытиям режется слоями — правило одно с бочкой и подрывником.
## Док: docs/DESIGN_BIBLE.md › 5. Оружие › Гранатомёт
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
	if _clip_wall(global_position, flat):
		return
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


## Капитальная стена и целый тонкий сегмент останавливают дугу. Окно и проём — нет.
func _clip_wall(from: Vector3, to: Vector3) -> bool:
	var world := get_world_3d()
	if world == null:
		return false
	var a := from
	var b := to
	a.y = Config.BULLET_HEIGHT
	b.y = Config.BULLET_HEIGHT
	var ray := PhysicsRayQueryParameters3D.create(a, b)
	ray.collision_mask = Config.MASK_SOLID
	ray.collide_with_bodies = true
	ray.hit_from_inside = true
	var hit := world.direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return false
	var at: Vector3 = hit.get("position", to)
	var n: Vector3 = hit.get("normal", Vector3.ZERO)
	if n.length_squared() < 0.01:
		n = (from - to)
	if n.length_squared() < 0.01:
		n = Vector3.UP
	at += n.normalized() * 0.28
	at.y = 0.2
	_to = at
	global_position = at
	_spent = true
	var effects := get_tree().get_first_node_in_group(&"effects")
	if effects != null and _blast_damage > 0:
		effects.call(&"explode_tuned", _to, self, _blast_radius, _blast_damage, _cover_damage)
	elif effects != null:
		effects.call("explode", _to, self)
	queue_free()
	return true


## Бой идёт, взрыв имеет смысл.
func _match_running() -> bool:
	return RunState.is_running(get_tree())
