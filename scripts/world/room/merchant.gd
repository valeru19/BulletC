## Снабженец в пункте снабжения: покупка за Средства, панель сбоку, бой не на паузе.
## Ряды считает room_fill.gd (награды и покупки). extends Node3D. Ставит furnish (расстановка тумб).
## Док: docs/BALANCE.md
extends Node3D

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает run_state.gd (состояние операции).
const RunState := preload("res://scripts/runtime/run_state.gd")
## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")

## Покупка снимает ряд. У снабженца ряды остаются, флаг не используется телом.
var once: bool = false
## Пункт открыт на этом объекте. Закрытый снабженец серый и панель не открывает.
var open: bool = true
## Ряды, которые сейчас продаются.
var rows: Array = []


## Собирает снабженца и его ряды.
func _ready() -> void:
	add_to_group(&"goods")
	var mesh := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.35
	capsule.height = 1.5
	mesh.mesh = capsule
	mesh.position = Vector3(0.0, 0.75, 0.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = Config.UI_NEON if open else Color(0.35, 0.35, 0.38)
	material.emission_enabled = open
	material.emission = Config.UI_NEON
	mesh.material_override = material
	add_child(mesh)


## Перечитывает ряды после покупки, не внутри сигнала кнопки.
func refresh_rows() -> void:
	var panel := get_tree().get_first_node_in_group(&"offers")
	if panel == null:
		return
	if SceneContext.current != null and SceneContext.current.fill != null:
		rows = SceneContext.current.fill.call(&"_merchant_rows", RandomNumberGenerator.new())
	panel.call(&"show_rows", _stall_title(), trade_rows(), self)


## Заголовок пункта снабжения с текущими Средствами.
func _stall_title() -> String:
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	var purse := 0
	if weapon != null:
		purse = int(weapon.get(&"scrap"))
	return "Пункт снабжения. Средства: %d" % purse


## Ряды, которые сейчас можно купить.
func trade_rows() -> Array:
	return rows.duplicate()


## Рядом с игроком открывает боковую панель рядов.
func _physics_process(_delta: float) -> void:
	if not open or not RunState.is_running(get_tree()):
		return
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	var panel := get_tree().get_first_node_in_group(&"offers")
	if player == null or panel == null:
		return
	var distance := global_position.distance_to(player.global_position)
	if panel.visible and panel.get("source") == self and distance > 3.2:
		panel.call(&"hide_offers")
		return
	if distance > 2.0 or not Input.is_action_just_pressed(&"interact"):
		return
	refresh_rows()
