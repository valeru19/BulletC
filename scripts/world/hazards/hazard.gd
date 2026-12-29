## Опасность пола: плита, лужа, баллон или обломок. Сначала предупреждает, потом бьёт тела.
## Узел StaticBody3D в группе hazards. Турель и рубильник — fixture.gd, заряд диверсанта — charge.gd.
## Док: docs/IMPLEMENTED.md
extends StaticBody3D

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает run_state.gd (состояние операции).
const RunState := preload("res://scripts/runtime/run_state.gd")

## Вид ловушки: plate (плита), fire (лужа), gas (баллон), debris (обломок).
var kind: StringName = &"plate"
## Ловушка ещё работает. После disarm или взрыва баллона ложь.
var armed: bool = true
## Топливная лужа зажжена. Плита и прочие виды не читают.
var lit: bool = false
## Часы цикла плиты, лужи и обломка.
var _clock: float = 0.0
## Остаток запала. Сейчас _arm_fuse его пишет, кадр не читает.
var _fuse: float = 0.0
## Запал уже заведён.
var _fusing: bool = false
## Служебный накопитель. В текущем кадре не читается.
var _scan: float = 0.0
## Сетка ловушки.
var _mesh: MeshInstance3D
## Материал сетки.
var _material: StandardMaterial3D
## Тень обломка на полу, пока он падает.
var _shadow: MeshInstance3D
## Накопитель секунды удара плиты.
var _on_tick: float = 0.0


## Собирает ловушку объекта и включает её вид.
func _ready() -> void:
	add_to_group(&"hazards")
	collision_layer = 0
	collision_mask = 0
	_build()


## Выключает ловушку после зачистки.
func disarm() -> void:
	armed = false
	if _material != null:
		_material.emission_energy_multiplier = 0.15


## Ловушка принимает урон и может погаснуть. Взрыв зажигает лужу.
func take_damage(_amount: int) -> void:
	if kind == &"gas":
		_burst()
	elif kind == &"fire":
		ignite()


## Зажигает топливную лужу до конца боя.
func ignite() -> void:
	if kind != &"fire" or lit:
		return
	lit = true
	_clock = 0.0
	_paint(Color(0.95, 0.35, 0.08), 1.4)
	var tactics := get_tree().get_first_node_in_group(&"tactics")
	if tactics != null and tactics.has_method(&"note_hazard"):
		tactics.call(&"note_hazard")


## Фаза плиты: покой, искры, удар.
func plate_phase() -> StringName:
	var cycle := Config.HAZARD_PLATE_OFF + Config.HAZARD_PLATE_WARN + Config.HAZARD_PLATE_ON
	var at := fmod(_clock, cycle)
	if at < Config.HAZARD_PLATE_OFF:
		return &"off"
	if at < Config.HAZARD_PLATE_OFF + Config.HAZARD_PLATE_WARN:
		return &"warn"
	return &"on"


## Доп. стоимость клетки в карте пути. Ноль — обычный пол.
func nav_penalty() -> float:
	if not armed:
		return 0.0
	if kind == &"plate":
		return Config.HAZARD_NAV_COST if plate_phase() != &"off" else 0.0
	if kind == &"fire" and lit:
		return Config.HAZARD_NAV_COST
	return 0.0


## Крутит плиту, газ, лужу или обломок.
func _physics_process(delta: float) -> void:
	if not armed or not RunState.is_running(get_tree()):
		return
	_clock += delta
	match kind:
		&"plate":
			_plate(delta)
		&"fire":
			if lit and _clock >= Config.HAZARD_FIRE_TICK:
				_clock = 0.0
				_hurt(Config.HAZARD_FIRE_DAMAGE, "лужа")
				_ignite_near()
		&"gas":
			_gas(delta)
		&"debris":
			_debris()


## Плита: покой, искры, затем удар раз в секунду. Укрытиям не бьёт.
func _plate(delta: float) -> void:
	var phase := plate_phase()
	if phase == &"off":
		_paint(Color(0.28, 0.32, 0.38), 0.35)
		_on_tick = 0.0
		return
	if phase == &"warn":
		var blink := fmod(_clock * 12.0, 1.0) > 0.5
		_paint(Color(0.85, 0.9, 1.0) if blink else Color(0.35, 0.55, 0.75), 2.4 if blink else 0.5)
		_on_tick = 0.0
		return
	_paint(Color(0.2, 0.85, 1.0), 2.2)
	_on_tick += delta
	if _on_tick >= 1.0:
		_on_tick -= 1.0
		_hurt(Config.HAZARD_PLATE_DAMAGE, "плита")


## Баллон ждёт попадания.
func _gas(_delta: float) -> void:
	_paint(Color(0.55, 0.75, 0.45), 0.5)


## Взрывает баллон один раз и снимает узел.
func _burst() -> void:
	if not armed:
		return
	armed = false
	var effects := get_tree().get_first_node_in_group(&"effects")
	if effects != null:
		set_meta(&"blast_kind", &"gas")
		effects.call(
			&"explode_tuned",
			global_position,
			self,
			Config.HAZARD_GAS_RADIUS,
			Config.HAZARD_GAS_DAMAGE,
			Config.HAZARD_GAS_DAMAGE,
		)
	queue_free()


## Обломок падает по таймеру. Урон в момент приземления.
func _debris() -> void:
	var cycle := Config.HAZARD_DEBRIS_GAP + Config.HAZARD_DEBRIS_WARN
	var at := fmod(_clock, cycle)
	var falling := at >= Config.HAZARD_DEBRIS_GAP
	if _shadow != null:
		_shadow.visible = falling
		if falling and _mesh != null:
			var t := clampf((at - Config.HAZARD_DEBRIS_GAP) / Config.HAZARD_DEBRIS_WARN, 0.0, 1.0)
			_mesh.position.y = lerpf(3.2, 0.1, t)
	if (
		falling
		and at - get_physics_process_delta_time()
		< Config.HAZARD_DEBRIS_GAP + Config.HAZARD_DEBRIS_WARN
		and at >= Config.HAZARD_DEBRIS_GAP + Config.HAZARD_DEBRIS_WARN - 0.05
	):
		_hurt(Config.HAZARD_DEBRIS_DAMAGE, "обломок")


## Заводит таймер до удара.
func _arm_fuse() -> void:
	if _fusing:
		return
	_fusing = true
	_fuse = Config.HAZARD_GAS_FUSE


## Снимает здоровье телам в радиусе. Плита и лужа укрытия не бьют. Обломок бьёт укрытия, крыша закрывает тело.
func _hurt(amount: int, source: String) -> void:
	var CoverKit := preload("res://scripts/world/cover/cover_kit.gd")
	for body: Node3D in _bodies(Config.HAZARD_RADIUS):
		if source == "обломок" and CoverKit.roof_over(get_tree(), body.global_position) != null:
			continue
		if body.is_in_group(&"player"):
			body.call(&"take_damage", amount, source)
		elif body.has_method(&"take_damage"):
			body.call(&"take_damage", amount)
	for node in get_tree().get_nodes_in_group(&"covers"):
		var cover := node as Node3D
		if cover == null or not _close(cover, Config.HAZARD_RADIUS):
			continue
		if not cover.has_method(&"take_damage"):
			continue
		if source == "плита" or source == "лужа":
			continue
		if source == "обломок" and StringName(cover.get(&"plate_kind")) == &"roof":
			cover.call(&"take_damage", Config.HAZARD_DEBRIS_DAMAGE)
			continue
		if source == "обломок":
			cover.call(&"take_damage", Config.HAZARD_DEBRIS_DAMAGE)
			continue
		cover.call(&"take_damage", Config.COVER_BULLET_DAMAGE, source)


## Поджигает тела в радиусе горящей лужи.
func _ignite_near() -> void:
	var Harm := preload("res://scripts/combat/harm.gd")
	for body: Node3D in _bodies(Config.HAZARD_RADIUS):
		Harm.ignite(body)


## Кто-то есть в радиусе.
func _near_anybody(radius: float) -> bool:
	return not _bodies(radius).is_empty()


## Тела в радиусе: игрок и враги.
func _bodies(radius: float) -> Array[Node3D]:
	var found: Array[Node3D] = []
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player != null and _close(player, radius):
		found.append(player)
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Node3D
		if enemy != null and _close(enemy, radius):
			found.append(enemy)
	return found


## Тело внутри радиуса по полу.
func _close(body: Node3D, radius: float) -> bool:
	var offset := global_position - body.global_position
	offset.y = 0.0
	return offset.length() <= radius


## Собирает сетку под вид ловушки.
func _build() -> void:
	_material = StandardMaterial3D.new()
	_material.emission_enabled = true
	_mesh = MeshInstance3D.new()
	_mesh.material_override = _material
	add_child(_mesh)
	if kind == &"gas":
		collision_layer = Config.LAYER_COVER
		var shape_node := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = 0.28
		shape.height = 0.9
		shape_node.shape = shape
		shape_node.position.y = 0.45
		add_child(shape_node)
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.28
		mesh.bottom_radius = 0.28
		mesh.height = 0.9
		_mesh.mesh = mesh
		_mesh.position.y = 0.45
		_paint(Color(0.55, 0.75, 0.45), 0.5)
	elif kind == &"debris":
		var disc := CylinderMesh.new()
		disc.top_radius = 0.7
		disc.bottom_radius = 0.7
		disc.height = 0.05
		_shadow = MeshInstance3D.new()
		_shadow.mesh = disc
		var shade := StandardMaterial3D.new()
		shade.albedo_color = Color(0.02, 0.02, 0.03)
		_shadow.material_override = shade
		_shadow.position.y = 0.04
		_shadow.visible = false
		add_child(_shadow)
		_paint(Color(0.25, 0.25, 0.28), 0.2)
		var chip := BoxMesh.new()
		chip.size = Vector3(0.35, 0.15, 0.35)
		_mesh.mesh = chip
		_mesh.position.y = 0.1
	elif kind == &"fire":
		var disc := CylinderMesh.new()
		disc.top_radius = 0.75
		disc.bottom_radius = 0.75
		disc.height = 0.06
		_mesh.mesh = disc
		_mesh.position.y = 0.04
		lit = false
		_paint(Color(0.08, 0.07, 0.06), 0.08)
		_fuel_sensor()
	else:
		var box := BoxMesh.new()
		box.size = Vector3(1.6, 0.08, 1.6)
		_mesh.mesh = box
		_mesh.position.y = 0.05
		_paint(Color(0.22, 0.26, 0.32), 0.45)
		var rim := MeshInstance3D.new()
		var rim_mesh := BoxMesh.new()
		rim_mesh.size = Vector3(1.72, 0.02, 1.72)
		rim.mesh = rim_mesh
		rim.position.y = 0.09
		var rim_mat := StandardMaterial3D.new()
		rim_mat.albedo_color = Color(0.55, 0.62, 0.72)
		rim_mat.emission_enabled = true
		rim_mat.emission = Color(0.35, 0.45, 0.55)
		rim_mat.emission_energy_multiplier = 0.4
		rim.material_override = rim_mat
		add_child(rim)


## Объём над лужей: зажигательная пуля игрока зажигает лужу, обычная нет.
func _fuel_sensor() -> void:
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = Config.LAYER_PLAYER_BULLET
	area.monitoring = true
	area.monitorable = false
	var shape_node := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.85
	shape.height = Config.HAZARD_PUDDLE_SENSOR_H
	shape_node.shape = shape
	shape_node.position.y = Config.HAZARD_PUDDLE_SENSOR_H * 0.5
	area.add_child(shape_node)
	area.body_entered.connect(_on_fuel_bullet)
	add_child(area)


## Пуля вошла в объём лужи. Зажигает только если на пуле метка incendiary.
func _on_fuel_bullet(body: Node) -> void:
	if lit or body == null:
		return
	if bool(body.get_meta(&"incendiary", false)):
		ignite()


## Красит ловушку.
func _paint(color: Color, energy: float) -> void:
	if _material == null:
		return
	_material.albedo_color = color
	_material.emission = color
	_material.emission_energy_multiplier = energy
