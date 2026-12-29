## Ящик осады: открывается клавишей взаимодействия, кладёт ствол и патроны.
## Ставит siege_boxes.gd. Вид: волновой, промежуточный или последний.
## Док: docs/GLOSSARY.md; docs/IMPLEMENTED.md › Мир и состояния
extends Node3D

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает relics.gd (карточки стволов).
const Relics := preload("res://scripts/data/relics.gd")
## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")

## Вид ящика: волновой, промежуточный или последний.
var crate_kind: StringName = &"wave"
## Номер волны, после которой стоит ящик.
var wave_n: int = 0
## Треть осады: склад, цех или двор. От неё зависит добыча.
var third: int = 0
## Ящик уже открыт.
var _open: bool = false


## Сетка ящика.
func _ready() -> void:
	add_to_group(&"siege_crates")
	var mesh_node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.9, 0.55, 0.7)
	mesh_node.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.72, 0.55, 0.22) if crate_kind == &"last" else Color(
		0.55,
		0.4,
		0.18,
	)
	material.emission_enabled = true
	material.emission = material.albedo_color
	mesh_node.material_override = material
	add_child(mesh_node)


## Открытие у ящика, если рядом и нажато E.
func _physics_process(_delta: float) -> void:
	if _open:
		return
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		return
	if global_position.distance_to(player.global_position) > 2.0:
		return
	if not Input.is_action_just_pressed(&"interact"):
		return
	_open = true
	_dump()
	queue_free()


## Содержимое: оружие трети и патроны по таблице. Броски из потока добычи.
func _dump() -> void:
	var bag = null if SceneContext.current == null else SceneContext.current.loot
	if bag == null:
		return
	var place := global_position + Vector3(0.0, 0.0, 0.8)
	if crate_kind == &"mid":
		bag.spawn_pickup(&"ammo", place, 12, 0.0)
		if _roll() < 0.45:
			var board := get_tree().get_first_node_in_group(&"loadout")
			if board != null and int(board.get(&"kits")) >= Config.KIT_CAP:
				bag.spawn_pickup(&"ammo", place + Vector3(0.5, 0.0, 0.0), 8, 0.0)
			else:
				bag.spawn_pickup(&"kit", place + Vector3(0.5, 0.0, 0.0), 1, 0.0)
		return
	var pool := _guns()
	var id: StringName = pool[_index(pool.size())]
	bag.spawn_floor_gun(id, place, "rrrr", Relics.slot(id).get("reserve", 30) / 4)
	_ammo(bag, place + Vector3(0.7, 0.0, 0.0), crate_kind == &"last")


## Пул стволов ящика: последний ящик и треть волн задают набор.
func _guns() -> Array[StringName]:
	if crate_kind == &"last":
		return [&"dmr", &"sniper", &"launcher"]
	if third <= 0:
		return [&"smg", &"rifle", &"shotgun"]
	if third == 1:
		return [&"shotgun", &"dmr", &"machine_gun"]
	return [&"dmr", &"sniper", &"launcher"]


## Кладёт патроны у ящика. Последний ящик даёт все типы, иначе бросок по таблице.
func _ammo(bag: Variant, place: Vector3, all_types: bool) -> void:
	if all_types:
		bag.spawn_pickup(&"ammo", place, 20, 0.0)
		bag.spawn_pickup(&"box", place + Vector3(0.4, 0.0, 0.2), 10, 0.0, &"rifle", &"ap")
		bag.spawn_pickup(&"box", place + Vector3(0.8, 0.0, 0.2), 8, 0.0, &"rifle", &"fire")
		bag.spawn_pickup(&"grenade", place + Vector3(0.2, 0.0, 0.5), 1, 0.0)
		bag.spawn_pickup(&"box", place + Vector3(0.6, 0.0, 0.5), 2, 0.0, &"launcher", &"shrap")
		return
	var roll := _roll()
	if roll < 0.60:
		bag.spawn_pickup(&"ammo", place, 16, 0.0)
	elif roll < 0.85:
		bag.spawn_pickup(&"box", place, 10, 0.0, &"rifle", &"ap")
	elif roll < 0.95:
		bag.spawn_pickup(&"box", place, 8, 0.0, &"rifle", &"fire")
	else:
		if _roll() < 0.5:
			bag.spawn_pickup(&"grenade", place, 1, 0.0)
		else:
			bag.spawn_pickup(&"box", place, 1, 0.0, &"launcher", &"shrap")


## Бросок из потока loot узла осады, не randf.
func _roll() -> float:
	var siege := get_tree().get_first_node_in_group(&"siege")
	if siege != null and siege.has_method(&"loot_roll"):
		return float(siege.call(&"loot_roll"))
	return 0.0


## Индекс предмета из того же потока добычи.
func _index(count: int) -> int:
	var siege := get_tree().get_first_node_in_group(&"siege")
	if siege != null and siege.has_method(&"loot_index"):
		return int(siege.call(&"loot_index", count))
	return 0
