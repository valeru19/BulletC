## Расстановка проёмов помещения и открытие выхода после зачистки.
## Узел двери — door.gd (рамка и переход). extends RefCounted. Поле main.portals.
## Док: docs/IMPLEMENTED.md
extends RefCounted

## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")

## Узел сцены, на который ставятся двери.
var host: Node


## Запоминает узел сцены для постановки дверей.
func setup(p_host: Node) -> void:
	host = p_host


## После зачистки открывает выходы.
func open_doors() -> void:
	if host == null:
		return
	var layout: Dictionary = { }
	if SceneContext.current != null:
		layout = SceneContext.current.layout
	var fill: RefCounted = null if SceneContext.current == null else SceneContext.current.fill
	open(host, layout, fill)


## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает door.gd.
const DoorScript := preload("res://scripts/world/room/door.gd")
## Подключает layout.gd.
const Layout := preload("res://scripts/world/room/layout.gd")


## Мир: центр проёма на контуре стены.
static func world(row: Dictionary) -> Vector3:
	var wall := StringName(row.get("wall", &"n"))
	var x := float(row.get("x", 0)) * Config.GRID_STEP
	var z := float(row.get("z", 0)) * Config.GRID_STEP
	var half := Config.GRID_STEP * 0.5
	match wall:
		&"s":
			return Vector3(x, 0.0, z + half)
		&"e":
			return Vector3(x + half, 0.0, z)
		&"w":
			return Vector3(x - half, 0.0, z)
		_:
			return Vector3(x, 0.0, z - half)


## Точка сразу за проёмом, внутри пола.
static func inside(row: Dictionary) -> Vector3:
	var at := world(row)
	var wall := StringName(row.get("wall", &"n"))
	match wall:
		&"s":
			at.z -= 1.2
		&"e":
			at.x -= 1.2
		&"w":
			at.x += 1.2
		_:
			at.z += 1.2
	at.y = 0.9
	return at


## Ставит выход игрока, вход противника и отдельную входную дверь.
static func place(host: Node, layout: Dictionary) -> void:
	host.call(&"free_group", &"doors")
	for row: Dictionary in layout.get("player_doors", layout.get("doors", [])):
		add(host, row, &"player", layout)
	for row: Dictionary in layout.get("enemy_doors", []):
		add(host, row, &"enemy", layout)
	var entry: Dictionary = layout.get("entry_door", { })
	if not entry.is_empty():
		add(host, entry, &"entry", layout)


## Один проём: скрипт door.gd, роль и стена из штампа.
static func add(host: Node3D, row: Dictionary, role: StringName, layout: Dictionary = { }) -> void:
	var door := Node3D.new()
	door.set_script(DoorScript)
	door.set(&"role", role)
	door.set(&"wall", StringName(row.get("wall", &"n")))
	var cell := Vector2i(int(row.get("x", 0)), int(row.get("z", 0)))
	var zone_of: Dictionary = layout.get("zone_of", { })
	door.set(&"zone", int(row.get("room", zone_of.get(cell, -1))))
	door.position = world(row)
	host.add_child(door)


## После зачистки: гасит створ, подписывает выходы, light_up без телепорта.
static func open(host: Node, layout: Dictionary, fill: RefCounted) -> void:
	host.call(&"free_group", &"gates")
	var run = null if SceneContext.current == null else SceneContext.current.room_run
	if run != null:
		run.calm_turrets()
	var flow := host.get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		return
	var node: Dictionary = flow.call(&"current_node")
	if node.is_empty():
		return
	if host.get_tree().get_nodes_in_group(&"doors").is_empty():
		place(host, layout)
	var nxt: Array = node["next"]
	var player_doors: Array = []
	for item in host.get_tree().get_nodes_in_group(&"doors"):
		if StringName(item.get(&"role")) == &"player":
			player_doors.append(item)
	for index: int in player_doors.size():
		var door: Node = player_doors[index]
		if nxt.is_empty():
			door.set(&"target_id", -1)
			door.set(&"title", "Дальше")
		elif index < nxt.size():
			var target := int(nxt[index])
			var target_row: Dictionary = flow.call(&"node_at", target)
			var hidden := (
				bool(target_row.get("hidden", false)) and not bool(flow.call(&"seen", target))
			)
			var kind := StringName(target_row.get("type", &"combat"))
			door.set(&"target_id", target)
			door.set(&"title", Layout.room_title(kind, hidden))
		if door.has_method(&"light_up"):
			door.call(&"light_up")
	if fill != null:
		fill.furnish(flow, node)
