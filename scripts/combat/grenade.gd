## Граната в полёте: летит по дуге и взрывается в точке падения или у стены.
## extends Node3D. Создают герой (ручная граната), weapon_burst.gd (гранатомёт), гранатомётчик и босс.
## Док: docs/DESIGN_BIBLE.md › 5. Оружие › Гранатомёт; docs/WEAPONS.md › 6. Взрывы
extends Node3D

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает run_state.gd (состояние операции).
const RunState := preload("res://scripts/runtime/run_state.gd")

## Точка старта дуги.
var _from: Vector3
## Точка падения дуги. Стена может сдвинуть её ближе.
var _to: Vector3
## Сколько секунд граната уже летит.
var _age: float = 0.0
## Взрыв уже вызван, полёт больше не идёт.
var _spent: bool = false
## Урон взрыва по телам. Ноль — effects.gd берёт свой обычный взрыв.
var _blast_damage: int = 0
## Радиус взрыва. Ноль вместе с уроном — обычный взрыв effects.gd.
var _blast_radius: float = 0.0
## Урон взрыва по укрытиям.
var _cover_damage: int = 0
## Зажигательная граната: effects.gd читает это поле при взрыве.
var incendiary: bool = false


## Ставит гранату в группу и собирает светящуюся сетку.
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


## Запоминает дугу и числа взрыва и ставит гранату в точку старта.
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


## Летит по дуге и в конце вызывает взрыв через effects.gd. Стена обрывает дугу раньше.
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


## Луч по твёрдым телам: стена останавливает дугу и взрывает гранату у точки удара.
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


## Бой идёт: полёт и взрыв имеют смысл.
func _match_running() -> bool:
	return RunState.is_running(get_tree())
