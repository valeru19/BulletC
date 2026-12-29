## Конус фонаря, проверка стен, лампа на герое, вспышка дула.
## Не узел. Зовёт night.gd из своего тика. Ссылка на night.gd — n.
## Док: docs/IMPLEMENTED.md
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает steer.gd (ход и взгляд противника).
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")


## Луч попадает в точку: конус, дальность, не сквозь укрытие.
func in_player_beam(n: Node, player: Node3D, place: Vector3) -> bool:
	return player_beam_on(n, player, place)


## Конус без луча в мир: для проверок геометрии.
static func in_cone(from: Vector3, facing: Vector3, to: Vector3, reach: float, half: float) -> bool:
	var offset: Vector3 = to - from
	offset.y = 0.0
	facing.y = 0.0
	if offset.length() > reach or facing.length_squared() < 0.0001:
		return false
	return facing.normalized().dot(offset.normalized()) >= cos(half)


## Точка в конусе фонаря героя и луч до неё свободен. Слабая батарея укорачивает дальность.
func player_beam_on(n: Node, player: Node3D, place: Vector3) -> bool:
	if not n.lamp_on or n.battery <= 0.0:
		return false
	var facing: Vector3 = -player.global_transform.basis.z
	var reach: float = Config.FLASHLIGHT_RANGE
	if n.battery_ratio() < Config.FLASHLIGHT_LOW:
		reach = Config.FLASHLIGHT_RANGE_LOW
	if not in_cone(player.global_position, facing, place, reach, Config.FLASHLIGHT_HALF):
		return false
	return beam_clear(player, player.global_position, place)


## Точка в конусе патруля и луч до неё свободен.
func patrol_beam_on(n: Node, body: Node3D, place: Vector3) -> bool:
	if not n.is_patrol(body):
		return false
	var facing: Vector3 = -body.global_transform.basis.z
	if not in_cone(body.global_position, facing, place, Config.PATROL_RANGE, Config.PATROL_HALF):
		return false
	return beam_clear(body, body.global_position, place)


## Точки ближе FLASHLIGHT_CLOSE по полу.
func close_to(a: Vector3, b: Vector3) -> bool:
	var offset: Vector3 = a - b
	offset.y = 0.0
	return offset.length() <= Config.FLASHLIGHT_CLOSE


## Вспышка дула ещё горит и точки ближе MUZZLE_FLASH_RANGE.
func muzzle_lit(n: Node, from: Vector3, to: Vector3) -> bool:
	if n.muzzle <= 0.0:
		return false
	var offset: Vector3 = from - to
	offset.y = 0.0
	return offset.length() <= Config.MUZZLE_FLASH_RANGE


## Прямая видимость Steer.sees. Без мира считает, что видно.
func los(body: Node3D, target: Vector3) -> bool:
	if body.get_world_3d() == null:
		return true
	return Steer.sees(body, target)


## Луч на высоте глаз не упирается в стену. Попадание в игрока или врага луч не рвёт.
func beam_clear(from_body: Node3D, from: Vector3, to: Vector3) -> bool:
	var world: World3D = from_body.get_world_3d()
	if world == null:
		return true
	var eye: Vector3 = from
	eye.y = Config.ENEMY_EYE_HEIGHT
	var dest: Vector3 = to
	dest.y = Config.ENEMY_EYE_HEIGHT
	var params := PhysicsRayQueryParameters3D.create(eye, dest)
	params.collision_mask = Config.MASK_SOLID
	if from_body is CollisionObject3D:
		params.exclude = [(from_body as CollisionObject3D).get_rid()]
	var hit: Dictionary = world.direct_space_state.intersect_ray(params)
	if hit.is_empty():
		return true
	var collider: Node = hit.get("collider") as Node
	if collider != null and (collider.is_in_group(&"player") or collider.is_in_group(&"enemies")):
		return true
	return false


## Ставит лампы на героя, включает конус в тёмной комнате, мигает при слабой батарее.
func apply_player_light(n: Node) -> void:
	if n.player == null:
		return
	ensure_lamp(n, n.player)
	var mount := Vector3(-0.22, 0.16, -0.58)
	n.spot.position = mount
	n.spot.rotation = Vector3.ZERO
	n.hot.position = mount
	n.hot.rotation = Vector3.ZERO
	n.glow.position = mount
	n.flash.position = Vector3(0.28, 0.2, -0.95)
	if is_instance_valid(n.lamp_mesh):
		n.lamp_mesh.position = mount
	var ratio: float = n.battery_ratio()
	var low: bool = ratio < Config.FLASHLIGHT_LOW
	var blink_on: bool = not low or int(n.blink * 6.0) % 2 == 0
	var cone: bool = n.lamp_on and n.battery > 0.0 and not n.room_lit and blink_on
	var reach: float = Config.FLASHLIGHT_RANGE_LOW if low else Config.FLASHLIGHT_RANGE
	var hot_reach: float = Config.FLASHLIGHT_HOT_RANGE
	if low:
		hot_reach = minf(hot_reach, reach)
	n.spot.visible = cone
	n.spot.spot_range = reach
	n.spot.spot_angle = rad_to_deg(Config.FLASHLIGHT_HALF)
	n.spot.spot_attenuation = Config.FLASHLIGHT_ATTEN
	n.spot.light_energy = Config.FLASHLIGHT_ENERGY if cone else 0.0
	n.spot.light_color = Color(1.0, 0.96, 0.88)
	n.spot.shadow_enabled = cone
	n.hot.visible = cone
	n.hot.spot_range = hot_reach
	n.hot.spot_angle = rad_to_deg(Config.FLASHLIGHT_HOT_HALF)
	n.hot.spot_attenuation = 1.1
	n.hot.light_energy = Config.FLASHLIGHT_HOT_ENERGY if cone else 0.0
	n.hot.light_color = Color(1.0, 0.97, 0.9)
	n.hot.shadow_enabled = false
	n.glow.visible = cone
	n.glow.omni_range = 0.55
	n.glow.omni_attenuation = 3.0
	n.glow.light_energy = Config.FLASHLIGHT_LENS_OMNI if cone else 0.0
	n.glow.shadow_enabled = false
	if is_instance_valid(n.lamp_mesh):
		n.lamp_mesh.visible = n.active() and not n.room_lit
	if is_instance_valid(n.lens):
		var mat: StandardMaterial3D = n.lens.material_override as StandardMaterial3D
		if mat != null:
			mat.emission_energy_multiplier = 8.0 if cone else 0.15
			mat.albedo_color = Color(1.0, 0.95, 0.82) if cone else Color(0.35, 0.32, 0.28)
	var flash_on: bool = n.muzzle > 0.0 and not n.room_lit
	n.flash.visible = flash_on
	n.flash.omni_range = Config.MUZZLE_FLASH_RANGE
	n.flash.omni_attenuation = Config.FLASHLIGHT_ATTEN
	n.flash.light_energy = Config.MUZZLE_LIGHT_ENERGY if flash_on else 0.0
	n.flash.shadow_enabled = flash_on


## Создаёт прожектор SpotLight3D, точечный свет OmniLight3D и сетку фонаря на герое, если их нет или родитель сменился.
func ensure_lamp(n: Node, player: Node3D) -> void:
	if not is_instance_valid(n.spot) or n.spot.get_parent() != player:
		if is_instance_valid(n.spot):
			n.spot.queue_free()
		n.spot = SpotLight3D.new()
		n.spot.spot_angle = rad_to_deg(Config.FLASHLIGHT_HALF)
		n.spot.spot_attenuation = Config.FLASHLIGHT_ATTEN
		n.spot.shadow_enabled = true
		n.spot.shadow_bias = 0.04
		n.spot.shadow_normal_bias = 1.0
		n.spot.light_volumetric_fog_energy = 0.0
		player.add_child(n.spot)
	if not is_instance_valid(n.hot) or n.hot.get_parent() != player:
		if is_instance_valid(n.hot):
			n.hot.queue_free()
		n.hot = SpotLight3D.new()
		n.hot.spot_angle = rad_to_deg(Config.FLASHLIGHT_HOT_HALF)
		n.hot.spot_attenuation = 1.1
		n.hot.shadow_enabled = false
		n.hot.light_volumetric_fog_energy = 0.0
		player.add_child(n.hot)
	if not is_instance_valid(n.glow) or n.glow.get_parent() != player:
		if is_instance_valid(n.glow):
			n.glow.queue_free()
		n.glow = OmniLight3D.new()
		n.glow.omni_range = 0.55
		n.glow.shadow_enabled = false
		player.add_child(n.glow)
	if not is_instance_valid(n.flash) or n.flash.get_parent() != player:
		if is_instance_valid(n.flash):
			n.flash.queue_free()
		n.flash = OmniLight3D.new()
		n.flash.omni_range = Config.MUZZLE_FLASH_RANGE
		n.flash.shadow_enabled = true
		player.add_child(n.flash)
	if not is_instance_valid(n.lamp_mesh) or n.lamp_mesh.get_parent() != player:
		if is_instance_valid(n.lamp_mesh):
			n.lamp_mesh.queue_free()
		n.lamp_mesh = make_lamp_mesh(n)
		player.add_child(n.lamp_mesh)


## Собирает сетку FlashLamp: корпус и линза с метой night_keep.
func make_lamp_mesh(n: Node) -> Node3D:
	var hold := Node3D.new()
	hold.name = "FlashLamp"
	var body := MeshInstance3D.new()
	body.set_meta(&"night_keep", true)
	var tube := CylinderMesh.new()
	tube.top_radius = 0.032
	tube.bottom_radius = 0.038
	tube.height = 0.16
	body.mesh = tube
	body.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	body.position = Vector3(0.0, 0.0, 0.04)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shell := StandardMaterial3D.new()
	shell.albedo_color = Color(0.12, 0.12, 0.13)
	shell.metallic = 0.55
	shell.roughness = 0.35
	body.material_override = shell
	hold.add_child(body)
	n.lens = MeshInstance3D.new()
	n.lens.set_meta(&"night_keep", true)
	var glass := SphereMesh.new()
	glass.radius = 0.03
	glass.height = 0.06
	n.lens.mesh = glass
	n.lens.position = Vector3(0.0, 0.0, -0.06)
	n.lens.scale = Vector3(1.0, 1.0, 0.45)
	n.lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.lens.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var lens_mat := StandardMaterial3D.new()
	lens_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lens_mat.albedo_color = Color(1.0, 0.95, 0.82)
	lens_mat.emission_enabled = true
	lens_mat.emission = Color(1.0, 0.95, 0.82)
	lens_mat.emission_energy_multiplier = 8.0
	n.lens.material_override = lens_mat
	hold.add_child(n.lens)
	return hold


## Ставит видимость ламп и сетки фонаря в force.
func hide_gear(n: Node, force: bool) -> void:
	if is_instance_valid(n.spot):
		n.spot.visible = force
	if is_instance_valid(n.hot):
		n.hot.visible = force
	if is_instance_valid(n.glow):
		n.glow.visible = force
	if is_instance_valid(n.flash):
		n.flash.visible = force
	if is_instance_valid(n.lamp_mesh):
		n.lamp_mesh.visible = force
