## Сборное укрытие из плит (лафет, стенка, крыша) вместо цельного ящика. Часть раскладки, не
## отдельный ИИ.
## Крыша режет взрыв ×0,5, если цель под ней, а центр взрыва нет.
## Док: docs/ARCHETYPES.md; docs/IMPLEMENTED.md › Арены
extends Object

const Config := preload("res://scripts/data/config.gd")
const CoverScript := preload("res://scripts/world/cover/cover.gd")
const Catalog := preload("res://scripts/data/catalog.gd")


## Ставит 2–3 плиты в клетку. Соседей прохода не занимает.
static func place(host: Node3D, spot: Vector3, row: Dictionary, template: StringName) -> void:
	var material := StringName(row.get("material_id", &"wood"))
	if material == &"barrel":
		material = &"wood"
	var hp := Catalog.cover_hp(material)
	var pierce := material == &"wood"
	var kit := int(Time.get_ticks_usec())
	for piece: Dictionary in pieces(template):
		var cover := StaticBody3D.new()
		cover.set_script(CoverScript)
		cover.set("material_id", material)
		cover.set("ap_pierces", pierce)
		cover.set("explosive", false)
		cover.set("is_column", false)
		cover.set("hp", hp)
		cover.set("_max_hp", hp)
		cover.set("plate_kind", piece["kind"])
		cover.set("plate_size", piece["size"])
		cover.set_meta(&"kit_id", kit)
		cover.set_meta(&"kit_template", template)
		var at: Vector3 = spot + piece["offset"]
		cover.position = at
		host.add_child(cover)
		if bool(row.get("foreign", false)):
			var mat: StandardMaterial3D = cover.get("_material")
			if mat != null:
				mat.albedo_color = Color(0.72, 0.22, 0.48)
				mat.emission_enabled = true
				mat.emission = Color(0.55, 0.08, 0.32)
				mat.emission_energy_multiplier = 0.8


## Смещения плит внутри клетки 2 м.
static func pieces(template: StringName) -> Array:
	var w := Config.PLATE_WIDTH
	var h := Config.PLATE_HEIGHT
	if template != &"wall" and template != &"roof":
		h = Config.CARRIAGE_HEIGHT
	var t := Config.PLATE_THICK
	var wall := Vector3(w, h, t)
	var side := Vector3(t, h, w)
	if template == &"wall":
		return [
			{ "kind": &"vertical", "size": wall, "offset": Vector3(0.0, h * 0.5, 0.70) },
			{ "kind": &"vertical", "size": side, "offset": Vector3(-0.70, h * 0.5, 0.0) },
			{ "kind": &"vertical", "size": side, "offset": Vector3(0.70, h * 0.5, 0.0) },
		]
	if template == &"roof":
		return [
			{ "kind": &"vertical", "size": side, "offset": Vector3(-0.80, h * 0.5, 0.0) },
			{ "kind": &"vertical", "size": side, "offset": Vector3(0.80, h * 0.5, 0.0) },
			{
				"kind": &"roof",
				"size": Config.PLATE_ROOF_SIZE,
				"offset": Vector3(0.0, Config.PLATE_ROOF_Y, 0.0),
			},
		]
	return [
		{ "kind": &"vertical", "size": side, "offset": Vector3(-0.65, h * 0.5, 0.10) },
		{ "kind": &"vertical", "size": wall, "offset": Vector3(0.10, h * 0.5, 0.65) },
		{ "kind": &"vertical", "size": Vector3(t, h, 1.2), "offset": Vector3(0.65, h * 0.5,
			-0.20) },
	]


## Целая крыша над точкой.
static func roof_over(tree: SceneTree, at: Vector3) -> Node:
	if tree == null:
		return null
	for node in tree.get_nodes_in_group(&"covers"):
		var cover := node as Node3D
		if cover == null or not cover.has_method(&"shelters"):
			continue
		if bool(cover.call(&"shelters", at)):
			return cover
	return null
