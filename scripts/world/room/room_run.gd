## Вход в помещение: сетка, расстановка, зачистка и рубильник.
## Поле ctx.room_run. Зовут main и flow. extends RefCounted. Сетку читает из SceneContext.
## Док: docs/IMPLEMENTED.md
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")
## Подключает layout.gd.
const Layout := preload("res://scripts/world/room/layout.gd")
## Подключает director.gd.
const Director := preload("res://scripts/world/tactics/director.gd")
## Подключает archetypes.gd (планы помещений).
const Archetypes := preload("res://scripts/data/archetypes.gd")
## Подключает biomes.gd (карточки объектов).
const Biomes := preload("res://scripts/data/biomes.gd")
## Подключает fixture.gd.
const FixtureScript := preload("res://scripts/world/hazards/fixture.gd")
## Подключает cover_kit.gd.
const CoverKit := preload("res://scripts/world/cover/cover_kit.gd")
## Подключает kit_crate.gd.
const KitCrate := preload("res://scripts/world/room/kit_crate.gd")
## Подключает room_floor.gd.
const RoomFloor := preload("res://scripts/world/room/room_floor.gd")
## Подключает room_shell.gd.
const RoomShell := preload("res://scripts/world/room/room_shell.gd")
## Подключает room_portals.gd.
const RoomPortals := preload("res://scripts/world/room/room_portals.gd")
## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")
## Подключает room_fog.gd.
const RoomFog := preload("res://scripts/world/room/room_fog.gd")

## Узел главной сцены, куда собирается помещение.
var host: Node3D
## Затемнение неоткрытых комнат. Создаётся вместе с этим модулем.
var fog := RoomFog.new()


## Запоминает узел сцены для сборки помещения.
func setup(p_host: Node3D) -> void:
	host = p_host


## Сетка текущего помещения. Без контекста — пустой словарь, как в изолированной проверке.
func room_layout() -> Dictionary:
	var ctx := SceneContext.current
	if ctx == null:
		return { }
	return ctx.layout


## Пишет сетку в контекст. Главная сцена больше не держит свою копию для модулей.
func _store_layout(value: Dictionary) -> void:
	var ctx := SceneContext.current
	if ctx != null:
		ctx.layout = value


## Герой из контекста. Без сцены — пусто, вход в комнату не падает.
func _player() -> Node3D:
	var ctx := SceneContext.current
	if ctx == null:
		return null
	return ctx.player as Node3D


## Склад пуль из контекста.
func _pool() -> Node:
	var ctx := SceneContext.current
	if ctx == null:
		return null
	return ctx.pool


## Собирает помещение по узлу карты: сетка, враги, награды.
func enter_room() -> void:
	var hero := _player()
	if hero != null and hero.has_method(&"reset_vault"):
		hero.call(&"reset_vault")
	fog.clear()
	host.free_group(&"doors")
	host.free_group(&"goods")
	host.free_group(&"grenades")
	host.free_group(&"charges")
	host.free_group(&"enemies")
	host.free_group(&"pickups")
	host.free_group(&"kit_crates")
	host.free_group(&"gadgets")
	host.free_group(&"hazards")
	host.free_group(&"gates")
	host.free_group(&"fixtures")
	host.free_group(&"siege_crates")
	host.free_group(&"siege_shell")
	host.free_group(&"siege_doors")
	set_arena_shell(true)
	var panel := host.get_tree().get_first_node_in_group(&"offers")
	if panel != null:
		panel.call(&"hide_offers")
	var flow := host.get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		return
	var node: Dictionary = flow.call(&"current_node")
	if node.is_empty():
		return
	var waves := host.get_tree().get_first_node_in_group(&"waves")
	if waves != null:
		waves.call(&"stop_fight")
	var pool := _pool()
	if pool != null:
		pool.call(&"disarm")
	var nxt: Array = node["next"]
	var radius := Config.ARENA_SIZE_SMALL
	if int(node["layer"]) >= 3 or StringName(node["type"]) == Layout.ROOM_BOSS:
		radius = Config.ARENA_SIZE_MEDIUM
	var arena_rng: RandomNumberGenerator = flow.get("streams").get("arena")
	var bag := SceneContext.current
	if bag != null:
		bag.arena_seed = int(arena_rng.seed)
		bag.preview_salt = 0
	var siege := host.get_tree().get_first_node_in_group(&"siege")
	if siege != null and bool(siege.call(&"active")):
		var biome := posmod(int(flow.get(&"seed_value")), 3)
		flow.set(&"floor_index", biome)
		_store_layout(siege.call(&"make_layout", biome, arena_rng))
		var night := host.get_tree().get_first_node_in_group(&"night")
		if night != null:
			night.call(&"enter_room")
		apply_layout(room_layout())
		if siege.has_method(&"build_shell"):
			siege.call(&"build_shell", host)
		set_arena_shell(false)
		move_player()
		siege.call(&"begin")
		return
	var room_type := StringName(node["type"])
	var map_rng: RandomNumberGenerator = flow.get("streams").get("map")
	var hz := 0
	if room_type == Layout.ROOM_COMBAT or room_type == Layout.ROOM_ELITE:
		hz = 1 if bool(node.get("want_hazard", false)) else 0
	_store_layout(Layout.make_arena(
		arena_rng,
		int(flow.call(&"current_biome")),
		radius,
		maxi(1, nxt.size()),
		room_type,
		map_rng,
		hz,
	))
	var night := host.get_tree().get_first_node_in_group(&"night")
	if night != null:
		night.call(&"enter_room")
	apply_layout(room_layout())
	move_player()
	fog.bind(host, room_layout())
	var fight: Dictionary = { }
	if flow.has_method(&"take_fight"):
		fight = flow.call(&"take_fight")
	if not fight.is_empty():
		if Layout.fights(room_type):
			var sync_rng: RandomNumberGenerator = flow.get("streams").get("enemy")
			Director.plan(room_type, int(flow.get("floor_index")), sync_rng)
		resume_fight(fight, waves)
	elif Layout.fights(room_type) and not bool(flow.call(&"room_done")):
		if waves != null:
			var enemy_rng: RandomNumberGenerator = flow.get("streams").get("enemy")
			var plan: Array = Director.plan(
				room_type,
				int(flow.get("floor_index")),
				enemy_rng,
				Archetypes.body_k(room_layout()),
			)
			if SceneContext.current != null and SceneContext.current.loot != null:
				SceneContext.current.loot.box_count = 0
			if room_type == Layout.ROOM_BOSS:
				_grant_boss_grenades()
			waves.call(&"fight_waves", plan, spawn_points())
	else:
		flow.call(&"on_room_cleared")
		ensure_player_doors()
	var dbg = null if SceneContext.current == null else SceneContext.current.debug
	if dbg != null:
		dbg.refresh_if_visible()


## Продолжает сохранённый бой: герой, укрытия, волны, затемнение, ящик аптечек.
func resume_fight(fight: Dictionary, waves: Node) -> void:
	if SceneContext.current != null and SceneContext.current.loot != null:
		SceneContext.current.loot.box_count = 0
	var player: Node3D = _player()
	if player != null and fight.has("px"):
		player.global_position = Vector3(
			float(fight.get("px", 0.0)),
			float(fight.get("py", player.global_position.y)),
			float(fight.get("pz", 0.0)),
		)
		player.rotation.y = float(fight.get("pr", 0.0))
		if player is CharacterBody3D:
			(player as CharacterBody3D).velocity = Vector3.ZERO
	var saved: Array = fight.get("cv", [])
	var covers: Array = host.get_tree().get_nodes_in_group(&"covers")
	for index: int in mini(saved.size(), covers.size()):
		var cover: Node = covers[index]
		var left := int(saved[index])
		cover.set(&"hp", left)
		if cover.has_method(&"_refresh"):
			cover.call(&"_refresh")
		if left <= 0:
			cover.queue_free()
	if waves != null and waves.has_method(&"restore_fight"):
		waves.call(&"restore_fight", fight, spawn_points())
	if fight.has("fog"):
		fog.restore_ids(fight.get("fog", []))
	else:
		fog.open_all()
	if fight.has("bk"):
		_kit_crate(room_layout(), int(fight.get("bk", 0)))


## Добавляет герою гранаты перед боем с командиром объекта.
func _grant_boss_grenades() -> void:
	var player := host.get_tree().get_first_node_in_group(&"player")
	if player == null:
		return
	player.set(&"grenades", int(player.get(&"grenades")) + Config.BOSS_GRENADES)


## Если выход игрока ещё закрыт, открывает двери после зачистки.
func ensure_player_doors() -> void:
	for item in host.get_tree().get_nodes_in_group(&"doors"):
		if StringName(item.get(&"role")) != &"player":
			continue
		if bool(item.get(&"lit")):
			return
	if SceneContext.current != null and SceneContext.current.portals != null:
		SceneContext.current.portals.open_doors()


## Сообщает flow о зачистке и показывает подсказку на панель боя.
func room_cleared() -> void:
	var flow := host.get_tree().get_first_node_in_group(&"flow")
	if flow != null:
		flow.call(&"on_room_cleared")
	var hud := host.get_tree().get_first_node_in_group(&"hud")
	if hud != null:
		hud.call(&"show_event", host.cleared_hint())


## Рубильник: перехватывает турель, может включить свет, кладёт патроны рядом.
func pull_switch(at: Vector3 = Vector3.ZERO) -> void:
	var flow := host.get_tree().get_first_node_in_group(&"flow")
	var biome := 0 if flow == null else int(flow.call(&"current_biome"))
	var night := host.get_tree().get_first_node_in_group(&"night")
	var night_on := night != null and bool(night.call(&"active"))
	var lit := true
	if night_on:
		lit = bool(night.call(&"try_switch_lights"))
	elif night != null:
		night.set(&"room_lit", true)
	var bag := SceneContext.current
	if bag != null:
		bag.lights_on = lit
	apply_look(biome, room_layout())
	host.free_group(&"gates")
	for node in host.get_tree().get_nodes_in_group(&"fixtures"):
		if is_instance_valid(node) and node.has_method(&"capture"):
			node.call(&"capture")
	var weapon := host.get_tree().get_first_node_in_group(&"weapon")
	var gun := &"rifle"
	if weapon != null:
		gun = StringName(weapon.call(&"active_gun"))
	var spot := at + Vector3(0.0, 0.4, 0.8)
	var drop: StringName = &"shell" if gun == &"shotgun" else &"ammo"
	if SceneContext.current != null and SceneContext.current.loot != null:
		SceneContext.current.loot.spawn_pickup(drop, spot, Config.SWITCH_AMMO, 0.0, gun)
	var hud := host.get_tree().get_first_node_in_group(&"hud")
	if hud != null:
		var note := "Турель охраны перехвачена."
		if night_on and lit:
			note = "Турель охраны перехвачена. Свет включён."
		elif night_on:
			note = "Турель охраны перехвачена."
		hud.call(&"show_event", note)


## После зачистки гасит турели охраны.
func calm_turrets() -> void:
	for node in host.get_tree().get_nodes_in_group(&"fixtures"):
		if is_instance_valid(node) and node.has_method(&"calm"):
			node.call(&"calm")


## Ставит укрытия, добычу тупика, опасности, пол, стены и двери по сетке.
func apply_layout(layout: Dictionary) -> void:
	host.free_group(&"covers")
	host.free_group(&"hazards")
	host.free_group(&"gates")
	host.free_group(&"fixtures")
	var tactics := host.get_tree().get_first_node_in_group(&"tactics")
	if tactics != null:
		tactics.call(&"bind", layout)
	var biome := int(layout.get("biome", 0))
	var look_bag := SceneContext.current
	if look_bag != null:
		look_bag.lights_on = false
	apply_look(biome, layout)
	for cover: Dictionary in layout.get("covers", []):
		var kind := StringName(cover["kind"])
		var row: Dictionary = Catalog.covers().get(kind, { }).duplicate(true)
		if row.is_empty():
			continue
		if cover.has("hp"):
			row["hp"] = int(cover["hp"])
		if cover.has("is_column"):
			row["is_column"] = bool(cover["is_column"])
		if cover.has("material_id"):
			row["material_id"] = cover["material_id"]
		if bool(cover.get("foreign", false)):
			row["foreign"] = true
		var spot := grid_at(cover)
		var assembled := StringName(cover.get("assembled", &""))
		if assembled != &"":
			row["assembled"] = assembled
			CoverKit.place(host, spot, row, assembled)
			continue
		add_cover(spot, row)
	_stub_loot(layout)
	_kit_crate(layout, Config.BOSS_KIT_N)
	FixtureScript.place(host, layout)
	var siege := host.get_tree().get_first_node_in_group(&"siege")
	if siege == null or not bool(siege.call(&"active")):
		rebuild_floor(layout)
		rebuild_shell(layout)
		RoomPortals.place(host, layout)
	if tactics != null and tactics.has_method(&"warm_nav"):
		tactics.call(&"warm_nav")
	var waves := host.get_tree().get_first_node_in_group(&"waves")
	if waves != null:
		waves.call(&"reinforce")


## Красит пол, стены, небо и свет по объекту. Ночью без света гасит зал.
func apply_look(biome: int, layout: Dictionary = { }) -> void:
	var data := Biomes.row(biome)
	var floor_color := Config.FLOOR_COLOR
	if biome >= 0 and biome < Config.BIOME_COLORS.size():
		floor_color = Config.BIOME_COLORS[biome]
	if layout.has("floor_color"):
		floor_color = layout["floor_color"]
	for node in host.get_tree().get_nodes_in_group(&"arena_floor"):
		for child in node.get_children():
			if (
				child is MeshInstance3D
				and (child as MeshInstance3D).material_override is StandardMaterial3D
			):
				var mesh := child as MeshInstance3D
				(mesh.material_override as StandardMaterial3D).albedo_color = floor_color
	var bag := SceneContext.current
	if bag == null:
		RoomFloor.paint_lanes(host, layout, floor_color)
		return
	if bag.floor_material != null:
		bag.floor_material.albedo_color = floor_color
	RoomFloor.paint_lanes(host, layout, floor_color)
	var wall: Color = data["wall"]
	if layout.has("wall_color"):
		wall = layout["wall_color"]
	for material: StandardMaterial3D in bag.wall_materials:
		material.albedo_color = wall
	if bag.world_environment != null:
		bag.world_environment.ambient_light_color = data["ambient"]
		bag.world_environment.background_color = data["sky"]
		bag.world_environment.fog_enabled = false
	if bag.world_light != null:
		bag.world_light.light_color = data["light"]
		var energy := float(data["energy"])
		var night := host.get_tree().get_first_node_in_group(&"night")
		var night_on := night != null and bool(night.call(&"active"))
		var room_lit := true if night == null else bool(night.get(&"room_lit"))
		if night_on and not room_lit and not bag.lights_on:
			energy = Config.NIGHT_DARK_ENERGY
		elif biome == 2 and not bag.lights_on:
			energy *= Config.NIGHT_LIGHT_DIM
		elif bag.lights_on:
			energy *= 1.2
		bag.world_light.light_energy = energy
		if bag.world_environment != null and night_on and not room_lit and not bag.lights_on:
			bag.world_environment.ambient_light_energy = Config.NIGHT_DARK_ENERGY
			bag.world_environment.ambient_light_color = Color.BLACK
			bag.world_environment.background_color = Color.BLACK
			bag.world_environment.glow_enabled = false
		elif bag.world_environment != null:
			bag.world_environment.ambient_light_energy = 1.0
			bag.world_environment.glow_enabled = bag.glow_base > 0.0
		bag.world_light.shadow_enabled = not (night_on and not room_lit and not bag.lights_on)


## Клетка сетки в мировые координаты.
func grid_at(cell: Dictionary, y: float = 0.0) -> Vector3:
	return Vector3(float(cell["x"]) * Config.GRID_STEP, y, float(cell["z"]) * Config.GRID_STEP)


## Ставит героя внутрь от входной двери и обнуляет скорость.
func move_player() -> void:
	var lift := Config.PLAYER_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE
	var player: Node3D = _player()
	if player == null:
		return
	var entry: Dictionary = room_layout().get("entry_door", { })
	if not entry.is_empty():
		var at := RoomPortals.inside(entry)
		var wall := StringName(entry.get("wall", &"n"))
		match wall:
			&"s":
				at.z -= 0.7
				player.rotation.y = 0.0
			&"e":
				at.x -= 0.7
				player.rotation.y = PI * 0.5
			&"w":
				at.x += 0.7
				player.rotation.y = -PI * 0.5
			_:
				at.z += 0.7
				player.rotation.y = PI
		at.y = lift
		player.position = at
	else:
		var cell: Dictionary = room_layout().get("player", { "x": 0, "z": 0 })
		player.position = grid_at(cell, lift)
	if player is CharacterBody3D:
		(player as CharacterBody3D).velocity = Vector3.ZERO


## Точки выхода противника: внутрь от дверей, иначе клетки появления штампа.
func spawn_points() -> Array:
	var points: Array = []
	for door: Dictionary in room_layout().get("enemy_doors", []):
		points.append(RoomPortals.inside(door))
	if points.is_empty():
		for spawn: Dictionary in room_layout().get("spawns", []):
			points.append(grid_at(spawn, 0.9))
	return points


## Ставит одно укрытие по карточке каталога. Чужой элемент красится отдельно.
func add_cover(spot: Vector3, row: Dictionary) -> void:
	var cover := StaticBody3D.new()
	cover.set_script(row["script"])
	cover.set("is_column", bool(row["is_column"]))
	cover.set("hp", int(row["hp"]))
	cover.set("_max_hp", int(row["hp"]))
	cover.set("material_id", row["material_id"])
	cover.set("ap_pierces", bool(row["ap_pierces"]))
	cover.set("explosive", bool(row["explosive"]))
	if row.has("height"):
		cover.set("box_height", float(row["height"]))
	if bool(row.get("prop", false)):
		cover.set("prop", true)
		cover.set("ap_pierces", false)
	cover.position = spot
	host.add_child(cover)
	if bool(row.get("foreign", false)):
		var mat: StandardMaterial3D = cover.get("_material")
		if mat != null:
			mat.albedo_color = Color(0.72, 0.22, 0.48)
			mat.emission_enabled = true
			mat.emission = Color(0.55, 0.08, 0.32)
			mat.emission_energy_multiplier = 0.8


## Патроны, ящик или аптечка в тупике. Ствол не кладёт.
func _stub_loot(layout: Dictionary) -> void:
	var ctx := SceneContext.current
	if ctx == null or ctx.loot == null:
		return
	var step := Config.GRID_STEP
	var board := host.get_tree().get_first_node_in_group(&"loadout")
	var flow := host.get_tree().get_first_node_in_group(&"flow")
	var floor_n := 0 if flow == null else int(flow.get(&"floor_index"))
	for row: Dictionary in layout.get("stub_loot", []):
		var kind := StringName(row.get("kind", &"ammo"))
		if kind == &"gun" or kind == &"shotgun" or kind == &"heal":
			continue
		var spot := Vector3(float(row.get("x", 0)) * step, 0.4, float(row.get("z", 0)) * step)
		if kind == &"kit":
			if board != null and int(board.get(&"kits")) >= Config.KIT_CAP:
				ctx.loot.call(&"spawn_pickup", &"ammo", spot, Config.roll_ammo(&"runner", floor_n), 0.0)
			else:
				ctx.loot.call(&"spawn_pickup", &"kit", spot, 1, 0.0)
		elif kind == &"box":
			ctx.loot.call(&"spawn_pickup", &"box", spot, Config.REWARD_SPECIAL, 0.0)
		else:
			ctx.loot.call(&"spawn_pickup", &"ammo", spot, Config.roll_ammo(&"runner", floor_n), 0.0)


## Ящик аптечек у входа командира объекта. n — сколько ещё лежит.
func _kit_crate(layout: Dictionary, n: int) -> void:
	host.free_group(&"kit_crates")
	var row: Dictionary = layout.get("kit_crate", { })
	if row.is_empty():
		return
	var crate := StaticBody3D.new()
	crate.set_script(KitCrate)
	crate.set(&"left", maxi(0, n))
	crate.position = grid_at(row)
	host.add_child(crate)


## Пересобирает пол и запоминает материал в контексте.
func rebuild_floor(layout: Dictionary) -> void:
	var mat: StandardMaterial3D = RoomFloor.rebuild(host, layout)
	var bag := SceneContext.current
	if bag != null:
		bag.floor_material = mat


## Пересобирает стены по маске и запоминает материалы в контексте.
func rebuild_shell(layout: Dictionary) -> void:
	var mats: Array[StandardMaterial3D] = RoomShell.rebuild(host, layout)
	var bag := SceneContext.current
	if bag != null:
		bag.wall_materials = mats


## Квадратный пол арены без маски помещения.
func build_floor() -> void:
	rebuild_floor({ })


## Четыре стены квадрата арены.
func build_walls() -> void:
	var mats: Array[StandardMaterial3D] = RoomShell.build(host)
	var bag := SceneContext.current
	if bag != null:
		bag.wall_materials = mats


## Включает или гасит квадрат арены. В осаде квадрат выключается.
func set_arena_shell(on: bool) -> void:
	RoomShell.set_enabled(host, on)
