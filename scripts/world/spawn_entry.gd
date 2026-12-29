## Вход одного рядового: дверь, спуск по верёвке или выход из-за ящика. Пока входит, бить нельзя.
## Не узел. Зовёт wave_manager (выпуск групп). Дверь как меш — door.gd, сюда не входит.
## Док: docs/IMPLEMENTED.md
extends Object

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")


## Тело ещё входит и не бьёт.
static func locked(body: Object) -> bool:
	if body == null or not is_instance_valid(body):
		return false
	return float(body.get_meta(&"spawn_lock", 0.0)) > 0.0


## Этот вид может спускаться по верёвке.
static func can_rope(kind: String) -> bool:
	return kind == "runner" or kind == "swarm" or kind == "charger"


## Шаг входа: спуск или выход из-за ящика.
static func tick(body: Node3D, delta: float) -> void:
	if not locked(body):
		return
	var left := float(body.get_meta(&"spawn_lock", 0.0)) - delta
	body.set_meta(&"spawn_lock", left)
	var via := StringName(body.get_meta(&"spawn_via", &"door"))
	if via == &"rope":
		var to := body.get_meta(&"spawn_to") as Vector3
		var from_y := 4.2
		var span := maxf(0.2, float(body.get_meta(&"spawn_span", 1.8)))
		var t := clampf(1.0 - left / span, 0.0, 1.0)
		var place := to
		place.y = lerpf(from_y, to.y, t)
		body.global_position = place
		_rope_line(body, Vector3(to.x, from_y, to.z), place)
	if left > 0.0:
		return
	body.set_meta(&"spawn_lock", 0.0)
	if body.has_meta(&"rope_mesh"):
		var line: Node = body.get_meta(&"rope_mesh")
		if line != null and is_instance_valid(line):
			line.queue_free()
		body.remove_meta(&"rope_mesh")


## Рисует или обновляет отрезок верёвки от потолка до текущего положения тела.
static func _rope_line(body: Node3D, top: Vector3, at: Vector3) -> void:
	var mesh: MeshInstance3D = null
	if body.has_meta(&"rope_mesh"):
		mesh = body.get_meta(&"rope_mesh") as MeshInstance3D
	if mesh == null or not is_instance_valid(mesh):
		mesh = MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.04, 1.0, 0.04)
		mesh.mesh = box
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.45, 0.38, 0.28)
		mesh.material_override = mat
		body.get_parent().add_child(mesh)
		body.set_meta(&"rope_mesh", mesh)
	var mid := (top + at) * 0.5
	mesh.global_position = mid
	mesh.scale = Vector3(1.0, maxf(0.1, top.y - at.y), 1.0)
