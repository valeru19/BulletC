## Правила пути: ширина 2,39/2,4, ломка дерева, фланг, ночной поиск, слух, окно, пересчёт карты после слома.
## Проверка, в игру не входит. Зовётся без окна. Читает scripts/data/config.gd, scripts/world/tactics/tactics.gd, scripts/world/cover/cover.gd, scripts/world/night/night.gd, scripts/world/night/night_sense.gd, scripts/data/catalog.gd.
## Док: docs/ENEMIES.md
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает tactics.gd.
const TacticsScript := preload("res://scripts/world/tactics/tactics.gd")
## Подключает cover.gd.
const CoverScript := preload("res://scripts/world/cover/cover.gd")
## Подключает night.gd.
const NightScript := preload("res://scripts/world/night/night.gd")
## Подключает night_sense.gd.
const NightSense := preload("res://scripts/world/night/night_sense.gd")
## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")

## Шаг прогона.
var _phase := 0
## Число ошибок.
var _bad := 0
## Хозяин стенда.
var _window_host: Node3D


## Кадр 0 гоняет ширину, ломку, фланг, ночь и слух; кадр 1 — окно и пересчёт карты.
func _process(_delta: float) -> bool:
	if _phase == 0:
		_bad += _wide_gap()
		_bad += _cover_break()
		_bad += _flank()
		_bad += _night_hunt()
		_bad += _hear()
		_boot_window()
		_phase = 1
		return false
	if _phase == 1:
		_bad += _window()
		_bad += _rebuild_on_break()
		print("G7_NAV_RULES bad=%d" % _bad)
		if _bad != 0:
			print("G7_NAV_RULES_EXIT 1")
			quit(1)
		else:
			print("G7_NAV_RULES_EXIT 0")
			quit(0)
		return true
	return true


## Коридор 2,4 м проходим для широкого тела, 2,39 м — нет.
func _wide_gap() -> int:
	var nav_ok := _corridor(2.4, true)
	var nav_no := _corridor(2.39, false)
	print("G7_NAV_RULES wide_2.4=%s wide_2.39=%s" % [str(nav_ok), str(nav_no)])
	if not nav_ok or not nav_no:
		push_error("просвет 2,4/2,39")
		return 1
	return 0


## Красит две стены с просветом width и сравнивает достижимость reachable(..., true) с ожиданием.
func _corridor(width: float, expect_wide: bool) -> bool:
	var tactics := _tactics()
	tactics.call(&"bind", { "radius": 12, "span": 12, "mask": { }, "cores": { } })
	var nav: Variant = tactics.call(&"nav_field")
	var half := width * 0.5
	nav.paint_rect(Vector2(-20.0, -12.0), Vector2(-half, 12.0), true)
	nav.paint_rect(Vector2(half, -12.0), Vector2(20.0, 12.0), true)
	nav.set_open_width(width)
	nav.tick(1.0, Vector3(0.0, 0.0, 8.0))
	var from := Vector3(0.0, 0.0, -8.0)
	var wide: bool = nav.reachable(from, true)
	tactics.free()
	return wide == expect_wide


## Бегун за 50 шагов ломает дерево и не ломает металл и бетон.
func _cover_break() -> int:
	var wood_ok := _one_cover(&"wood", true)
	var metal_ok := _one_cover(&"metal", false)
	var conc_ok := _one_cover(&"concrete", false)
	print(
		"G7_NAV_RULES wood_break=%s metal_hold=%s concrete_hold=%s"
		% [str(wood_ok), str(metal_ok), str(conc_ok)]
	)
	if not wood_ok or not metal_ok or not conc_ok:
		push_error("ломка дерева/металла")
		return 1
	return 0


## Стена из блоков с одним укрытием посередине: после шагов hp падает только если should_break.
func _one_cover(mat: StringName, should_break: bool) -> bool:
	var world := Node3D.new()
	root.add_child(world)
	var tactics := Node.new()
	tactics.set_script(TacticsScript)
	world.add_child(tactics)
	tactics.set_process(false)
	tactics.call(&"bind", { "radius": 10, "span": 10, "mask": { }, "cores": { } })
	for x: int in range(-10, 11):
		if x == 0:
			continue
		tactics.call(&"block_at", Vector3(float(x) * Config.GRID_STEP, 0.0, 0.0))
	var player := Node3D.new()
	world.add_child(player)
	player.global_position = Vector3(0.0, 0.0, 14.0)
	tactics.call(&"set_player", player)
	var cover := StaticBody3D.new()
	cover.set_script(CoverScript)
	cover.set(&"material_id", mat)
	var hp0 := Config.WOOD_HP if mat == &"wood" else Config.METAL_HP
	if mat == &"concrete":
		hp0 = int(Catalog.cover_hp(&"concrete"))
	cover.set(&"hp", hp0)
	cover.set(&"_max_hp", hp0)
	world.add_child(cover)
	cover.global_position = Vector3(0.0, 0.9, 0.0)
	tactics.call(&"register_cover", cover)
	tactics.call(&"block_at", cover.global_position)
	var body := _dummy(world, Vector3(0.0, 0.0, -3.0), &"runner")
	tactics.call(&"register_body", body)
	var nav: Variant = tactics.call(&"nav_field")
	nav.tick(1.0, player.global_position)
	var reach0: bool = bool(nav.reachable(body.global_position, false))
	var dist0 := body.global_position.distance_to(cover.global_position)
	print(
		"G7_NAV_RULES cover mat=%s reach=%s dist=%.2f hp0=%d"
		% [String(mat), str(reach0), dist0, hp0]
	)
	for _i: int in 50:
		tactics.call(&"step")
		var posted: Variant = tactics.call(&"goal", body)
		if posted is Vector3:
			body.global_position = posted
	var hp := int(cover.get(&"hp"))
	var broken := hp < hp0
	var reach1: bool = bool(nav.reachable(Vector3(0.0, 0.0, -3.0), false))
	print(
		"G7_NAV_RULES cover mat=%s hp=%d broken=%s end_pos=%.2f,%.2f reach_start_cell=%s"
		% [String(mat), hp, str(broken), body.global_position.x, body.global_position.z, str(reach1)]
	)
	world.free()
	return broken == should_break


## Из 9 бегунов в обход стены уходит не больше floor(n * FLANK_SHARE).
func _flank() -> int:
	var tactics := _tactics()
	tactics.call(&"bind", { "radius": 12, "span": 12, "mask": { }, "cores": { } })
	var player := Node3D.new()
	root.add_child(player)
	player.global_position = Vector3(0.0, 0.0, 10.0)
	tactics.call(&"set_player", player)
	tactics.call(&"block_at", Vector3(0.0, 0.0, 2.0))
	tactics.call(&"block_at", Vector3(2.0, 0.0, 2.0))
	tactics.call(&"block_at", Vector3(-2.0, 0.0, 2.0))
	var n := 9
	var bodies: Array[Node3D] = []
	for i: int in n:
		var body := _dummy(root, Vector3(float(i - 4) * 1.5, 0.0, -8.0), &"runner")
		tactics.call(&"register_body", body)
		bodies.append(body)
	tactics.call(&"step")
	var pack: Dictionary = tactics.get("_flank")
	var flank := 0
	if pack is Dictionary:
		flank = pack.size()
	var cap := int(floor(float(n) * Config.FLANK_SHARE))
	player.free()
	tactics.free()
	print("G7_NAV_RULES flank=%d cap=%d" % [flank, cap])
	if flank > cap:
		push_error("фланг больше трети")
		return 1
	return 0


## После выстрела hunt_point бегуна без ПНВ ближе к месту выстрела, чем к текущей точке игрока.
func _night_hunt() -> int:
	var sense := NightSense.new()
	var night := Node.new()
	night.set_script(NightScript)
	root.add_child(night)
	night.set(&"test_on", true)
	night.call(&"begin")
	var body := _dummy(root, Vector3(6.0, 0.0, 0.0), &"runner")
	var player := Node3D.new()
	root.add_child(player)
	player.global_position = Vector3(0.0, 0.0, 12.0)
	night.call(&"hear_shot", Vector3(4.0, 0.0, 0.0))
	var hunt: Vector3 = sense.hunt_point(night, body, player)
	var to_player := hunt.distance_to(player.global_position)
	var to_shot := hunt.distance_to(Vector3(4.0, 0.0, 0.0))
	print("G7_NAV_RULES night hunt_to_player=%.1f to_shot=%.1f" % [to_player, to_shot])
	night.free()
	player.free()
	body.free()
	if Catalog.nvg(&"runner"):
		return 0
	if to_player < 2.0:
		push_error("ночной поиск взял текущую точку игрока")
		return 1
	if to_shot > 2.5:
		push_error("ночной поиск не к месту выстрела")
		return 1
	return 0


## Выстрел слышен на 40 м, взрыв на 18 м слышен, на 25 м нет; HEAR_BLAST равен 20.
func _hear() -> int:
	var night := Node.new()
	night.set_script(NightScript)
	root.add_child(night)
	night.set(&"test_on", true)
	night.call(&"begin")
	var body := _dummy(root, Vector3(0.0, 0.0, -40.0), &"runner")
	night.call(&"hear_shot", Vector3.ZERO)
	var far_shot := bool(night.call(&"searching", body))
	night.call(&"begin")
	night.set(&"test_on", true)
	body.global_position = Vector3(0.0, 0.0, -25.0)
	night.call(&"hear_blast", Vector3.ZERO)
	var far_blast := bool(night.call(&"searching", body))
	night.call(&"begin")
	night.set(&"test_on", true)
	body.global_position = Vector3(0.0, 0.0, -18.0)
	night.call(&"hear_blast", Vector3.ZERO)
	var near_blast := bool(night.call(&"searching", body))
	print(
		"G7_NAV_RULES hear_shot_40=%s blast_25=%s blast_18=%s"
		% [str(far_shot), str(far_blast), str(near_blast)]
	)
	night.free()
	body.free()
	if not far_shot or far_blast or not near_blast:
		push_error("слух выстрела/взрыва")
		return 1
	if absf(Config.HEAR_BLAST - 20.0) > 0.01:
		push_error("взрыв не 20 м")
		return 1
	return 0


## Ставит стену слоя LAYER_WINDOW поперёк оси Z.
func _boot_window() -> void:
	_window_host = Node3D.new()
	root.add_child(_window_host)
	var wall := StaticBody3D.new()
	wall.collision_layer = Config.LAYER_WINDOW
	wall.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.0, 2.0, 0.4)
	shape.shape = box
	wall.add_child(shape)
	_window_host.add_child(wall)
	wall.global_position = Vector3(0.0, 1.0, 0.0)


## Луч MASK_BODY окно ловит; MASK_SOLID и MASK_PLAYER_BULLET проходят.
func _window() -> int:
	var space := _window_host.get_world_3d().direct_space_state
	var walk := PhysicsRayQueryParameters3D.create(Vector3(0, 0.9, -2), Vector3(0, 0.9, 2))
	walk.collision_mask = Config.MASK_BODY
	var look := PhysicsRayQueryParameters3D.create(Vector3(0, 0.9, -2), Vector3(0, 0.9, 2))
	look.collision_mask = Config.MASK_SOLID
	var bullet := PhysicsRayQueryParameters3D.create(Vector3(0, 0.9, -2), Vector3(0, 0.9, 2))
	bullet.collision_mask = Config.MASK_PLAYER_BULLET
	var hit_walk := not space.intersect_ray(walk).is_empty()
	var hit_look := not space.intersect_ray(look).is_empty()
	var hit_bullet := not space.intersect_ray(bullet).is_empty()
	print("G7_NAV_RULES window walk=%s look=%s bullet=%s" % [str(hit_walk), str(hit_look), str(hit_bullet)])
	_window_host.free()
	if not hit_walk or hit_look or hit_bullet:
		push_error("окно ход/взгляд/пуля")
		return 1
	return 0


## cover_gone и tick увеличивают счётчик rebuilt карты пути.
func _rebuild_on_break() -> int:
	var tactics := _tactics()
	tactics.call(&"bind", { "radius": 10, "span": 10, "mask": { }, "cores": { } })
	var nav: Variant = tactics.call(&"nav_field")
	tactics.call(&"block_at", Vector3(0.0, 0.0, 0.0))
	nav.tick(1.0, Vector3(0.0, 0.0, 6.0))
	var before: int = int(nav.rebuilt)
	tactics.call(&"cover_gone", Vector3(0.0, 0.0, 0.0))
	nav.tick(1.0, Vector3(0.0, 0.0, 6.0))
	var after: int = int(nav.rebuilt)
	tactics.free()
	print("G7_NAV_RULES rebuild %d→%d" % [before, after])
	if after <= before:
		push_error("карта не обновилась после слома")
		return 1
	return 0


## Узел тактики без _process.
func _tactics() -> Node:
	var tactics := Node.new()
	tactics.set_script(TacticsScript)
	root.add_child(tactics)
	tactics.set_process(false)
	return tactics


## Пустое тело с hp и kind в группе enemies.
func _dummy(host: Node, at: Vector3, kind: StringName) -> Node3D:
	var body := Node3D.new()
	body.set_meta(&"hp", 10)
	body.set_meta(&"kind", kind)
	host.add_child(body)
	body.add_to_group(&"enemies")
	body.global_position = at
	return body
