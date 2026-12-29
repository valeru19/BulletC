## Одно укрытие помещения: ящик, колонна, бочка, плита сборки или крупный объект. Стены сюда не входят.
## Узел StaticBody3D в группе covers. Сборку плит делает cover_kit.gd, прозрачность камеры — cover_fade.gd.
## Док: docs/IMPLEMENTED.md
extends StaticBody3D

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")

## Колонна, а не ящик.
var is_column: bool = false
## Бетон, металл или дерево. От этого рикошет и пробитие.
var material_id: StringName = &"concrete"
## Бронебойный проходит насквозь. Дерево — да, бетон и металл — нет.
var ap_pierces: bool = false
## Бочка: при нуле здоровья взрывается.
var explosive: bool = false
## Плита сборки: вертикаль или крыша. Пусто — обычное укрытие.
var plate_kind: StringName = &""
## Размер плиты, если plate_kind задан.
var plate_size: Vector3 = Vector3.ZERO
## Крупный объект: стеллаж, станок, машина. Враги не ломают ради пути.
var prop: bool = false
## Прочность. Ноль ломает укрытие.
var hp: int = 0
## Высота ящика, если не колонка и не плита. Ноль — COVER_BOX_SIZE.y.
var box_height: float = 0.0

## Максимум прочности этого укрытия.
var _max_hp: int = 0
## Материал сетки, цвет меняется от доли прочности.
var _material: StandardMaterial3D
## Сетка тела укрытия.
var _mesh: MeshInstance3D
## Укрытие уже укреплено в осаде.
var _fort: bool = false


## Собирает ящик, колонну или бочку и встаёт в группу укрытий.
func _ready() -> void:
	add_to_group(&"covers")
	collision_layer = Config.LAYER_COVER
	collision_mask = 0
	if _max_hp <= 0:
		_max_hp = Config.COVER_HP
		hp = _max_hp
	if plate_kind != &"":
		_build_plate()
	elif is_column:
		_build_column()
		position.y = _column_height() * 0.5
	else:
		_build_box()
		position.y = _box_size().y * 0.5
	force_update_transform()
	_refresh()
	if is_low_cover() and _material != null:
		_material.render_priority = 2
	var tactics := get_tree().get_first_node_in_group(&"tactics")
	if tactics != null:
		set_meta(&"tactics", tactics)
		tactics.call(&"register_cover", self)


## Сообщает тактике, что этой клетки больше нет.
func _exit_tree() -> void:
	var player := get_tree().get_first_node_in_group(&"player")
	if player != null and player.has_method(&"on_cover_gone"):
		player.call(&"on_cover_gone", self)
	if not has_meta(&"tactics"):
		return
	var tactics: Variant = get_meta(&"tactics")
	if tactics != null and is_instance_valid(tactics):
		tactics.call(&"unregister_cover", self)


## В осаде [E] чинит или укрепляет, если в помещении нет противника.
func _physics_process(_delta: float) -> void:
	var siege := get_tree().get_first_node_in_group(&"siege")
	if siege == null or not bool(siege.call(&"active")):
		return
	if hp <= 0 or not bool(siege.call(&"can_repair")):
		return
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null or global_position.distance_to(player.global_position) > 2.0:
		return
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if not Input.is_action_just_pressed(&"interact") or weapon == null:
		return
	var scrap := int(weapon.get(&"scrap"))
	if hp < _max_hp:
		if scrap < Config.SIEGE_REPAIR_COST:
			return
		weapon.call(&"add_scrap", -Config.SIEGE_REPAIR_COST)
		hp = _max_hp
		_refresh()
		return
	if _fort or scrap < Config.SIEGE_FORT_COST:
		return
	weapon.call(&"add_scrap", -Config.SIEGE_FORT_COST)
	_fort = true
	_max_hp += Config.SIEGE_FORT_HP
	hp = _max_hp
	if _material != null:
		_material.emission_enabled = true
		_material.emission = Color(0.35, 0.7, 0.95)
		_material.emission_energy_multiplier = 1.4
	_refresh()


## Снимает прочность. Ноль ломает укрытие, бочка при этом взрывается.
func take_damage(amount: int, source: String = "") -> void:
	if hp <= 0:
		return
	if plate_kind != &"" and (source == "огонь" or source == "лужа"):
		return
	hp -= amount
	var tone: StringName = &"barrel" if explosive else material_id
	var sound := get_tree().get_first_node_in_group(&"sound")
	if sound != null and sound.has_method(&"material_at"):
		sound.call(&"material_at", tone, global_position)
	elif sound != null and sound.has_method(&"material"):
		sound.call(&"material", tone)
	var effects := get_tree().get_first_node_in_group(&"effects")
	if effects != null and effects.has_method(&"impact"):
		effects.call(&"impact", global_position, tone)
	if hp <= 0:
		var place: Vector3 = global_position
		if explosive:
			explosive = false
			if effects != null:
				set_meta(&"blast_kind", &"barrel")
				effects.call("explode", place, self, 1.0, Config.BARREL_PLAYER_DAMAGE)
			_emit(&"cover_destroyed", [place])
			queue_free()
			return
		_emit(&"cover_destroyed", [place])
		_to_debris()
		return
	if effects != null:
		effects.call("mark_wall", global_position, Vector3.UP)
	_refresh()


## Возвращает прочность укрытию.
func restore(max_hp: int) -> void:
	_max_hp = max_hp
	hp = max_hp
	_refresh()


## Шлёт сигнал уничтожения, если кто-то его слушает.
func _emit(signal_name: StringName, args: Array) -> void:
	var bus := get_tree().get_first_node_in_group(&"bus")
	if bus == null:
		return
	match signal_name:
		&"cover_destroyed":
			bus.emit_signal(signal_name, args[0])


## Состояние по доле здоровья: целое / трещина / почти разрушено. Масштаб модели не меняет.
func damage_state() -> StringName:
	if hp <= 0:
		return &"gone"
	if _max_hp <= 0:
		return &"intact"
	var ratio := float(hp) / float(_max_hp)
	if ratio >= Config.COVER_CRACK_RATIO:
		return &"intact"
	if ratio >= Config.COVER_WRECK_RATIO:
		return &"cracked"
	return &"wreck"


## Цвет и накладки трещин. Масштаб сетки не меняется: совпадает с коллизией.
func _refresh() -> void:
	if _material == null or _max_hp <= 0:
		return
	if _mesh != null:
		_mesh.scale = Vector3.ONE
	var intact := Config.COVER_COLOR
	if material_id == &"wood":
		intact = Color(0.45, 0.28, 0.14)
	elif material_id == &"metal":
		intact = Color(0.55, 0.58, 0.62)
	elif material_id == &"barrel":
		intact = Color(0.62, 0.18, 0.1)
	var state := damage_state()
	if state == &"intact":
		_material.albedo_color = intact
	elif state == &"cracked":
		_material.albedo_color = intact.lerp(Config.COVER_COLOR_BROKEN, 0.35)
	else:
		_material.albedo_color = intact.lerp(Config.COVER_COLOR_BROKEN, 0.7)
	_sync_overlays(state)


## Плоские обломки: без коллизии и без защиты. Карта пути — через cover_gone.
func _to_debris() -> void:
	var player := get_tree().get_first_node_in_group(&"player")
	if player != null and player.has_method(&"on_cover_gone"):
		player.call(&"on_cover_gone", self)
	hp = 0
	collision_layer = 0
	collision_mask = 0
	for child in get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).disabled = true
	_clear_overlays()
	if _mesh != null and _mesh.mesh != null:
		var mesh := _mesh.mesh
		if mesh is BoxMesh:
			var box := mesh as BoxMesh
			box.size = Vector3(box.size.x, Config.COVER_DEBRIS_H, box.size.z)
		elif mesh is CylinderMesh:
			(mesh as CylinderMesh).height = Config.COVER_DEBRIS_H
		_mesh.scale = Vector3.ONE
	global_position.y = Config.COVER_DEBRIS_H * 0.5
	if is_in_group(&"covers"):
		remove_from_group(&"covers")
	if has_meta(&"tactics"):
		var tactics: Variant = get_meta(&"tactics")
		if tactics != null and is_instance_valid(tactics):
			tactics.call(&"unregister_cover", self)
	if _material != null:
		_material.albedo_color = Config.COVER_COLOR_BROKEN


## Ставит накладки трещин и обломков по состоянию прочности.
func _sync_overlays(state: StringName) -> void:
	_clear_overlays()
	if state == &"intact" or state == &"gone":
		return
	var half := _overlay_half()
	_add_overlay(&"Crack", Vector3(0.04, cover_height() * 0.92, 0.55), Vector3(0.18, 0.02, 0.0), Color(0.12, 0.08, 0.06), half)
	_add_overlay(&"Crack", Vector3(0.55, cover_height() * 0.7, 0.04), Vector3(-0.1, 0.12, 0.2), Color(0.1, 0.07, 0.05), half)
	if state != &"wreck":
		return
	_add_overlay(&"Wreck", Vector3(0.28, cover_height() * 0.22, 0.22), Vector3(0.35, cover_height() * 0.18, 0.28), Color(0.18, 0.12, 0.1), half)
	_add_overlay(&"Wreck", Vector3(0.22, cover_height() * 0.18, 0.28), Vector3(-0.4, cover_height() * 0.25, -0.32), Color(0.16, 0.1, 0.08), half)


## Половина габарита тела, чтобы накладки не вылезали за край.
func _overlay_half() -> Vector3:
	if is_column:
		var r := Config.COVER_COLUMN_RADIUS
		return Vector3(r, _column_height() * 0.5, r)
	if plate_kind != &"":
		var s := plate_size if plate_size.length_squared() > 0.01 else Vector3(Config.PLATE_WIDTH, Config.PLATE_HEIGHT, Config.PLATE_THICK)
		return s * 0.5
	return _box_size() * 0.5


## Вешает одну накладку и её коллайдер, смещение зажимает в габарит.
func _add_overlay(kind: StringName, size: Vector3, offset: Vector3, color: Color, half: Vector3 = Vector3.ZERO) -> void:
	if half.length_squared() > 0.01:
		offset.x = clampf(offset.x, -half.x + size.x * 0.5, half.x - size.x * 0.5)
		offset.y = clampf(offset.y, -half.y + size.y * 0.5, half.y - size.y * 0.5)
		offset.z = clampf(offset.z, -half.z + size.z * 0.5, half.z - size.z * 0.5)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.name = String(kind)
	node.mesh = mesh
	node.material_override = mat
	node.position = offset
	add_child(node)
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	shape_node.shape = shape
	shape_node.position = offset
	shape_node.name = String(kind) + "Hit"
	add_child(shape_node)


## Снимает накладки трещин и обломков вместе с их коллайдерами.
func _clear_overlays() -> void:
	for child in get_children():
		if child is MeshInstance3D and (child.name == "Crack" or child.name == "Wreck"):
			child.queue_free()
		if child is CollisionShape3D and (child.name == "CrackHit" or child.name == "WreckHit"):
			child.queue_free()


## Крыша цела и накрывает точку на полу.
func shelters(at: Vector3) -> bool:
	if plate_kind != &"roof" or hp <= 0:
		return false
	var half := Config.PLATE_ROOF_SIZE * 0.5
	if absf(at.x - global_position.x) > half.x + 0.08:
		return false
	if absf(at.z - global_position.z) > half.z + 0.08:
		return false
	return at.y < global_position.y - 0.05


## Собирает плиту: отдельный коллайдер, не общий с соседями.
func _build_plate() -> void:
	var size := plate_size
	if size.length_squared() < 0.01:
		if plate_kind == &"roof":
			size = Config.PLATE_ROOF_SIZE
		else:
			size = Vector3(Config.PLATE_WIDTH, Config.PLATE_HEIGHT, Config.PLATE_THICK)
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	shape_node.shape = shape
	add_child(shape_node)
	var mesh := BoxMesh.new()
	mesh.size = size
	_add_mesh(mesh)


## Через это укрытие можно перепрыгнуть: лафет, низкое дерево, низкая плита. Бочка, колонна и металл — нет.
func can_vault() -> bool:
	if hp <= 0 or prop or explosive or is_column:
		return false
	if has_meta(&"partition"):
		return false
	if plate_kind == &"roof":
		return false
	var kit := StringName(get_meta(&"kit_template", &""))
	if kit == &"wall" or kit == &"roof":
		return false
	if kit == &"carriage":
		return true
	if plate_kind == &"vertical":
		return cover_height() <= Config.LOW_COVER_HEIGHT + 0.05
	if material_id == &"wood":
		return cover_height() <= Config.LOW_COVER_HEIGHT + 0.05
	return false


## Низкое укрытие: лафет, деревянный ящик, низкая плита, бочка. Перегородка и крыша — нет.
func is_low_cover() -> bool:
	if has_meta(&"partition"):
		return false
	if plate_kind == &"roof":
		return false
	return cover_height() <= Config.LOW_COVER_HEIGHT + 0.05


## Высота тела укрытия, метры.
func cover_height() -> float:
	if plate_kind == &"roof":
		return Config.PLATE_ROOF_Y
	if plate_kind != &"":
		return plate_size.y if plate_size.y > 0.01 else Config.PLATE_HEIGHT
	if is_column:
		return _column_height()
	return _box_size().y


## Высота колонны или бочки.
func _column_height() -> float:
	if explosive:
		return Config.BARREL_HEIGHT
	return Config.COVER_COLUMN_HEIGHT


## Габарит ящика. Если box_height задан, подменяет высоту.
func _box_size() -> Vector3:
	var size := Config.COVER_BOX_SIZE
	if box_height > 0.01:
		size.y = box_height
	return size


## Собирает колонну.
func _build_column() -> void:
	var h := _column_height()
	var shape_node := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = Config.COVER_COLUMN_RADIUS
	shape.height = h
	shape_node.shape = shape
	add_child(shape_node)
	var mesh := CylinderMesh.new()
	mesh.top_radius = Config.COVER_COLUMN_RADIUS
	mesh.bottom_radius = Config.COVER_COLUMN_RADIUS
	mesh.height = h
	_add_mesh(mesh)


## Собирает ящик.
func _build_box() -> void:
	var size := _box_size()
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	shape_node.shape = shape
	add_child(shape_node)
	var mesh := BoxMesh.new()
	mesh.size = size
	_add_mesh(mesh)


## Вешает сетку и материал.
func _add_mesh(mesh: Mesh) -> void:
	_material = StandardMaterial3D.new()
	_material.albedo_color = Config.COVER_COLOR
	_mesh = MeshInstance3D.new()
	_mesh.mesh = mesh
	_mesh.material_override = _material
	add_child(_mesh)
