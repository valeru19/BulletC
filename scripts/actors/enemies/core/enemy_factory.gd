## Сборка тел противника из карточки каталога: скрипт, здоровье, метки и вход.
## Фабрика вызывает create_body и init_body. catalog.gd даёт карточку. extends Object.
## Док: docs/IMPLEMENTED.md

extends Object

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")


## Разбирает «вид» или «вид@метка+метка».
static func parse_spec(kind: String) -> Dictionary:
	var base := kind
	var marks: Array = []
	if kind.contains("@"):
		var parts := kind.split("@")
		base = parts[0]
		for piece: String in parts[1].split("+"):
			marks.append(StringName(piece))
	return {"id": StringName(base), "affixes": marks}


## Тело нужного скрипта. Коллайдер, меш и группы собирает `_ready` после add_child.
static func create_body(id: StringName) -> CharacterBody3D:
	var row: Dictionary = Catalog.enemies().get(id, { })
	if row.is_empty() or not row.has("script"):
		return null
	var body := CharacterBody3D.new()
	body.set_script(row["script"])
	body.set("kind", id)
	body.set_meta(&"body_radius", Config.body_radius(id))
	return body


## Карточка, шкала здоровья, метки, пул пуль. Вход — если создатель тел уже выбрал способ.
static func init_body(body: Node, id: StringName, params: Dictionary = { }) -> void:
	if body == null:
		return
	var row: Dictionary = Catalog.enemies().get(id, { })
	if row.is_empty():
		return
	body.set("kind", id)
	var hp_scale := float(params.get("hp_scale", 1.0))
	body.set("hp", maxi(1, int(round(float(row["hp"]) * hp_scale))))
	body.set("speed", float(row["speed"]))
	body.set("color", row["color"])
	var marks: Array = params.get("affixes", []) as Array
	body.set("affixes", marks)
	if row.has("behavior"):
		body.set("behavior", row["behavior"])
	if row.has("title"):
		body.set("title", String(row["title"]))
	if row.has("phases"):
		body.set("phases", int(row["phases"]))
	if row.has("melee_damage"):
		body.set("melee_damage", int(row["melee_damage"]))
		body.set("melee_range", float(row["melee_range"]))
		body.set("melee_cooldown", float(row["melee_cooldown"]))
	var pool: Variant = params.get("bullet_pool", null)
	if bool(row.get("uses_pool", false)) and pool != null:
		body.set("bullet_pool", pool)
	if not row.has("behavior"):
		if id == &"runner":
			body.set("hunt_speed", float(row["hunt_speed"]))
			body.set("melee_damage", int(row["melee_damage"]))
			body.set("melee_range", float(row["melee_range"]))
			body.set("melee_cooldown", float(row["melee_cooldown"]))
		else:
			body.set("fire_range", float(row["fire_range"]))
			body.set("fire_interval", float(row["fire_interval"]))
			body.set("hunt_interval", float(row["hunt_interval"]))
			body.set("shot_damage", int(row["shot_damage"]))
			body.set("retarget_interval", float(row["retarget_interval"]))
			if pool != null:
				body.set("bullet_pool", pool)
	apply_entry(body, params)


## Мета входа. Фабрика передаёт способ; фабрика не бросает верёвку сама.
static func apply_entry(body: Node, params: Dictionary) -> void:
	if body == null or not params.has("entry"):
		return
	var via := StringName(params.get("entry", &"door"))
	if via == &"none" or via == &"":
		return
	if via == &"rope":
		var span := float(params.get("rope_span", 1.8))
		var spot: Vector3 = params.get("spawn_to", Vector3.ZERO)
		body.set_meta(&"spawn_lock", span)
		body.set_meta(&"spawn_via", via)
		body.set_meta(&"spawn_to", spot)
		body.set_meta(&"spawn_span", span)
		if body is Node3D:
			var start: Vector3 = spot
			start.y = 4.2
			(body as Node3D).global_position = start
		return
	body.set_meta(&"spawn_via", via)
	body.set_meta(&"spawn_lock", 0.35)
	if params.has("hide_at") and body is Node3D:
		(body as Node3D).global_position = params["hide_at"]
