## Прыжок героя через низкое укрытие: тело остаётся на полу, дугу показывает модель.
## Не узел. player.gd (герой) зовёт try_begin, tick и paint_hints. Столкновение с этим укрытием снимается на время. Откат тот же, что у уклонения. Неуязвимости нет. Осада прыжок не вызывает.
## Док: docs/IMPLEMENTED.md
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает room_shape.gd.
const RoomShape := preload("res://scripts/world/room/room_shape.gd")
## Подключает text_ru.gd (строки экрана).
const Text := preload("res://scripts/data/text_ru.gd")
## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")

## Секунды до приземления. Ноль — не прыгает.
var left: float = 0.0
## Точка, откуда стартовал. Сейв в прыжке читает её.
var origin: Vector3 = Vector3.ZERO
## Точка приземления за укрытием.
var _land: Vector3 = Vector3.ZERO
## Плиты укрытия, с которыми на время снято столкновение.
var _covers: Array[Node] = []
## Положения сеток героя до дуги.
var _mesh_rest: Dictionary = { }
## Подписи «Перепрыгнуть» по идентификатору укрытия.
var _hints: Dictionary = { }


## Идёт прыжок: ствол, удар и уклонение ждут приземления.
func busy() -> bool:
	return left > 0.0


## Позиция для сейва: в прыжке — точка старта, иначе текущая.
func save_pos(player: Node3D) -> Vector3:
	if busy():
		return origin
	return player.global_position


## Снимает столкновение и дугу при любом исходе.
func restore(player: CharacterBody3D) -> void:
	for cover: Node in _covers:
		if cover != null and is_instance_valid(cover) and player != null:
			player.remove_collision_exception_with(cover)
	_covers.clear()
	_restore_meshes(player)
	left = 0.0


## Укрытие сломали во время прыжка: снимает исключение столкновения с этой плитой.
func on_cover_gone(player: CharacterBody3D, cover: Node) -> void:
	if not busy():
		return
	if cover != null and player != null:
		player.remove_collision_exception_with(cover)
	_covers.erase(cover)


## Старт, если направление нажато и за укрытием свободно. Тратит откат уклонения.
func try_begin(player: CharacterBody3D, move: Vector3, board: Node) -> bool:
	if busy() or player == null or player.hp <= 0:
		return false
	if _siege_on(player):
		return false
	if bool(player.call(&"healing")):
		return false
	if board == null or float(board.get(&"dodge_left")) > 0.0:
		return false
	var flat := Vector3(move.x, 0.0, move.z)
	if flat.length_squared() < 0.04:
		return false
	flat = flat.normalized()
	var cover := _pick(player, flat)
	if cover == null:
		return false
	var plates := _plates(player, cover)
	var land := _landing(player, plates, flat)
	if not _land_free(player, land, plates):
		return false
	if not bool(board.call(&"try_dodge")):
		return false
	_interrupt(player)
	origin = player.global_position
	_land = land
	_covers.clear()
	for plate: Node in plates:
		_covers.append(plate)
		player.add_collision_exception_with(plate)
	_store_meshes(player)
	left = Config.VAULT_TIME
	return true


## Ведёт тело по прямой к точке приземления и поднимает сетки по дуге.
func tick(player: CharacterBody3D, delta: float) -> void:
	if not busy() or player == null:
		return
	left = maxf(0.0, left - delta)
	var span := Config.VAULT_TIME
	var t := 1.0 if span <= 0.0 else clampf(1.0 - left / span, 0.0, 1.0)
	var at := origin.lerp(_land, t)
	at.y = origin.y
	player.global_position = at
	player.velocity = Vector3.ZERO
	_arc_meshes(player, t)
	if left > 0.0:
		return
	restore(player)
	player.global_position = Vector3(_land.x, origin.y, _land.z)


## Показывает подпись на укрытии, через которое сейчас можно прыгнуть.
func paint_hints(player: Node3D, move: Vector3) -> void:
	var flat := Vector3(move.x, 0.0, move.z)
	var dir := Vector3.ZERO
	if flat.length_squared() >= 0.04:
		dir = flat.normalized()
	var cover := _pick(player, dir) if dir != Vector3.ZERO else null
	var mark := "[%s] Перепрыгнуть" % Text.key_name(&"vault")
	for node in player.get_tree().get_nodes_in_group(&"covers"):
		var body := node as Node3D
		if body == null:
			continue
		var show := body == cover and not busy()
		_hint(body, mark, show)


## Срывает перезарядку ствола и заряд ночи в момент старта прыжка.
func _interrupt(player: Node) -> void:
	var weapon := player.get_node_or_null("Weapon")
	if weapon != null and weapon.has_method(&"abort_reload"):
		weapon.call(&"abort_reload")
	var night := player.get_tree().get_first_node_in_group(&"night")
	if night != null:
		night.call(&"interrupt_charge")


## Ближайшее низкое укрытие в сторону хода, через которое можно прыгнуть.
func _pick(player: Node3D, dir: Vector3) -> Node3D:
	var best: Node3D = null
	var best_d := Config.LOW_COVER_REACH + 0.01
	var from := Vector3(player.global_position.x, 0.0, player.global_position.z)
	for node in player.get_tree().get_nodes_in_group(&"covers"):
		var cover := node as Node3D
		if cover == null or not bool(cover.call(&"can_vault")):
			continue
		var to := Vector3(cover.global_position.x, 0.0, cover.global_position.z)
		var delta := to - from
		var dist := delta.length()
		if dist > Config.LOW_COVER_REACH or dist < 0.05:
			continue
		if dir.dot(delta / dist) < 0.35:
			continue
		if dist < best_d:
			best_d = dist
			best = cover
	return best


## Все плиты того же сборного укрытия, иначе одна выбранная плита.
func _plates(player: Node, cover: Node) -> Array[Node]:
	var out: Array[Node] = []
	if not cover.has_meta(&"kit_id"):
		out.append(cover)
		return out
	var kit: Variant = cover.get_meta(&"kit_id")
	for node in player.get_tree().get_nodes_in_group(&"covers"):
		if node.has_meta(&"kit_id") and node.get_meta(&"kit_id") == kit:
			out.append(node)
	if out.is_empty():
		out.append(cover)
	return out


## Точка за дальней гранью укрытия по направлению прыжка.
func _landing(player: CharacterBody3D, plates: Array[Node], dir: Vector3) -> Vector3:
	var mn := Vector3(INF, 0.0, INF)
	var mx := Vector3(-INF, 0.0, -INF)
	for plate: Node in plates:
		var body := plate as Node3D
		if body == null:
			continue
		var half := _half(body)
		var at := body.global_position
		mn.x = minf(mn.x, at.x - half.x)
		mn.z = minf(mn.z, at.z - half.z)
		mx.x = maxf(mx.x, at.x + half.x)
		mx.z = maxf(mx.z, at.z + half.z)
	var mid := Vector3((mn.x + mx.x) * 0.5, player.global_position.y, (mn.z + mx.z) * 0.5)
	var ext := Vector3((mx.x - mn.x) * 0.5, 0.0, (mx.z - mn.z) * 0.5)
	var along := absf(dir.x) * ext.x + absf(dir.z) * ext.z
	return mid + dir * (along + Config.PLAYER_RADIUS + Config.VAULT_LAND_PAD)


## Половина размера укрытия по полу: плита, колонна или ящик.
func _half(cover: Node3D) -> Vector3:
	if cover.get(&"plate_kind") != &"":
		var size: Vector3 = cover.get(&"plate_size")
		return Vector3(size.x, 0.0, size.z) * 0.5
	if bool(cover.get(&"is_column")):
		var r := Config.COVER_COLUMN_RADIUS
		return Vector3(r, 0.0, r)
	var box := Config.COVER_BOX_SIZE
	if float(cover.get(&"box_height")) > 0.01:
		box.y = float(cover.get(&"box_height"))
	return Vector3(box.x * 0.5, 0.0, box.z * 0.5)


## Точка приземления внутри маски комнаты и без чужого тела.
func _land_free(player: CharacterBody3D, land: Vector3, plates: Array[Node]) -> bool:
	var layout: Dictionary = { }
	var bag := SceneContext.current
	if bag != null:
		layout = bag.layout
	var mask: Dictionary = layout.get("mask", { })
	if not mask.is_empty():
		var cell := RoomShape.cell_of(land)
		if not mask.has(cell):
			return false
	var space := player.get_world_3d().direct_space_state
	if space == null:
		return true
	var shape := SphereShape3D.new()
	shape.radius = Config.PLAYER_RADIUS * 0.92
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape = shape
	probe.transform = Transform3D(Basis.IDENTITY, Vector3(land.x, player.global_position.y, land.z))
	probe.collision_mask = Config.MASK_BODY | Config.LAYER_ENEMY
	probe.exclude = [player.get_rid()]
	for plate: Node in plates:
		if plate is CollisionObject3D:
			probe.exclude.append((plate as CollisionObject3D).get_rid())
	return space.intersect_shape(probe, 1).is_empty()


## Запоминает положения сеток героя, чтобы потом вернуть их после дуги.
func _store_meshes(player: Node) -> void:
	_mesh_rest.clear()
	for child in player.get_children():
		if child is MeshInstance3D:
			_mesh_rest[child] = (child as MeshInstance3D).position


## Поднимает сетки героя по синусу: тело при этом остаётся на полу.
func _arc_meshes(player: Node, t: float) -> void:
	var lift := sin(t * PI) * Config.VAULT_ARC
	for child: Variant in _mesh_rest.keys():
		if child == null or not is_instance_valid(child):
			continue
		var mesh := child as MeshInstance3D
		var rest: Vector3 = _mesh_rest[child]
		mesh.position = rest + Vector3(0.0, lift, 0.0)


## Возвращает сетки героя на места, которые были до прыжка.
func _restore_meshes(player: Node) -> void:
	for child: Variant in _mesh_rest.keys():
		if child == null or not is_instance_valid(child):
			continue
		(child as MeshInstance3D).position = _mesh_rest[child]
	_mesh_rest.clear()
	if player == null:
		return


## Создаёт или прячет подпись над укрытием.
func _hint(cover: Node3D, mark: String, show: bool) -> void:
	var label: Label3D = _hints.get(cover.get_instance_id(), null)
	if not show:
		if label != null:
			label.visible = false
		return
	if label == null or not is_instance_valid(label):
		label = Label3D.new()
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 42
		label.modulate = Config.HUD_TEXT_COLOR
		label.no_depth_test = true
		cover.add_child(label)
		_hints[cover.get_instance_id()] = label
	label.text = mark
	label.position = Vector3(0.0, float(cover.call(&"cover_height")) * 0.5 + 0.35, 0.0)
	label.visible = true


## Осада сейчас идёт: прыжок через укрытие в этом режиме не стартует.
func _siege_on(player: Node) -> bool:
	var siege := player.get_tree().get_first_node_in_group(&"siege")
	return siege != null and bool(siege.call(&"active"))
