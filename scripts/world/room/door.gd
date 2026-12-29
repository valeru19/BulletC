## Дверь в стене помещения: вход героя, выход после зачистки или вход противника.
## Ставит room_portals.gd (расстановка проёмов). extends Node3D: рамка, полотно, зона перехода.
## Док: docs/IMPLEMENTED.md
extends Node3D

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает run_state.gd (состояние операции).
const RunState := preload("res://scripts/runtime/run_state.gd")

## Куда ведёт выход игрока. Отрицательное значение — конец объекта.
var target_id: int = -1
## Подпись выхода на карте. Пишет room_portals.gd (открытие после зачистки).
var title: String = ""
## Роль проёма: игрок, вход или противник.
var role: StringName = &"player"
## Выход игрока уже открыт после зачистки.
var lit: bool = false
## Сторона стены, на которой стоит проём.
var wall: StringName = &"n"

## Материал рамки проёма.
var _frame_mat: StandardMaterial3D
## Материал полотна двери.
var _panel_mat: StandardMaterial3D
## Полотно двери.
var _panel: MeshInstance3D
## Ручка двери.
var _handle: MeshInstance3D
## Полотно закрытого выхода игрока. Снимается в light_up (открытие выхода).
var _barrier: StaticBody3D
## Фаза мигания лампы предупреждения.
var _pulse: float = 0.0
## Переход уже запущен, повторный вход не зовёт flow.
var _busy: bool = false
## Номер комнаты штампа. Выбор двух дверей группы.
var zone: int = -1
## Сколько ещё мигает лампа предупреждения.
var _warn_left: float = 0.0
## Модель лампы предупреждения.
var _lamp: MeshInstance3D
## Свет лампы предупреждения.
var _lamp_light: OmniLight3D
## Материал лампы предупреждения.
var _warn_mat: StandardMaterial3D


## Собирает проём в стене: рамка, полотно, ручка, зона перехода.
func _ready() -> void:
	add_to_group(&"doors")
	if role == &"enemy":
		add_to_group(&"enemy_doors")
	_face_inward()
	_build_visual()
	_build_barrier()
	_build_trigger()
	_build_lamp()
	_paint()


## После зачистки открывает выход игрока.
func light_up() -> void:
	if role != &"player":
		return
	lit = true
	_paint()
	if _barrier != null:
		_barrier.collision_layer = 0
		for child in _barrier.get_children():
			if child is CollisionShape3D:
				(child as CollisionShape3D).disabled = true


## Крутит свечение открытой рамки и шаг мигания лампы.
func _process(delta: float) -> void:
	if _warn_left > 0.0:
		tick_warn(delta)
	if not lit or _frame_mat == null:
		return
	_pulse += delta * 3.0
	var glow := 1.2 + 0.8 * absf(sin(_pulse))
	_frame_mat.emission_energy_multiplier = glow
	if _panel_mat != null:
		_panel_mat.emission_energy_multiplier = glow * 0.35


## Лампа над дверью: мигает заданное время, видна в темноте (night_keep).
func begin_warn(seconds: float) -> void:
	_warn_left = seconds
	if _lamp != null:
		_lamp.visible = true
	if _lamp_light != null:
		_lamp_light.visible = true


## Шаг мигания. Зовут wave_manager и собственный _process.
func tick_warn(delta: float) -> void:
	_warn_left = maxf(0.0, _warn_left - delta)
	var on := _warn_left > 0.0 and int(floor(_warn_left * 8.0)) % 2 == 0
	if _lamp != null:
		_lamp.visible = _warn_left > 0.0
		if _warn_mat != null:
			_warn_mat.emission_energy_multiplier = 12.0 if on else 1.2
	if _lamp_light != null:
		_lamp_light.visible = _warn_left > 0.0
		_lamp_light.light_energy = 6.0 if on else 0.4
	if _warn_left <= 0.0:
		if _lamp != null:
			_lamp.visible = false
		if _lamp_light != null:
			_lamp_light.visible = false


## Короткий звук со стороны двери.
func warn_sound() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var player := AudioStreamPlayer3D.new()
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	player.max_distance = 28.0
	add_child(player)
	var sound := get_tree().get_first_node_in_group(&"sound")
	if sound != null and sound.has_method(&"ping"):
		sound.call(&"ping")
	player.queue_free()


## Красит рамку и полотно по роли. Открытый выход прячет полотно и ручку.
func _paint() -> void:
	if _frame_mat == null:
		return
	var sand := role == &"player" or role == &"entry"
	var color := Config.DOOR_PLAYER_COLOR if sand else Config.DOOR_ENEMY_COLOR
	var frame := color.darkened(0.35)
	_frame_mat.albedo_color = frame
	_frame_mat.emission_enabled = true
	_frame_mat.emission = color
	_frame_mat.emission_energy_multiplier = 1.6 if lit or not sand else 0.28
	_frame_mat.roughness = 0.55 if sand else 0.42
	_frame_mat.metallic = 0.08 if sand else 0.55
	if _panel_mat != null:
		_panel_mat.albedo_color = color if sand else color.darkened(0.15)
		_panel_mat.emission_enabled = true
		_panel_mat.emission = color
		_panel_mat.emission_energy_multiplier = 0.9 if lit else (0.22 if sand else 0.7)
		_panel_mat.roughness = 0.72 if sand else 0.38
		_panel_mat.metallic = 0.04 if sand else 0.62
	if _panel != null:
		_panel.visible = not lit
	if _handle != null:
		_handle.visible = not lit


## Рядом с игроком или в зоне проёма переходит дальше, если дверь игрока открыта.
func _physics_process(_delta: float) -> void:
	if role != &"player" or not lit or _busy:
		return
	if not RunState.is_running(get_tree()):
		return
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		return
	var planar := _planar(player.global_position)
	if planar > Config.DOOR_REACH:
		return
	var pressed := Input.is_action_just_pressed(&"interact")
	if planar > Config.DOOR_AUTO and not pressed:
		return
	_go()


## Игрок вошёл в зону открытого выхода — переход без клавиши.
func _on_body(body: Node) -> void:
	if role != &"player" or not lit or _busy:
		return
	if body == null or not body.is_in_group(&"player"):
		return
	_go()


## Просит flow перейти в следующее помещение или закончить объект.
func _go() -> void:
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		return
	_busy = true
	var ok := false
	if target_id < 0:
		ok = bool(flow.call(&"finish_floor"))
		if not ok and flow.has_method(&"leave_to_map"):
			ok = bool(flow.call(&"leave_to_map"))
	else:
		ok = bool(flow.call(&"travel", target_id))
	if not ok:
		_busy = false


## Поворачивает проём лицом внутрь помещения по стороне стены.
func _face_inward() -> void:
	match wall:
		&"s":
			rotation.y = PI
		&"e":
			rotation.y = PI * 0.5
		&"w":
			rotation.y = -PI * 0.5
		_:
			rotation.y = 0.0


## Собирает рамку, полотно и ручку проёма.
func _build_visual() -> void:
	_frame_mat = StandardMaterial3D.new()
	_panel_mat = StandardMaterial3D.new()
	var gap := Config.DOOR_GAP
	var tall := 2.55
	var thick := 0.16
	var jam := 0.16
	_part(Vector3(jam, tall, thick), Vector3(-(gap * 0.5 - jam * 0.5), tall * 0.5, 0.0), _frame_mat)
	_part(Vector3(jam, tall, thick), Vector3(gap * 0.5 - jam * 0.5, tall * 0.5, 0.0), _frame_mat)
	_part(Vector3(gap, jam, thick), Vector3(0.0, tall - jam * 0.5, 0.0), _frame_mat)
	_part(Vector3(gap, 0.08, 0.22), Vector3(0.0, 0.04, 0.02), _frame_mat)
	_panel = _part(
		Vector3(gap - jam * 2.2, tall - jam * 2.0, 0.07),
		Vector3(0.0, (tall - jam) * 0.5, 0.02),
		_panel_mat,
	)
	var knob := StandardMaterial3D.new()
	knob.albedo_color = Color(0.72, 0.62, 0.28) if role == &"player" else Color(0.45, 0.22, 0.18)
	knob.metallic = 0.85
	knob.roughness = 0.28
	knob.emission_enabled = true
	knob.emission = knob.albedo_color
	knob.emission_energy_multiplier = 0.4
	_handle = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.045
	cyl.bottom_radius = 0.045
	cyl.height = 0.16
	_handle.mesh = cyl
	_handle.material_override = knob
	_handle.position = Vector3(gap * 0.28, 1.05, 0.08)
	_handle.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	add_child(_handle)


## Один брусок рамки или полотна.
func _part(size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	node.mesh = box
	node.position = at
	node.material_override = material
	add_child(node)
	return node


## Закрывает выход игрока и вход, пока помещение не зачищено.
func _build_barrier() -> void:
	if role != &"player" and role != &"entry":
		return
	_barrier = StaticBody3D.new()
	_barrier.collision_layer = Config.LAYER_WORLD
	_barrier.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(Config.DOOR_GAP - 0.12, 2.4, 0.2)
	shape.shape = box
	shape.position = Vector3(0.0, 1.2, 0.0)
	_barrier.add_child(shape)
	add_child(_barrier)


## Зона перед выходом игрока: вход тела запускает переход.
func _build_trigger() -> void:
	if role != &"player":
		return
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = Config.LAYER_PLAYER
	area.monitoring = true
	area.monitorable = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(Config.DOOR_GAP + 0.4, 2.6, 2.4)
	shape.shape = box
	shape.position = Vector3(0.0, 1.2, 1.1)
	area.add_child(shape)
	area.body_entered.connect(_on_body)
	add_child(area)


## Расстояние до точки по полу, без высоты.
func _planar(at: Vector3) -> float:
	var here := global_position
	return Vector2(at.x - here.x, at.z - here.z).length()


## Лампа предупреждения: материал без затенения и OmniLight3D, ночь её не гасит.
func _build_lamp() -> void:
	if role != &"enemy":
		return
	_warn_mat = StandardMaterial3D.new()
	_warn_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_warn_mat.albedo_color = Color(1.0, 0.85, 0.35)
	_warn_mat.emission_enabled = true
	_warn_mat.emission = Color(1.0, 0.9, 0.4)
	_warn_mat.emission_energy_multiplier = 8.0
	_lamp = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.12
	ball.height = 0.24
	_lamp.mesh = ball
	_lamp.material_override = _warn_mat
	_lamp.position = Vector3(0.0, 2.7, 0.0)
	_lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp.set_meta(&"night_keep", true)
	_lamp.set_meta(&"night_signal", true)
	_lamp.set_meta(&"warn_lamp", true)
	_lamp.visible = false
	add_child(_lamp)
	_lamp_light = OmniLight3D.new()
	_lamp_light.light_color = Color(1.0, 0.88, 0.4)
	_lamp_light.light_energy = 5.0
	_lamp_light.omni_range = 6.0
	_lamp_light.position = Vector3(0.0, 2.7, 0.0)
	_lamp_light.visible = false
	_lamp_light.set_meta(&"night_keep", true)
	add_child(_lamp_light)
