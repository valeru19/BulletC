## Конус фонаря, луч в стены/укрытия, попадание во врага и в игрока.
## Вызывает владелец из своего тика. Ссылка на ночь — n.
## Док: docs/IMPLEMENTED.md › Мир и состояния
extends RefCounted

const Config := preload("res://scripts/data/config.gd")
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


func patrol_beam_on(n: Node, body: Node3D, place: Vector3) -> bool:
	if not n._is_patrol(body):
		return false
	var facing: Vector3 = -body.global_transform.basis.z
	if not in_cone(body.global_position, facing, place, Config.PATROL_RANGE, Config.PATROL_HALF):
		return false
	return beam_clear(body, body.global_position, place)


func close_to(a: Vector3, b: Vector3) -> bool:
	var offset: Vector3 = a - b
	offset.y = 0.0
	return offset.length() <= Config.FLASHLIGHT_CLOSE


func muzzle_lit(n: Node, from: Vector3, to: Vector3) -> bool:
	if n._muzzle <= 0.0:
		return false
	var offset: Vector3 = from - to
	offset.y = 0.0
	return offset.length() <= Config.MUZZLE_FLASH_RANGE


func los(body: Node3D, target: Vector3) -> bool:
	if body.get_world_3d() == null:
		return true
	return Steer.sees(body, target)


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


func apply_player_light(n: Node) -> void:
	if n._player == null:
		return
	ensure_lamp(n, n._player)
	var mount := Vector3(-0.22, 0.16, -0.58)
	n._spot.position = mount
	n._spot.rotation = Vector3.ZERO
	n._hot.position = mount
	n._hot.rotation = Vector3.ZERO
	n._glow.position = mount
	n._flash.position = Vector3(0.28, 0.2, -0.95)
	if is_instance_valid(n._lamp_mesh):
		n._lamp_mesh.position = mount
	var ratio: float = n.battery_ratio()
	var low: bool = ratio < Config.FLASHLIGHT_LOW
	var blink_on: bool = not low or int(n._blink * 6.0) % 2 == 0
	var cone: bool = n.lamp_on and n.battery > 0.0 and not n.room_lit and blink_on
	var reach: float = Config.FLASHLIGHT_RANGE_LOW if low else Config.FLASHLIGHT_RANGE
	var hot_reach: float = Config.FLASHLIGHT_HOT_RANGE
	if low:
		hot_reach = minf(hot_reach, reach)
	n._spot.visible = cone
	n._spot.spot_range = reach
	n._spot.spot_angle = rad_to_deg(Config.FLASHLIGHT_HALF)
	n._spot.spot_attenuation = Config.FLASHLIGHT_ATTEN
	n._spot.light_energy = Config.FLASHLIGHT_ENERGY if cone else 0.0
	n._spot.light_color = Color(1.0, 0.96, 0.88)
	n._spot.shadow_enabled = cone
	n._hot.visible = cone
	n._hot.spot_range = hot_reach
	n._hot.spot_angle = rad_to_deg(Config.FLASHLIGHT_HOT_HALF)
	n._hot.spot_attenuation = 1.1
	n._hot.light_energy = Config.FLASHLIGHT_HOT_ENERGY if cone else 0.0
	n._hot.light_color = Color(1.0, 0.97, 0.9)
	n._hot.shadow_enabled = false
	n._glow.visible = cone
	n._glow.omni_range = 0.55
	n._glow.omni_attenuation = 3.0
	n._glow.light_energy = Config.FLASHLIGHT_LENS_OMNI if cone else 0.0
	n._glow.shadow_enabled = false
	if is_instance_valid(n._lamp_mesh):
		n._lamp_mesh.visible = n.active() and not n.room_lit
	if is_instance_valid(n._lens):
		var mat: StandardMaterial3D = n._lens.material_override as StandardMaterial3D
		if mat != null:
			mat.emission_energy_multiplier = 8.0 if cone else 0.15
			mat.albedo_color = Color(1.0, 0.95, 0.82) if cone else Color(0.35, 0.32, 0.28)
	var flash_on: bool = n._muzzle > 0.0 and not n.room_lit
	n._flash.visible = flash_on
	n._flash.omni_range = Config.MUZZLE_FLASH_RANGE
	n._flash.omni_attenuation = Config.FLASHLIGHT_ATTEN
	n._flash.light_energy = Config.MUZZLE_LIGHT_ENERGY if flash_on else 0.0
	n._flash.shadow_enabled = flash_on


func ensure_lamp(n: Node, player: Node3D) -> void:
	if not is_instance_valid(n._spot) or n._spot.get_parent() != player:
		if is_instance_valid(n._spot):
			n._spot.queue_free()
		n._spot = SpotLight3D.new()
		n._spot.spot_angle = rad_to_deg(Config.FLASHLIGHT_HALF)
		n._spot.spot_attenuation = Config.FLASHLIGHT_ATTEN
		n._spot.shadow_enabled = true
		n._spot.shadow_bias = 0.04
		n._spot.shadow_normal_bias = 1.0
		n._spot.light_volumetric_fog_energy = 0.0
		player.add_child(n._spot)
	if not is_instance_valid(n._hot) or n._hot.get_parent() != player:
		if is_instance_valid(n._hot):
			n._hot.queue_free()
		n._hot = SpotLight3D.new()
		n._hot.spot_angle = rad_to_deg(Config.FLASHLIGHT_HOT_HALF)
		n._hot.spot_attenuation = 1.1
		n._hot.shadow_enabled = false
		n._hot.light_volumetric_fog_energy = 0.0
		player.add_child(n._hot)
	if not is_instance_valid(n._glow) or n._glow.get_parent() != player:
		if is_instance_valid(n._glow):
			n._glow.queue_free()
		n._glow = OmniLight3D.new()
		n._glow.omni_range = 0.55
		n._glow.shadow_enabled = false
		player.add_child(n._glow)
	if not is_instance_valid(n._flash) or n._flash.get_parent() != player:
		if is_instance_valid(n._flash):
			n._flash.queue_free()
		n._flash = OmniLight3D.new()
		n._flash.omni_range = Config.MUZZLE_FLASH_RANGE
		n._flash.shadow_enabled = true
		player.add_child(n._flash)
	if not is_instance_valid(n._lamp_mesh) or n._lamp_mesh.get_parent() != player:
		if is_instance_valid(n._lamp_mesh):
			n._lamp_mesh.queue_free()
		n._lamp_mesh = make_lamp_mesh(n)
		player.add_child(n._lamp_mesh)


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
	n._lens = MeshInstance3D.new()
	n._lens.set_meta(&"night_keep", true)
	var glass := SphereMesh.new()
	glass.radius = 0.03
	glass.height = 0.06
	n._lens.mesh = glass
	n._lens.position = Vector3(0.0, 0.0, -0.06)
	n._lens.scale = Vector3(1.0, 1.0, 0.45)
	n._lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n._lens.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var lens_mat := StandardMaterial3D.new()
	lens_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lens_mat.albedo_color = Color(1.0, 0.95, 0.82)
	lens_mat.emission_enabled = true
	lens_mat.emission = Color(1.0, 0.95, 0.82)
	lens_mat.emission_energy_multiplier = 8.0
	n._lens.material_override = lens_mat
	hold.add_child(n._lens)
	return hold


func hide_gear(n: Node, force: bool) -> void:
	if is_instance_valid(n._spot):
		n._spot.visible = force
	if is_instance_valid(n._hot):
		n._hot.visible = force
	if is_instance_valid(n._glow):
		n._glow.visible = force
	if is_instance_valid(n._flash):
		n._flash.visible = force
	if is_instance_valid(n._lamp_mesh):
		n._lamp_mesh.visible = force
