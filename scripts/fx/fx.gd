## Одна картинка эффекта: искра, кровь, кусок, гильза, след. Часть effects.gd, не узел сцены сам по себе.
## Летит и возвращается в пул. Кровь не гаснет по таймеру — вытесняется новым следом.
## Док: docs/DESIGN_BIBLE.md › 9. Кровь
extends Node3D

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")

## Пул, в который вернуть тело после срока жизни.
var pool: Node = null
## Сколько ещё жить искре, гильзе или обломку.
var _life: float = 0.0
## Вид картинки: spark, blood, gore, casing, chunk, chip, decal.
var _kind: StringName = &"spark"
## Скорость полёта искры, куска или гильзы.
var _velocity: Vector3 = Vector3.ZERO
## Кусок уже лёг на пол.
var _settled: bool = false
## Сетка картинки.
var _mesh: MeshInstance3D


## Готовит короткую вспышку света.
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


## Показывает вспышку в точке и гасит её по таймеру.
func launch(kind: StringName, place: Vector3, color: Color, impulse: Vector3, life: float) -> void:
	_kind = kind
	_life = life
	_velocity = impulse
	_settled = false
	visible = true
	var material := _mesh.material_override as StandardMaterial3D
	material.albedo_color = color
	if kind == &"blood":
		global_position = Vector3(place.x, Config.GORE_FLOOR_Y, place.z)
		_ensure_disc()
		_mesh.scale = Vector3.ONE
		_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		material.emission_enabled = false
		material.emission_energy_multiplier = 0.0
	else:
		global_position = place
		_ensure_ball()
		_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 2.0
		if kind == &"gore":
			_mesh.scale = Vector3(0.4, 0.4, 0.4)
		elif kind == &"casing" or kind == &"chunk":
			_mesh.scale = Vector3(0.35, 0.35, 0.7)
		else:
			_mesh.scale = Vector3.ONE
	_mesh.position = Vector3.ZERO


## Ставит плоский диск для лужи крови.
func _ensure_disc() -> void:
	if _mesh.mesh is CylinderMesh:
		return
	var disc := CylinderMesh.new()
	disc.top_radius = 0.42
	disc.bottom_radius = 0.42
	disc.height = 0.02
	_mesh.mesh = disc


## Ставит сферу для искры, куска, гильзы и следа.
func _ensure_ball() -> void:
	if _mesh.mesh is SphereMesh:
		return
	var ball := SphereMesh.new()
	ball.radius = 0.06
	ball.height = 0.12
	_mesh.mesh = ball


## Доигрывает вспышку и прячет её.
func _physics_process(delta: float) -> void:
	if _kind == &"blood":
		return
	if _kind == &"gore":
		if not _settled:
			_velocity.y -= 6.0 * delta
			global_position += _velocity * delta
			if global_position.y <= Config.GORE_FLOOR_Y:
				global_position.y = Config.GORE_FLOOR_Y
				_velocity = Vector3.ZERO
				_settled = true
		return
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
