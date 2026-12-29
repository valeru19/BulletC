## Затемнение неоткрытых комнат и коридоров: тёмный пол, скрыты укрытия, враги, добыча, опасности.
## Держит room_run.gd (вход в помещение). extends RefCounted. Осада затемнение не включает.
## Док: docs/IMPLEMENTED.md
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает room_shape.gd (маска формы помещения).
const RoomShape := preload("res://scripts/world/room/room_shape.gd")
## Подключает enemy_silhouette.gd (силуэт тела).
const EnemySilhouette := preload("res://scripts/actors/enemies/core/enemy_silhouette.gd")

## Открытые номера комнат и коридоров.
var opened: Dictionary = { }
## Сетка текущего помещения.
var _layout: Dictionary = { }
## Клетка героя на прошлом тике. Смена клетки запускает лучи взгляда.
var _cell: Vector2i = Vector2i(9999, 9999)
## Тёмные плиты пола по номеру зоны.
var _planes: Dictionary = { }
## Узел помещения, на котором лежит затемнение.
var _host: Node3D
## Затемнение включено. В осаде выключено.
var _on: bool = false


## Включает затемнение на новой сетке. Осада затемнение не включает.
func bind(host: Node3D, layout: Dictionary) -> void:
	clear()
	_host = host
	_layout = layout
	_on = not _siege()
	if not _on:
		return
	_build_planes()
	var entry := _id_of(RoomShape.cell_of(_player_pos()))
	if entry != -9999:
		opened[entry] = true
	_paint()


## Восстанавливает открытые комнаты и коридоры из сейва.
func restore_ids(ids: Array) -> void:
	opened.clear()
	for item: Variant in ids:
		opened[int(item)] = true
	_paint()


## Открывает все комнаты и коридоры сетки.
func open_all() -> void:
	opened.clear()
	var fog: Dictionary = _layout.get("fog_id", _layout.get("zone_of", { }))
	for cell: Variant in fog.keys():
		opened[int(fog[cell])] = true
	_paint()


## Номера открытых комнат и коридоров для сейва.
func export_ids() -> Array:
	var ids: Array = []
	for key: Variant in opened.keys():
		if bool(opened[key]):
			ids.append(int(key))
	return ids


## Точка в уже открытой комнате или коридоре. Без затемнения всегда да.
func is_open_at(at: Vector3) -> bool:
	if not _on:
		return true
	return bool(opened.get(_id_of(RoomShape.cell_of(at)), false))


## При смене клетки открывает текущую зону и соседнюю, если взгляд проходит проём.
func tick(player: Node3D) -> void:
	if not _on or player == null or _layout.is_empty():
		_tick_silhouettes(player)
		return
	var cell := RoomShape.cell_of(player.global_position)
	if cell != _cell:
		_cell = cell
		var here := _id_of(cell)
		if here != -9999:
			opened[here] = true
		_look(player, cell)
		_paint()
	_hide_movers()
	_tick_silhouettes(player)


## Снимает тёмные плиты и сбрасывает открытые зоны.
func clear() -> void:
	for key: Variant in _planes.keys():
		var mesh: Node = _planes[key]
		if mesh != null and is_instance_valid(mesh):
			mesh.queue_free()
	_planes.clear()
	opened.clear()
	_cell = Vector2i(9999, 9999)
	_on = false


## Луч из глаз героя к проёму соседней закрытой зоны. Прошёл — зона открывается.
func _look(player: Node3D, cell: Vector2i) -> void:
	var space := player.get_world_3d().direct_space_state
	if space == null:
		return
	var here := _id_of(cell)
	var neighbors := _neighbors(here)
	var eye := player.global_position
	eye.y = Config.FOG_EYE_Y
	for nid: int in neighbors:
		if bool(opened.get(nid, false)):
			continue
		var targets := _mouth_cells(here, nid)
		var rays := 0
		for target: Vector2i in targets:
			if rays >= Config.FOG_RAYS:
				break
			rays += 1
			var dest := RoomShape.world_cell(target, Config.FOG_FLOOR_Y)
			var q := PhysicsRayQueryParameters3D.create(eye, dest)
			q.collision_mask = Config.LAYER_WORLD
			q.exclude = [player.get_rid()]
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				opened[nid] = true
				break
			var at: Vector3 = hit.get("position", dest)
			if at.distance_to(dest) <= Config.GRID_STEP * 0.35:
				opened[nid] = true
				break


## Прячет тёмные плиты открытых зон и тела в закрытых зонах.
func _paint() -> void:
	for key: Variant in _planes.keys():
		var mesh := _planes[key] as Node3D
		if mesh == null:
			continue
		mesh.visible = not bool(opened.get(int(key), false))
	for group: StringName in [&"covers", &"pickups", &"goods", &"hazards", &"fixtures"]:
		for node in _tree_nodes(group):
			_hide_body(node as Node3D, not is_open_at((node as Node3D).global_position))
	_hide_movers()


## Прячет тела противника в закрытых зонах.
func _hide_movers() -> void:
	for node in _tree_nodes(&"enemies"):
		var body := node as Node3D
		if body == null:
			continue
		_hide_enemy(body, not is_open_at(body.global_position))


## Прячет или показывает укрытие, добычу, тумбу, опасность.
func _hide_body(body: Node3D, hide: bool) -> void:
	if body == null:
		return
	body.set_meta(&"fog_hide", hide)
	body.visible = not hide


## Тело противника остаётся в дереве. Меши гаснут в закрытой зоне; ночью видимость не возвращает.
func _hide_enemy(body: Node3D, hide: bool) -> void:
	body.set_meta(&"fog_hide", hide)
	body.visible = true
	var night := body.get_tree().get_first_node_in_group(&"night")
	var night_on := night != null and bool(night.call(&"active"))
	for child in body.get_children():
		if child is MeshInstance3D:
			var mesh := child as MeshInstance3D
			if _keep(mesh):
				continue
			if hide:
				mesh.visible = false
			elif not night_on:
				mesh.visible = true


## Меш, который затемнение не прячет: лазер, прицел, линия, рывок, портал, лампа.
func _keep(mesh: MeshInstance3D) -> bool:
	if mesh.has_meta(&"night_keep") or mesh.has_meta(&"fog_keep") or mesh.has_meta(&"warn_lamp"):
		return true
	var n := String(mesh.name)
	return n == "Laser" or n == "Aim" or n == "Line" or n.begins_with("Dash") or n == "Portal"


## Силуэт противника: зона открыта и ночью герой его видит. В осаде силуэт выключен.
func _tick_silhouettes(player: Node3D) -> void:
	if player == null:
		return
	var night := player.get_tree().get_first_node_in_group(&"night")
	var night_on := night != null and bool(night.call(&"active"))
	for node in _tree_nodes(&"enemies"):
		var body := node as Node3D
		if body == null:
			continue
		var open := is_open_at(body.global_position)
		var lit := true
		if night_on:
			lit = bool(night.call(&"player_sees", body))
		var show := open and lit and not bool(body.get_meta(&"fog_hide", false))
		if _siege():
			show = false
		EnemySilhouette.paint(body, show)


## Тёмные плиты пола по клеткам каждой комнаты и коридора.
func _build_planes() -> void:
	var fog: Dictionary = _layout.get("fog_id", _layout.get("zone_of", { }))
	var cells_of: Dictionary = { }
	for cell: Variant in fog.keys():
		var id := int(fog[cell])
		if not cells_of.has(id):
			cells_of[id] = []
		(cells_of[id] as Array).append(cell)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.01, 0.01, 0.012, 1.0)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	for id: Variant in cells_of.keys():
		var parent := Node3D.new()
		parent.name = "Fog_%d" % int(id)
		_host.add_child(parent)
		for cell: Variant in cells_of[id]:
			var mesh := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(Config.GRID_STEP * 0.98, 0.02, Config.GRID_STEP * 0.98)
			mesh.mesh = box
			mesh.material_override = mat
			mesh.position = RoomShape.world_cell(cell, Config.FOG_PLANE_Y)
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(mesh)
		_planes[int(id)] = parent


## Номер зоны затемнения клетки. Вне пола — особое значение.
func _id_of(cell: Vector2i) -> int:
	var fog: Dictionary = _layout.get("fog_id", _layout.get("zone_of", { }))
	if not fog.has(cell):
		return -9999
	return int(fog[cell])


## Соседние зоны затемнения, которые касаются текущей.
func _neighbors(here: int) -> Array[int]:
	var out: Array[int] = []
	var seen: Dictionary = { }
	var fog: Dictionary = _layout.get("fog_id", _layout.get("zone_of", { }))
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for cell: Variant in fog.keys():
		if int(fog[cell]) != here:
			continue
		for d: Vector2i in dirs:
			var nxt: Vector2i = cell + d
			if not fog.has(nxt):
				continue
			var nid := int(fog[nxt])
			if nid == here or seen.has(nid):
				continue
			seen[nid] = true
			out.append(nid)
	return out


## Клетки соседней зоны у границы с текущей — цели лучей взгляда.
func _mouth_cells(here: int, nid: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var fog: Dictionary = _layout.get("fog_id", _layout.get("zone_of", { }))
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for cell: Variant in fog.keys():
		if int(fog[cell]) != nid:
			continue
		for d: Vector2i in dirs:
			var nxt: Vector2i = cell + d
			if fog.has(nxt) and int(fog[nxt]) == here:
				cells.append(cell)
				break
		if cells.size() >= Config.FOG_RAYS:
			break
	return cells


## Позиция героя. Нет героя — ноль.
func _player_pos() -> Vector3:
	if _host == null:
		return Vector3.ZERO
	var player := _host.get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		return Vector3.ZERO
	return player.global_position


## Узлы группы на дереве сцены.
func _tree_nodes(group: StringName) -> Array:
	if _host == null:
		return []
	return _host.get_tree().get_nodes_in_group(group)


## Сейчас идёт осада.
func _siege() -> bool:
	if _host == null:
		return false
	var siege := _host.get_tree().get_first_node_in_group(&"siege")
	return siege != null and bool(siege.call(&"active"))
