## Скрытие мешей вне света, маркеры ПНВ зовёт night.gd отдельно.
## Не узел. Зовёт night.gd из своего тика. Ссылка на night.gd — n.
## Док: docs/IMPLEMENTED.md
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает predict.gd (упреждение хода игрока).
const Predict := preload("res://scripts/actors/enemies/core/predict.gd")
## Подключает steer.gd (ход и взгляд противника).
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")


## Часы вспышки: стенд Predict, иначе Time.get_ticks_msec.
func _now() -> int:
	return Predict.now_msec if Predict.now_msec >= 0 else Time.get_ticks_msec()


## Игрок видит точку: свет комнаты, близко, вспышка дула или луч фонаря.
func camera_lit(n: Node, place: Vector3, player: Node3D) -> bool:
	if not n.active() or n.room_lit:
		return true
	if player == null:
		return false
	if n.close(player.global_position, place):
		return true
	if n.muzzle_lit(player.global_position, place):
		return true
	return n.player_beam_on(player, place)


## Затемняет постройки, добычу, двери и героя в тёмном помещении.
func paint_world(n: Node) -> void:
	var dark: bool = not n.room_lit
	n.night_shade = dark
	for group: StringName in [&"pickups", &"doors", &"covers", &"goods", &"fixtures", &"hazards"]:
		for node in n.get_tree().get_nodes_in_group(group):
			var body: Node3D = node as Node3D
			if body == null:
				continue
			shade_node(body, dark)
	if n.player != null:
		shade_node(n.player, dark)
		player_shadow(n, dark)


## Показывает врага, если он освещён. Ставит ПНВ, лампу патруля, ослепление. При взгляде снимает поиск.
func paint_enemies(n: Node) -> void:
	var dark: bool = not n.room_lit
	for node in n.get_tree().get_nodes_in_group(&"enemies"):
		var body: Node3D = node as Node3D
		if body == null:
			continue
		var shown: bool = not dark or body_lit(n, body)
		shade_node(body, dark, shown)
		n.mark(body, false)
		n.nvg_dots(body)
		n.patrol_light(body)
		if n.player != null:
			n.apply_blind(body, n.player)
			if n.sees_player(body, n.player):
				n.search.erase(Steer.nid(body))


## Показывает или прячет сетки тела. Сетки с метой night_keep не прячет.
func set_meshes(body: Node, show: bool) -> void:
	shade_node(body, false)
	for child in body.get_children():
		if child is MeshInstance3D:
			var mesh: MeshInstance3D = child as MeshInstance3D
			if mesh.has_meta(&"night_keep"):
				mesh.visible = true
			else:
				mesh.visible = show
		elif child is SpotLight3D or child is OmniLight3D:
			pass


## Обходит сетки узла и детей и применяет shade_mesh.
func shade_node(body: Node, dark: bool, revealed: bool = true) -> void:
	for child in body.get_children():
		if child is MeshInstance3D:
			shade_mesh(child as MeshInstance3D, dark, revealed)
		elif child is Node:
			shade_node(child, dark, revealed)


## Прячет сетку вне света. Туман fog_hide прячет всё, кроме keep-меток. Сигнальные сетки не гасит.
func shade_mesh(mesh: MeshInstance3D, dark: bool, revealed: bool = true) -> void:
	var parent := mesh.get_parent()
	while parent != null:
		if parent.has_meta(&"fog_hide") and bool(parent.get_meta(&"fog_hide")):
			if mesh.has_meta(&"night_keep") or mesh.has_meta(&"fog_keep") or mesh.has_meta(&"warn_lamp"):
				mesh.visible = true
				return
			mesh.visible = false
			return
		parent = parent.get_parent()
	if mesh.has_meta(&"night_keep"):
		if mesh.has_meta(&"warn_lamp"):
			return
		mesh.visible = true
		return
	var mat: StandardMaterial3D = mesh.material_override as StandardMaterial3D
	if mat == null:
		mesh.visible = revealed or not dark
		return
	if not mesh.has_meta(&"night_emit"):
		var energy: float = mat.emission_energy_multiplier
		mesh.set_meta(&"night_emit", energy)
		if energy > 2.8:
			mesh.set_meta(&"night_signal", true)
	if mesh.has_meta(&"night_signal"):
		mesh.visible = true
		return
	if mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		mesh.visible = revealed or not dark
		return
	if dark and not revealed:
		mesh.visible = false
		mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mat.emission_enabled = false
		mat.emission_energy_multiplier = 0.0
		return
	mesh.visible = true
	if dark:
		mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	else:
		mesh.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	mat.emission_enabled = not dark
	if dark:
		mat.emission_energy_multiplier = 0.0
	else:
		mat.emission_energy_multiplier = float(mesh.get_meta(&"night_emit"))


## В темноте сетки героя не отбрасывают тень.
func player_shadow(n: Node, dark: bool) -> void:
	if n.player == null:
		return
	var mode: GeometryInstance3D.ShadowCastingSetting = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if dark
		else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	)
	for child in n.player.get_children():
		if child is MeshInstance3D:
			(child as MeshInstance3D).cast_shadow = mode


## Возвращает дневной вид построек, врагов и героя.
func restore_shade(n: Node) -> void:
	for group: StringName in [
		&"pickups",
		&"doors",
		&"covers",
		&"goods",
		&"fixtures",
		&"hazards",
		&"enemies",
	]:
		for node in n.get_tree().get_nodes_in_group(group):
			shade_node(node, false)
	if n.player != null:
		shade_node(n.player, false)
		player_shadow(n, false)


## Тело освещено своей вспышкой, лучом героя, вспышкой дула или конусом патруля.
func body_lit(n: Node, body: Node3D) -> bool:
	if self_flash(body):
		return true
	if n.player != null:
		if n.player_beam_on(n.player, body.global_position):
			return true
		if n.muzzle_lit(n.player.global_position, body.global_position):
			return true
	for node in n.get_tree().get_nodes_in_group(&"enemies"):
		var other: Node3D = node as Node3D
		if other == null or other == body or not n.is_patrol(other):
			continue
		var facing: Vector3 = -other.global_transform.basis.z
		if n.in_cone(
			other.global_position,
			facing,
			body.global_position,
			Config.PATROL_RANGE,
			Config.PATROL_HALF,
		):
			return true
	return false


## Тело само светится: метка вспышки, замах, очередь, линия прицела или лазер.
func self_flash(body: Node) -> bool:
	if body.has_meta(&"night_flash") and _now() < int(body.get_meta(&"night_flash")):
		return true
	for key: StringName in [&"_wind", &"_telegraph", &"_line"]:
		var value: Variant = body.get(key)
		if value != null and float(value) > 0.0:
			return true
	for key: StringName in [&"_burst_left", &"_gun_left"]:
		var shots: Variant = body.get(key)
		if shots != null and int(shots) > 0:
			return true
	var aim: Variant = body.get(&"_aim_line")
	if aim is MeshInstance3D and (aim as MeshInstance3D).visible:
		return true
	var laser: Variant = body.get(&"_laser")
	if laser is MeshInstance3D and (laser as MeshInstance3D).visible:
		return true
	return false


## Ставит метку вспышки тела на время MUZZLE_FLASH.
func mark_flash(body: Node) -> void:
	if body == null:
		return
	body.set_meta(&"night_flash", _now() + int(Config.MUZZLE_FLASH * 1000.0))
