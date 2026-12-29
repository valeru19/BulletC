## Фабрика врагов: тело из каталога, без ствола, игровой появление только через фабрику.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd, catalog.gd, director.gd, layout.gd, enemy_factory.gd.
## Док: docs/ENEMIES.md.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")
## Подключает director.gd.
const Director := preload("res://scripts/world/tactics/director.gd")
## Подключает layout.gd.
const Layout := preload("res://scripts/world/room/layout.gd")
## Подключает enemy_factory.gd.
const Factory := preload("res://scripts/actors/enemies/core/enemy_factory.gd")

## Пути скриптов врагов: прямой new тела с этими путями вне фабрики запрещён.
const ENEMY_SCRIPTS: PackedStringArray = [
	"res://scripts/actors/enemies/roles/enemy_runner.gd",
	"res://scripts/actors/enemies/roles/enemy_shooter.gd",
	"res://scripts/actors/enemies/roles/enemy_profile.gd",
	"res://scripts/actors/enemies/roles/enemy_special.gd",
	"res://scripts/actors/enemies/core/enemy_body.gd",
	"res://scripts/actors/boss.gd",
]


## Прогон уже запущен.
var _ran := false


## Один раз гоняет каталог, запрет стволов, пути появления и повтор плана пачек.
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


## Для каждого id каталога create_body и init_body дают скрипт, радиус, здоровье, группы и коллайдер без ствола.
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


## Число дочерних CollisionShape3D у тела.
func _shape_count(body: Node) -> int:
	var n := 0
	for child in body.get_children():
		if child is CollisionShape3D:
			n += 1
	return n


## enemy_factory.gd не тянет стволы, снаряжение и сам не бросает аффиксы.
func _no_gear() -> int:
	var src := FileAccess.get_file_as_string("res://scripts/actors/enemies/core/enemy_factory.gd")
	if src.contains("weapon.gd") or src.contains("loadout.gd") or src.contains("Relics"):
		push_error("фабрика тянет стволы или снаряжение")
		return 1
	if src.contains("Affix.roll"):
		push_error("фабрика сама бросает аффиксы")
		return 1
	return 0


## Обходит scripts/ кроме папки проверок и ищет прямой new тела врага.
func _spawn_paths() -> int:
	var bad := 0
	bad += _walk("res://scripts")
	return bad


## Рекурсивно обходит папку, пропуская папку проверок.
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


## В одном .gd ищет CharacterBody3D.new вместе с скриптом врага, кроме фабрики и ролей.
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


## Текст упоминает скрипт врага или Catalog.enemies с set_script.
func _mentions_enemy_script(text: String) -> bool:
	for path: String in ENEMY_SCRIPTS:
		if text.contains(path):
			return true
	if text.contains('row["script"]') and text.contains("Catalog.enemies"):
		return true
	if text.contains("Catalog.enemies()") and text.contains("set_script"):
		return true
	return false


## Один код операции дважды даёт одинаковый непустой план пачек.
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


## Строка состава пачек Director.plan для кода seed на дворе.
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
