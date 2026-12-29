## Метки на рядовом противнике: скорость, взрыв при смерти, лечение, пластина, сырой удар, скачок.
## Тело зовёт dress, filter, tick, holds и on_death. У командира меток нет. Числа — config.gd. extends RefCounted.
## Док: docs/ENEMIES.md

extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает harm.gd (расчёт урона).
const Harm := preload("res://scripts/combat/harm.gd")
## Подключает steer.gd (ход и взгляд противника).
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")

## Порядок меток в мешке выбора.
const ORDER: Array[StringName] = [&"fast", &"blast", &"regen", &"plate", &"raw", &"blink"]


## Выбирает метки рядовому. На первом объекте вычёркивает raw:
## обычная пуля и так почти ничего не снимает.
static func roll(
	rng: RandomNumberGenerator,
	kind: StringName,
	floor_index: int,
	room: StringName,
) -> PackedStringArray:
	if kind == &"swarm" or String(kind).begins_with("boss") or String(kind).begins_with("mini"):
		return PackedStringArray()
	var count := 0
	var elite_room := room == &"elite" or room == &"miniboss" or kind == &"elite"
	if elite_room:
		count = 1 if rng.randf() < 0.65 else 2
	elif floor_index >= 2 and rng.randf() < 0.45:
		count = 1 if rng.randf() < 0.75 else 2
	elif floor_index >= 1 and rng.randf() < 0.22:
		count = 1
	if count <= 0:
		return PackedStringArray()
	var bag: Array[StringName] = ORDER.duplicate()
	# На первом объекте бронебойных ещё нет: метка «сырой» режет обычную пулю до 1.
	if floor_index <= 0:
		bag.erase(&"raw")
	var picked := PackedStringArray()
	while picked.size() < count and not bag.is_empty():
		var index := rng.randi() % bag.size()
		picked.append(String(bag[index]))
		bag.remove_at(index)
	return picked


## Вешает выпавшие метки на тело и красит его.
static func dress(body: Node3D) -> void:
	var list: Array = body.get("affixes") if body.get("affixes") != null else []
	if list.is_empty():
		return
	if list.has(&"fast"):
		body.set("speed", float(body.get("speed")) * Config.AFFIX_FAST)
		if body.get("hunt_speed") != null:
			body.set("hunt_speed", float(body.get("hunt_speed")) * Config.AFFIX_FAST)
	body.set_meta(
		&"affix",
		{
			"plates": 1 if list.has(&"plate") else 0,
			"regen": 0.0,
			"blink": 0.0,
			"max_hp": int(body.get("hp")),
		},
	)
	var halo := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = Config.ENEMY_RADIUS + 0.18
	sphere.height = Config.ENEMY_HEIGHT + 0.2
	halo.mesh = sphere
	var material := StandardMaterial3D.new()
	var tint: Color = _color(StringName(list[0]))
	material.albedo_color = Color(tint.r, tint.g, tint.b, 0.28)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.emission_enabled = true
	material.emission = tint
	halo.material_override = material
	body.add_child(halo)


## Режет входящий урон по меткам тела. raw оставляет обычной пуле единицу.
static func filter(body: Node, amount: int) -> int:
	var list: Array = body.get("affixes") if body.get("affixes") != null else []
	if list.is_empty():
		return amount
	if (
		list.has(&"raw") and body.has_meta(&"hit_raw")
		and bool(body.get_meta(&"hit_raw")) and amount > 1
	):
		amount = 1
	if body.has_meta(&"hit_raw"):
		body.remove_meta(&"hit_raw")
	if amount <= 0 or not body.has_meta(&"affix"):
		return amount
	var state: Dictionary = body.get_meta(&"affix")
	if int(state.get("plates", 0)) > 0:
		state["plates"] = int(state.get("plates", 0)) - 1
		body.set_meta(&"affix", state)
		return 0
	return amount


## Снимает горение и прочие метки, которые живут своим таймером.
static func tick(body: Node3D, delta: float) -> void:
	Harm.burn_tick(body, delta)
	var list: Array = body.get("affixes") if body.get("affixes") != null else []
	if list.is_empty() or not body.has_meta(&"affix"):
		return
	var state: Dictionary = body.get_meta(&"affix")
	if list.has(&"regen"):
		state["regen"] = float(state.get("regen", 0.0)) + delta
		if float(state["regen"]) >= Config.AFFIX_REGEN:
			state["regen"] = 0.0
			var hp := int(body.get("hp"))
			var cap := int(state.get("max_hp", hp))
			# Реген не поднимает мёртвое тело и не спорит с замком лечения.
			if hp > 0 and hp < cap and float(body.get_meta(&"heal_lock", 0.0)) <= 0.0:
				body.set("hp", hp + 1)
	if list.has(&"blink"):
		_blink(body, state, delta)
	body.set_meta(&"affix", state)


## Пока метка скачка ведёт рывок в сторону, двигает тело. да — обычный ход в этот кадр не нужен.
static func holds(body: CharacterBody3D, delta: float) -> bool:
	if not body.has_meta(&"affix"):
		return false
	var state: Dictionary = body.get_meta(&"affix")
	var left := float(state.get("slide", 0.0))
	if left <= 0.0:
		return false
	var dir: Vector3 = state.get("slide_dir", Vector3.ZERO)
	dir.y = 0.0
	if dir.length_squared() < 0.01:
		state["slide"] = 0.0
		body.set_meta(&"affix", state)
		return false
	body.velocity = dir.normalized() * 8.0
	Steer.apart(body)
	body.move_and_slide()
	state["slide"] = left - delta
	body.set_meta(&"affix", state)
	return true


## Что метка делает в момент смерти, кроме обычного дропа.
static func on_death(body: Node3D) -> void:
	var list: Array = body.get("affixes") if body.get("affixes") != null else []
	if not list.has(&"blast"):
		return
	list.erase(&"blast")
	body.set("affixes", list)
	var effects := body.get_tree().get_first_node_in_group(&"effects")
	if effects != null:
		body.set_meta(&"blast_kind", &"grenade")
		effects.call(&"explode", body.global_position, body, 0.7)


## Метка скачка: замах, затем рывок в сторону, когда игрок близко.
static func _blink(body: Node3D, state: Dictionary, delta: float) -> void:
	var player := body.get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		return
	var wind := float(state.get("blink", 0.0))
	if wind > 0.0:
		state["blink"] = wind - delta
		if float(state["blink"]) <= 0.0:
			var side := (body.global_position - player.global_position).cross(Vector3.UP)
			if side.length_squared() < 0.01:
				side = Vector3.RIGHT
			state["slide"] = 0.28
			state["slide_dir"] = side.normalized()
		return
	if float(state.get("slide", 0.0)) > 0.0:
		return
	var flat := player.global_position - body.global_position
	flat.y = 0.0
	if flat.length() < 2.4:
		state["blink"] = Config.AFFIX_BLINK


## Короткая подпись метки для кодекса и интерфейса.
static func _title(list: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for id: Variant in list:
		parts.append(_name(StringName(id)))
	return " ".join(parts)


## Внутреннее имя метки по её ключу.
static func _name(id: StringName) -> String:
	match id:
		&"fast":
			return "быстрый"
		&"blast":
			return "взрыв"
		&"regen":
			return "реген"
		&"plate":
			return "щит"
		&"raw":
			return "сырой"
		&"blink":
			return "скачок"
	return ""


## Красит материал тела на время вспышки.
static func apply_flash(body: Node, material: StandardMaterial3D) -> void:
	if body == null or material == null:
		return
	if Time.get_ticks_msec() >= int(body.get_meta(&"flash_until", 0)):
		return
	var strong: bool = body.get_meta(&"flash_strong", false) == true
	material.albedo_color = Color.WHITE
	material.emission_enabled = true
	material.emission = Color.WHITE
	material.emission_energy_multiplier = 2.6 if strong else 1.3


## Цвет вспышки для этой метки.
static func _color(id: StringName) -> Color:
	match id:
		&"fast":
			return Color(0.95, 0.85, 0.2)
		&"blast":
			return Color(0.95, 0.35, 0.12)
		&"regen":
			return Color(0.3, 0.9, 0.4)
		&"plate":
			return Color(0.35, 0.6, 1.0)
		&"raw":
			return Color(0.75, 0.75, 0.8)
		&"blink":
			return Color(0.72, 0.35, 0.95)
	return Color.WHITE
