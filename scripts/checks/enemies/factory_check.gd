## Фабрика врагов: карточка каталога, без стволов, игровой спавн только через неё.
## Проверка, в игру не входит.
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const Catalog := preload("res://scripts/data/catalog.gd")
const Director := preload("res://scripts/world/tactics/director.gd")
const Layout := preload("res://scripts/world/room/layout.gd")
const Factory := preload("res://scripts/actors/enemies/core/enemy_factory.gd")

const ENEMY_SCRIPTS: PackedStringArray = [
	"res://scripts/actors/enemies/roles/enemy_runner.gd",
	"res://scripts/actors/enemies/roles/enemy_shooter.gd",
	"res://scripts/actors/enemies/roles/enemy_profile.gd",
	"res://scripts/actors/enemies/roles/enemy_special.gd",
	"res://scripts/actors/enemies/core/enemy_body.gd",
	"res://scripts/actors/boss.gd",
]


var _ran := false


func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	var bad := 0
	bad += _catalog_bodies()
	bad += _no_gear()
	bad += _spawn_paths()
	bad += _packs()
	print("FACTORY bad=%d" % bad)
	if bad > 0:
		push_error("фабрика врагов разошлась")
		quit(1)
		return true
	print("FACTORY_EXIT 0")
	quit(0)
	return true


func _catalog_bodies() -> int:
	var bad := 0
	var world := Node3D.new()
	root.add_child(world)
	for id: Variant in Catalog.enemies():
		var kind := StringName(id)
		var row: Dictionary = Catalog.enemies()[kind]
		var body: CharacterBody3D = Factory.create_body(kind)
		if body == null:
			push_error("фабрика не создала %s" % String(kind))
			bad += 1
			continue
		if body.get_script() != row["script"]:
			push_error("%s скрипт не из каталога" % String(kind))
			bad += 1
		if float(body.get_meta(&"body_radius", -1.0)) != Config.body_radius(kind):
			push_error("%s радиус не BODY_RADIUS" % String(kind))
			bad += 1
		if body.get_node_or_null("Weapon") != null:
			push_error("%s create_body выдал ствол" % String(kind))
			bad += 1
		Factory.init_body(body, kind, {"hp_scale": 1.0, "affixes": []})
		if int(body.get(&"hp")) != int(row["hp"]):
			push_error("%s hp не из карточки" % String(kind))
			bad += 1
		world.add_child(body)
		if not body.is_in_group(&"enemies"):
			push_error("%s не в enemies" % String(kind))
			bad += 1
		var boss := String(kind).begins_with("boss") or String(kind).begins_with("mini")
		if boss and not body.is_in_group(&"bosses"):
			push_error("%s не в bosses" % String(kind))
			bad += 1
		if _shape_count(body) < 1:
			push_error("%s без коллайдера" % String(kind))
			bad += 1
		if body.get_node_or_null("Weapon") != null:
			push_error("%s после init есть ствол" % String(kind))
			bad += 1
		body.queue_free()
	world.queue_free()
	return bad


func _shape_count(body: Node) -> int:
	var n := 0
	for child in body.get_children():
		if child is CollisionShape3D:
			n += 1
	return n


func _no_gear() -> int:
	var src := FileAccess.get_file_as_string("res://scripts/actors/enemies/core/enemy_factory.gd")
	if src.contains("weapon.gd") or src.contains("loadout.gd") or src.contains("Relics"):
		push_error("фабрика тянет стволы или снаряжение")
		return 1
	if src.contains("Affix.roll"):
		push_error("фабрика сама бросает аффиксы")
		return 1
	return 0


func _spawn_paths() -> int:
	var bad := 0
	bad += _walk("res://scripts")
	return bad


func _walk(folder: String) -> int:
	var dir := DirAccess.open(folder)
	if dir == null:
		push_error("нет папки %s" % folder)
		return 1
	var bad := 0
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if name == "." or name == "..":
			name = dir.get_next()
			continue
		var child := folder.path_join(name)
		if dir.current_is_dir():
			if name == "checks":
				name = dir.get_next()
				continue
			bad += _walk(child)
		else:
			bad += _file(child)
		name = dir.get_next()
	dir.list_dir_end()
	return bad


func _file(path: String) -> int:
	if path.ends_with("enemy_factory.gd") or path.ends_with("catalog.gd"):
		return 0
	if not path.ends_with(".gd"):
		return 0
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		return 0
	if (
		path.contains("/actors/enemy_")
		or path.ends_with("boss.gd")
		or path.ends_with("boss_attacks.gd")
	):
		return 0
	var hits := 0
	if text.contains("CharacterBody3D.new()") and _mentions_enemy_script(text):
		push_error("прямой new тела: %s" % path)
		hits += 1
	return hits


func _mentions_enemy_script(text: String) -> bool:
	for path: String in ENEMY_SCRIPTS:
		if text.contains(path):
			return true
	if text.contains('row["script"]') and text.contains("Catalog.enemies"):
		return true
	if text.contains("Catalog.enemies()") and text.contains("set_script"):
		return true
	return false


func _packs() -> int:
	var a := _plan_key(35)
	var b := _plan_key(35)
	if a != b:
		push_error("один код операции дал разный состав пачек")
		return 1
	if a.is_empty():
		push_error("пустой план пачек")
		return 1
	return 0


func _plan_key(seed: int) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var plan: Array = Director.plan(Layout.ROOM_COMBAT, 2, rng)
	var bits: PackedStringArray = PackedStringArray()
	for wave: Variant in plan:
		var pack: PackedStringArray = PackedStringArray()
		for raw: Variant in wave as Array:
			pack.append(String(raw))
		bits.append(",".join(pack))
	return "|".join(bits)
