## Стенд помещения для замера пика: маска, стены, сборки, опасности.
## Зовут проверки. extends Object. В обычную игру не входит.
## Док: docs/IMPLEMENTED.md
extends Object

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")
## Подключает layout.gd.
const Layout := preload("res://scripts/world/room/layout.gd")
## Подключает room_shape.gd.
const RoomShape := preload("res://scripts/world/room/room_shape.gd")
## Подключает cover_kit.gd.
const CoverKit := preload("res://scripts/world/cover/cover_kit.gd")
## Подключает room_zones.gd.
const RoomZones := preload("res://scripts/world/room/room_zones.gd")
## Подключает cover.gd.
const CoverScript := preload("res://scripts/world/cover/cover.gd")
## Подключает hazard.gd.
const HazardScript := preload("res://scripts/world/hazards/hazard.gd")
## Подключает fixture.gd.
const FixtureScript := preload("res://scripts/world/hazards/fixture.gd")
## Подключает door.gd.
const DoorScript := preload("res://scripts/world/room/door.gd")
## Подключает cover_fade.gd.
const FadeScript := preload("res://scripts/world/cover/cover_fade.gd")
## Подключает night.gd.
const NightScript := preload("res://scripts/world/night/night.gd")

## Какие формы стенда ищутся перебором кода: кольцо, лабиринт, крест.
const FORMS: Dictionary = {
	&"ring": { "biome": 2, "kind": &"ring" },
	&"maze": { "biome": 0, "kind": &"maze_rect" },
	&"cross": { "biome": 1, "kind": &"cross" },
}


## Ищет штамп нужной формы перебором кодов. Не нашёл — пустой словарь.
static func make(form: StringName) -> Dictionary:
	var spec: Dictionary = FORMS.get(form, FORMS[&"ring"])
	var biome := int(spec["biome"])
	var want: StringName = spec["kind"]
	for seed: int in range(1, 400):
		var rng := RandomNumberGenerator.new()
		rng.seed = seed * 17 + biome * 1009
		var built: Dictionary = Layout.make_arena(rng, biome, Config.ARENA_SIZE_SMALL, 2)
		if StringName(built.get("shape_kind", &"")) == want:
			return built
	return { }


## Ставит на стенд пол, стены, двери, укрытия, опасности и при необходимости ночь.
static func stamp(host: Node3D, built: Dictionary, night_on: bool = false) -> Dictionary:
	var stats := {
		"walls": 0,
		"covers": 0,
		"kits": 0,
		"hazards": 0,
		"form": String(built.get("shape_kind", &"")),
	}
	if built.is_empty():
		return stats
	var mask: Dictionary = built.get("mask", { })
	var cores: Dictionary = built.get("cores", { })
	var step := Config.GRID_STEP
	var thick := Config.WALL_THICKNESS
	var height := Config.WALL_HEIGHT
	var lift := height * 0.5
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = Config.LAYER_WORLD
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(160.0, 1.0, 160.0)
	floor_shape.shape = box
	floor_shape.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_shape)
	host.add_child(floor_body)
	var doors: Dictionary = { }
	var door_rows: Array = built.get("player_doors", []) + built.get("enemy_doors", [])
	var entry: Dictionary = built.get("entry_door", { })
	if not entry.is_empty():
		door_rows.append(entry)
	for row: Dictionary in door_rows:
		doors[
			"%s:%d:%d" % [String(row.get("wall", &"n")), int(row.get("x", 0)), int(row.get("z", 0))]
		] = true
		var portal := Node3D.new()
		portal.set_script(DoorScript)
		portal.set(&"role", StringName(row.get("role", &"enemy")))
		portal.set(&"wall", StringName(row.get("wall", &"n")))
		portal.position = Vector3(float(row.get("x", 0)) * step, 0.0, float(row.get("z", 0)) * step)
		host.add_child(portal)
	for run: Dictionary in RoomShape.merged_walls(mask, doors):
		var cells: Array = run.get("cells", [])
		if cells.is_empty():
			continue
		var wall := StringName(run.get("wall", &"n"))
		var a: Vector2i = cells[0]
		var b: Vector2i = cells[cells.size() - 1]
		var mid := Vector3(
			(float(a.x) + float(b.x)) * 0.5 * step,
			lift,
			(float(a.y) + float(b.y)) * 0.5 * step,
		)
		var size := Vector3.ZERO
		match wall:
			&"s":
				size = Vector3(absi(b.x - a.x) * step + step, height, thick)
				mid.z += step * 0.5
			&"e":
				size = Vector3(thick, height, absi(b.y - a.y) * step + step)
				mid.x += step * 0.5
			&"w":
				size = Vector3(thick, height, absi(b.y - a.y) * step + step)
				mid.x -= step * 0.5
			_:
				size = Vector3(absi(b.x - a.x) * step + step, height, thick)
				mid.z -= step * 0.5
		_wall(host, size, mid)
		stats["walls"] = int(stats["walls"]) + 1
	for key: Vector2i in cores.keys():
		_wall(
			host,
			Vector3(step, height, step),
			Vector3(float(key.x) * step, lift, float(key.y) * step),
		)
		stats["walls"] = int(stats["walls"]) + 1
	RoomZones.stamp(host, built)
	for cover: Dictionary in built.get("covers", []):
		var kind := StringName(cover.get("kind", &"wood"))
		var row: Dictionary = Catalog.covers().get(kind, { }).duplicate(true)
		if row.is_empty():
			continue
		if cover.has("hp"):
			row["hp"] = int(cover["hp"])
		if cover.has("is_column"):
			row["is_column"] = bool(cover["is_column"])
		if cover.has("material_id"):
			row["material_id"] = cover["material_id"]
		var spot := Vector3(float(cover.get("x", 0)) * step, 0.0, float(cover.get("z", 0)) * step)
		var assembled := StringName(cover.get("assembled", &""))
		if assembled != &"":
			CoverKit.place(host, spot, row, assembled)
			stats["kits"] = int(stats["kits"]) + 1
		else:
			var body := StaticBody3D.new()
			body.set_script(CoverScript)
			body.set("is_column", bool(row.get("is_column", false)))
			body.set("hp", int(row.get("hp", 90)))
			body.set("_max_hp", int(row.get("hp", 90)))
			body.set("material_id", row.get("material_id", &"wood"))
			body.set("ap_pierces", bool(row.get("ap_pierces", true)))
			body.set("explosive", bool(row.get("explosive", false)))
			if bool(row.get("prop", false)) or bool(cover.get("prop", false)):
				body.set("prop", true)
				body.set("ap_pierces", false)
			if row.has("height"):
				body.set("box_height", float(row["height"]))
			body.position = spot
			host.add_child(body)
			stats["covers"] = int(stats["covers"]) + 1
	for hazard: Dictionary in built.get("hazards", []):
		var body := StaticBody3D.new()
		body.set_script(HazardScript)
		body.set(&"kind", StringName(hazard.get("kind", &"plate")))
		body.position = Vector3(
			float(hazard.get("x", 0)) * step,
			0.0,
			float(hazard.get("z", 0)) * step,
		)
		host.add_child(body)
		stats["hazards"] = int(stats["hazards"]) + 1
	for mode: StringName in [&"turret", &"switch"]:
		var cell: Variant = built.get(mode, { })
		if cell is Dictionary and not (cell as Dictionary).is_empty():
			var fix := StaticBody3D.new()
			fix.set_script(FixtureScript)
			fix.set(&"mode", mode)
			fix.position = Vector3(
				float(cell.get("x", 0)) * step,
				0.0,
				float(cell.get("z", 0)) * step,
			)
			host.add_child(fix)
	var fade := Node.new()
	fade.set_script(FadeScript)
	host.add_child(fade)
	if night_on:
		var night := Node.new()
		night.set_script(NightScript)
		night.set(&"test_on", true)
		night.set(&"room_lit", false)
		host.add_child(night)
	return stats


## Точки на полу стенда для расстановки тел. Мало свободных клеток — добивает рядом.
static func pads(built: Dictionary, n: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var mask: Dictionary = built.get("mask", { })
	var blocked: Dictionary = built.get("blocked", { })
	var cores: Dictionary = built.get("cores", { })
	var keys: Array = mask.keys()
	if keys.is_empty():
		for i: int in n:
			out.append(Vector3(float(i) * 0.8, 0.7, 2.0))
		return out
	var i := 0
	while out.size() < n and i < keys.size() * 2:
		var cell: Vector2i = keys[i % keys.size()]
		i += 1
		if blocked.has(cell) or cores.has(cell):
			continue
		out.append(Vector3(float(cell.x) * Config.GRID_STEP, 0.7, float(cell.y) * Config.GRID_STEP))
	while out.size() < n:
		out.append(Vector3(float(out.size()) * 0.8, 0.7, 2.0))
	return out


## Одна стена стенда: столкновение мира без меша.
static func _wall(host: Node3D, size: Vector3, at: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Config.LAYER_WORLD
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	host.add_child(body)
