## Дверь в стене: выход игрока или вход противника.
## Док: docs/IMPLEMENTED.md › Арены
extends Node3D

const Config := preload("res://scripts/data/config.gd")
const RunState := preload("res://scripts/runtime/run_state.gd")

var target_id: int = -1
var title: String = ""
var role: StringName = &"player"
var lit: bool = false
var wall: StringName = &"n"

var _mesh: MeshInstance3D
var _material: StandardMaterial3D
var _pulse: float = 0.0


## Собирает проём в стене.
func _ready() -> void:
	add_to_group(&"doors")
	if role == &"enemy":
		add_to_group(&"enemy_doors")
	_mesh = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(Config.DOOR_GAP, 2.4, 0.18)
	_mesh.mesh = box
	_mesh.position = Vector3(0.0, 1.2, 0.0)
	_material = StandardMaterial3D.new()
	_paint()
	_mesh.material_override = _material
	add_child(_mesh)
	if wall == &"e" or wall == &"w":
		rotation.y = PI * 0.5


## После зачистки подсвечивает выход игрока.
func light_up() -> void:
	if role != &"player":
		return
	lit = true
	_paint()


func _process(delta: float) -> void:
	if not lit or _material == null:
		return
	_pulse += delta * 3.0
	_material.emission_energy_multiplier = 1.2 + 0.8 * absf(sin(_pulse))


func _paint() -> void:
	if _material == null:
		return
	var color := Config.DOOR_PLAYER_COLOR if role == &"player" else Config.DOOR_ENEMY_COLOR
	_material.albedo_color = color
	_material.emission_enabled = true
	_material.emission = color
	_material.emission_energy_multiplier = 1.6 if lit or role == &"enemy" else 0.35


## Рядом с игроком и по E переходит в следующую помещение, если дверь игрока открыта.
func _physics_process(_delta: float) -> void:
	if role != &"player" or not lit:
		return
	if not RunState.is_running(get_tree()):
		return
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		return
	var distance := global_position.distance_to(player.global_position)
	if distance > 2.4:
		return
	var pressed := Input.is_action_just_pressed(&"interact")
	if distance > 1.25 and not pressed:
		return
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		return
	if target_id < 0:
		flow.call(&"finish_floor")
	else:
		flow.call(&"travel", target_id)
