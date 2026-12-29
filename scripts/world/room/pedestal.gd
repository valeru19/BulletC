## Тумба: ящик зачистки, тайник или медпункт. Клавиша взаимодействия открывает список справа.
## Какие ряды лежат — room_fill.gd (награды). extends Node3D. Не снабженец (merchant.gd).
## Док: docs/IMPLEMENTED.md
extends Node3D

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает run_state.gd (состояние операции).
const RunState := preload("res://scripts/runtime/run_state.gd")
## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")

## После взятия тумба снимается. У ящика зачистки ряды остаются, пока не пусто.
var once: bool = true
## Заголовок боковой панели.
var offer_title: String = "Награда"
## Вид тумбы: зачистка, медпункт или тайник.
var kind: StringName = &""
## Ряды награды, которые ещё не взяты.
var rows: Array = []


## Собирает тумбу и ждёт игрока.
func _ready() -> void:
	add_to_group(&"goods")
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.8, 0.9, 0.8)
	mesh.mesh = box
	mesh.position = Vector3(0.0, 0.45, 0.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = Config.UI_AMBER
	material.emission_enabled = true
	material.emission = Config.UI_AMBER
	material.emission_energy_multiplier = 1.2
	mesh.material_override = material
	add_child(mesh)


## Рядом с игроком показывает ряды награды.
func _physics_process(_delta: float) -> void:
	if not RunState.is_running(get_tree()):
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
	if rows.is_empty():
		return
	if kind == &"clearance":
		_take_clearance()
		return
	panel.call(&"show_rows", offer_title, rows, self)


## Ящик зачистки отдаёт всё сразу. Что не влезло — остаётся на повторное нажатие.
func _take_clearance() -> void:
	if SceneContext.current == null or SceneContext.current.fill == null:
		return
	var left: Array = []
	for row: Variant in rows:
		if not (row is Dictionary):
			continue
		if not bool(SceneContext.current.fill.apply_offer(row)):
			left.append(row)
	rows = left
	var rules := get_tree().get_first_node_in_group(&"flow")
	if rules != null and rules.has_method(&"set_crate_rows"):
		rules.call(&"set_crate_rows", rows)
	if rows.is_empty():
		if rules != null:
			rules.call(&"mark_reward")
		queue_free()


## После взятия ряда: остаток остаётся, пустой ящик снимается.
func consume_offer(index: int) -> void:
	if index < 0 or index >= rows.size():
		return
	rows.remove_at(index)
	var rules := get_tree().get_first_node_in_group(&"flow")
	if kind == &"clearance" and rules != null and rules.has_method(&"set_crate_rows"):
		rules.call(&"set_crate_rows", rows)
	if rows.is_empty():
		if rules != null:
			rules.call(&"mark_reward")
		queue_free()
