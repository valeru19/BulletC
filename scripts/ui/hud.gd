## Интерфейс, который считается даже на паузе. Показывает ствол в руках, его патроны и второй ствол.
## Esc ставит дерево на паузу. Этот слой остаётся живым, чтобы поймать повторный Esc.
## Док: docs/IMPLEMENTED.md › Оружие; docs/IMPLEMENTED.md › Навигация
extends "res://scripts/ui/hud_view.gd"


## Всплывающая прибавка патронов.
func popup_reserve(amount: int) -> void:
	if amount == 0:
		return
	var label := _make_label(Config.HUD_POPUP_FONT_SIZE)
	label.text = "+%d" % amount if amount > 0 else str(amount)
	label.custom_minimum_size = Vector2(Config.HUD_PANEL_WIDTH, 0.0)
	var color: Color = Config.HUD_GAIN_COLOR if amount > 0 else Config.HUD_LOSS_COLOR
	label.add_theme_color_override(&"font_color", color)
	label.position = Vector2(0.0, -float(_popups.size()) * Config.HUD_POPUP_STACK)
	_popup_host.add_child(label)
	_popups.append({ "label": label, "age": 0.0, "start_y": label.position.y })


## Прячет паузу и конец: конец рисует оболочка.
func show_end(_victory: bool) -> void:
	_pause_root.visible = false
	_end_root.visible = false


## Клики по панели ствола не должны стрелять.
func _unhandled_input(_event: InputEvent) -> void:
	# Паузу ловит оболочка меню, иначе Esc открывает два слоя.
	return


## Обновляет полоски, патроны, прицел и подсказки каждый кадр.
func _process(delta: float) -> void:
	if not get_tree().paused:
		_tick_popups(delta)
		_ease_vignette(delta)
		_ease_chroma(delta)
	_follow_cursor()
	if _cross != null and _cross.marker > 0.0:
		_cross.marker = maxf(0.0, _cross.marker - delta)
		if _cross.marker <= 0.0:
			_cross.marker_rank = 0
		_cross.queue_redraw()
	_ensure_nodes()
	if _rooms_lock < 0:
		var view := get_viewport().get_visible_rect().size
		if view != _view_size:
			_view_size = view
			apply_layout(view)
	_fit_side()
	_tick_banners(delta)
	_tick_live(delta)
	_refresh_text()
	_edge_arrows()


## Вспышка рамки при уроне игроку.
func pulse_damage() -> void:
	_hp_flash = 0.25
	if _vignette != null:
		var tint := _vignette.color
		tint.a = maxf(tint.a, Config.VIGNETTE_ALPHA)
		_vignette.color = tint


## Короткая хроматическая вспышка.
func flash_chroma() -> void:
	_chroma_left = 0.28


## Гасит красную виньетку после удара.
func _ease_vignette(delta: float) -> void:
	if _vignette == null:
		return
	var ratio := 1.0
	var player: Node = _player if _player != null and is_instance_valid(_player) else null
	if player != null and player.has_method(&"max_hp"):
		var cap := int(player.call(&"max_hp"))
		if cap > 0:
			ratio = clampf(float(player.get(&"hp")) / float(cap), 0.0, 1.0)
	var floor_alpha := (1.0 - ratio) * 0.7
	var tint := _vignette.color
	tint.a = move_toward(tint.a, floor_alpha, delta)
	_vignette.color = tint


## Гасит хроматическую вспышку.
func _ease_chroma(delta: float) -> void:
	if _chroma_mat == null:
		return
	if _chroma_left > 0.0:
		_chroma_left = maxf(0.0, _chroma_left - delta)
	_chroma_mat.set_shader_parameter(&"amount", _chroma_left / 0.28)


## Баннер события помещения.
func show_event(text: String) -> void:
	if text == "":
		_banners.clear()
		_sync_banners()
		return
	if not _banners.is_empty() and String(_banners.back()["text"]) == text:
		return
	if _banners.size() >= 2:
		_banners.pop_front()
	_banners.append({ "text": text, "age": 0.0 })
	_sync_banners()


## Клавиша H прячет или показывает подсказки и помнит это.
func toggle_hints() -> void:
	_hint_mode = "off" if _hint_mode == "on" else "on"
	_persist_hints()
	_note_shell()
	_view_size = Vector2.ZERO
	_signature = ""


## Кнопка «Скрыть» на панели подсказок.
func hide_hints() -> void:
	_hint_mode = "off"
	_persist_hints()
	_note_shell()
	_view_size = Vector2.ZERO
	_signature = ""


## Перестраивает панели под размер окна и масштаб.
func preview(view: Vector2, user_scale: float, mode: String) -> void:
	_user_scale = user_scale
	_hint_mode = mode
	_rooms_lock = 0 if mode == "auto" else 9
	_view_size = view
	apply_layout(view)


## Поднимает и гасит всплывающие числа.
func _tick_popups(delta: float) -> void:
	var alive: Array[Dictionary] = []
	for entry: Dictionary in _popups:
		var label := entry["label"] as Label
		if label == null:
			continue
		var age: float = float(entry["age"]) + delta
		if age >= Config.HUD_POPUP_LIFETIME:
			label.queue_free()
			continue
		var ratio: float = age / Config.HUD_POPUP_LIFETIME
		label.position.y = float(entry["start_y"]) - Config.HUD_POPUP_RISE * ratio
		label.modulate.a = 1.0 - ratio
		entry["age"] = age
		alive.append(entry)
	_popups = alive


## Маркер попадания на прицеле.
func mark_hit(kind: StringName) -> void:
	if _cross == null:
		return
	var rank := 1
	if kind == &"ap":
		rank = 2
	elif kind == &"kill":
		rank = 3
	if _cross.marker > 0.0 and rank < _cross.marker_rank:
		return
	_cross.marker = 0.12
	_cross.marker_rank = rank
	if kind == &"kill":
		_cross.marker_color = Color(1.0, 0.25, 0.22)
	elif kind == &"ap":
		_cross.marker_color = Color(1.0, 0.82, 0.25)
	else:
		_cross.marker_color = Color.WHITE
	_cross.queue_redraw()


## Ведёт прицел за курсором.
func _follow_cursor() -> void:
	var mouse := get_viewport().get_mouse_position()
	if _ring != null:
		_ring.position = mouse - Vector2(22, 22)
	if _cross != null:
		_cross.position = mouse - _cross.size * 0.5


## Кнопка «Заново» на старом конце. Сейчас конец рисует оболочка.
func _on_restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


## Ищет ствол, игрока, волны и операцию один раз, не каждый кадр.
func _ensure_nodes() -> void:
	if _weapon == null or not is_instance_valid(_weapon):
		_weapon = get_tree().get_first_node_in_group(&"weapon")
		_signature = ""
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player")
		_signature = ""
	if _waves == null or not is_instance_valid(_waves):
		_waves = get_tree().get_first_node_in_group(&"waves")
		_signature = ""
	if _flow == null or not is_instance_valid(_flow):
		_flow = get_tree().get_first_node_in_group(&"flow")
		_signature = ""
	if _bus == null or not is_instance_valid(_bus):
		_bus = get_tree().get_first_node_in_group(&"bus")
		if _bus != null and not _bus.is_connected(&"reserve_changed", _on_reserve):
			_bus.connect(&"reserve_changed", _on_reserve)


## Запас патронов изменился, панель грязная.
func _on_reserve(_delta: int, _after: int, _reason: StringName) -> void:
	_signature = ""


## Доигрывает верхние баннеры.
func _tick_banners(delta: float) -> void:
	if _banners.is_empty():
		return
	var keep: Array[Dictionary] = []
	var changed := false
	for index: int in _banners.size():
		var row := _banners[index]
		var age := float(row["age"]) + delta
		row["age"] = age
		var alpha := 1.0
		if age < Config.UI_BANNER_IN:
			alpha = age / Config.UI_BANNER_IN
		elif age > Config.UI_BANNER_HOLD:
			alpha = 1.0 - (age - Config.UI_BANNER_HOLD) / Config.UI_BANNER_IN
		if alpha <= 0.0 and age > Config.UI_BANNER_HOLD:
			changed = true
			continue
		if index < _banner_nodes.size() and is_instance_valid(_banner_nodes[index]):
			_banner_nodes[index].modulate.a = clampf(alpha, 0.0, 1.0)
		keep.append(row)
	_banners = keep
	if changed:
		_sync_banners()


## Согласует текст баннеров с помещением.
func _sync_banners() -> void:
	for label: Label in _banner_nodes:
		if is_instance_valid(label):
			label.queue_free()
	_banner_nodes.clear()
	_banner_host.visible = not _banners.is_empty()
	for row: Dictionary in _banners:
		var label := _make_label(_font_px)
		label.text = String(row["text"])
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_banner_box.add_child(label)
		_banner_nodes.append(label)


## Живые числа: патроны, жизнь, босс.
func _tick_live(delta: float) -> void:
	_pulse += delta
	_hp_flash = maxf(0.0, _hp_flash - delta)
	var weapon: Node = _weapon if _weapon != null and is_instance_valid(_weapon) else null
	if weapon != null and _bar != null:
		var reloading: bool = weapon.call(&"is_reloading") == true
		_bar.visible = reloading
		_bar.value = float(weapon.call(&"reload_ratio"))
		if _bar_fill != null:
			var hot := float(weapon.get(&"reload_danger")) >= 0.9
			var next := Config.UI_AMBER if hot else Config.UI_NEON
			if _bar_fill.bg_color != next:
				_bar_fill.bg_color = next
		if _ring != null:
			_ring.ratio = float(weapon.call(&"hold_ratio"))
			_ring.queue_redraw()
		if _cross != null:
			_cross.spread = float(weapon.call(&"spread_ratio"))
			_cross.drawing = weapon.call(&"drawing") == true
			_cross.queue_redraw()
		_fade_weapon(weapon, delta)
	_tick_vitals()


## Полоски здоровья, пластин, кувырка и гранат.
func _tick_vitals() -> void:
	if _player == null or not is_instance_valid(_player) or _hp_bar == null:
		return
	if _player.has_method(&"dodge_ratio") and _dodge != null:
		var stamina := clampf(float(_player.call(&"dodge_ratio")), 0.0, 1.0)
		_dodge.value = stamina
		if _dodge_fill != null:
			_dodge_fill.bg_color = Config.UI_NEON if stamina >= 0.999 else Config.UI_AMBER
	if _player.has_method(&"melee_ratio") and _melee_bar != null:
		_melee_bar.value = float(_player.call(&"melee_ratio"))
	if _player.has_method(&"max_hp"):
		var cap := maxi(1, int(_player.call(&"max_hp")))
		_hp_bar.ratio = clampf(float(_player.get(&"hp")) / float(cap), 0.0, 1.0)
		_hp_bar.low = _hp_bar.ratio <= 0.3
		_hp_bar.flash = _hp_flash
		_hp_bar.blink = 0.5 + 0.5 * sin(_pulse * 8.0)
		_hp_bar.queue_redraw()
	if _armor_bar != null:
		if _loadout == null or not is_instance_valid(_loadout):
			_loadout = get_tree().get_first_node_in_group(&"loadout")
		var plates := 0
		if _loadout != null:
			plates = int(_loadout.get(&"plates"))
		_armor_bar.filled = plates
		_armor_bar.slots = Config.PLATE_CAP
		_armor_bar.queue_redraw()


## Притухает панель ствола, если курсор на ней.
func _fade_weapon(weapon: Node, delta: float) -> void:
	if _weapon_panel == null:
		return
	var rect := _weapon_panel.get_global_rect()
	var near := _near_rect(get_viewport().get_mouse_position(), rect)
	var camera := get_viewport().get_camera_3d()
	if camera != null and _player is Node3D and is_instance_valid(_player):
		var screen := camera.unproject_position((_player as Node3D).global_position)
		near = near or _near_rect(screen, rect)
	var target := Config.UI_PANEL_FADE if near else _panel_alpha
	_fade = move_toward(_fade, target, delta * 3.0)
	var dry := false
	var low := false
	if weapon.has_method(&"slot_rounds"):
		var pack: Vector2i = weapon.call(&"slot_rounds", int(weapon.get(&"active_slot")))
		dry = pack.x == 0
		low = pack.y < 8
	var ink := Color.WHITE
	if dry or low:
		var wave := 0.72 + 0.28 * sin(_pulse * 5.0)
		ink = Color(1.0, wave if dry else 0.82, 0.72 if dry else 0.78, _fade)
	else:
		ink.a = _fade
	_weapon_panel.modulate = ink


## Курсор над этим прямоугольником.
func _near_rect(point: Vector2, rect: Rect2) -> bool:
	var closest := Vector2(
		clampf(point.x, rect.position.x, rect.end.x),
		clampf(point.y, rect.position.y, rect.end.y),
	)
	return point.distance_to(closest) <= Config.UI_FADE_RADIUS


## Переписывает подписи, если что-то изменилось.
func _refresh_text() -> void:
	var weapon: Node = _weapon if _weapon != null and is_instance_valid(_weapon) else null
	var player: Node = _player if _player != null and is_instance_valid(_player) else null
	var gun := &""
	var mag := 0
	var stock := 0
	var ap := 0
	var fire := 0
	var shrap := 0
	var scrap := 0
	var active := 0
	if weapon != null:
		gun = StringName(weapon.call(&"active_gun"))
		active = int(weapon.get(&"active_slot"))
		if weapon.has_method(&"slot_rounds"):
			var pack: Vector2i = weapon.call(&"slot_rounds", active)
			mag = pack.x
			stock = pack.y
		ap = int(weapon.call(&"special_stock", gun, &"ap"))
		fire = int(weapon.call(&"special_stock", gun, &"fire"))
		shrap = int(weapon.call(&"special_stock", gun, &"shrap"))
		scrap = int(weapon.get(&"scrap"))
	var hp := Config.PLAYER_MAX_HP
	var grenades := 0
	if player != null:
		hp = int(player.get(&"hp"))
		grenades = int(player.get(&"grenades"))
	var enemies := 0
	var wave := 0
	if _waves != null and is_instance_valid(_waves):
		enemies = int(_waves.call(&"remaining"))
		wave = int(_waves.get(&"wave"))
	var room := -1
	var floor_n := 1
	var kind := ""
	var biome := ""
	if _flow != null and is_instance_valid(_flow) and _flow.get(&"run_map") != null:
		room = int(_flow.get(&"node_id"))
		floor_n = int(_flow.get(&"floor_index")) + 1
		var node: Dictionary = _flow.call(&"current_node")
		kind = Text.room_kind(String(node.get("type", "")))
		biome = Text.biome_short(int(_flow.call(&"current_biome")))
		if int(_flow.get(&"state")) == int(_flow.State.ROOM) and room != _seen_room:
			_seen_room = room
			show_event(Biomes.mood(int(_flow.call(&"current_biome"))))
	var chosen := ""
	if weapon != null:
		chosen = String(weapon.get(&"wheel"))
	var bat := -1
	var night := get_tree().get_first_node_in_group(&"night")
	if night != null and bool(night.call(&"active")):
		bat = int(round(float(night.call(&"battery_ratio")) * 100.0))
	var siege := get_tree().get_first_node_in_group(&"siege")
	var next_in := -1
	if siege != null and bool(siege.call(&"active")):
		wave = int(siege.get(&"wave"))
		enemies = get_tree().get_nodes_in_group(&"enemies").size()
		next_in = int(siege.get(&"next_in"))
		room = int(siege.get(&"room"))
		kind = "Осада"
	var sign := "%s|%s|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%s|%s|%d|%d|%d" % [
		String(gun),
		chosen,
		mag,
		stock,
		ap,
		fire,
		shrap,
		scrap,
		active,
		hp,
		grenades,
		enemies,
		wave,
		kind,
		biome,
		_hint_state(),
		bat,
		next_in,
	]
	if sign == _signature:
		_show_boss_bar()
		return
	_signature = sign
	_paint_status(floor_n, room, kind, enemies, wave, biome, hp, scrap, siege)
	_paint_weapon(weapon, gun, mag, stock, ap, fire, shrap, scrap, active)
	_grenade_label.text = "Расходник. Граната: %d" % grenades
	_paint_battery(night, bat)
	_show_boss_bar()


## Левая панель: объект, тип помещения, сколько противника. В осаде — волна и следующая группа.
func _paint_status(
	floor_n: int,
	node_id: int,
	kind: String,
	enemies: int,
	wave: int,
	biome: String,
	hp: int,
	scrap: int = 0,
	siege: Node = null,
) -> void:
	var place := biome if biome != "" else "—"
	if siege != null and bool(siege.call(&"active")):
		var cap := int(siege.get(&"wave_max"))
		var wait := maxi(0, int(siege.get(&"next_in")))
		_status_label.text = (
			"Волна %d из %d\nСледующая группа: %s\nПротивник: %d\nСредства: %d\n%s"
		) % [
			wave,
			cap,
			Text.clock(wait),
			enemies,
			scrap,
			place,
		]
	else:
		var room := kind if kind != "" else "Помещение"
		_status_label.text = "Объект %d из 3\nПомещение %d\n%s\nПротивник: %d\nГруппа %d\n%s" % [
			floor_n,
			maxi(node_id, 0) + 1,
			room,
			enemies,
			wave,
			place,
		]
	_hp_label.text = "Здоровье: %d" % hp
	var low := hp <= int(float(Config.PLAYER_MAX_HP) * 0.3)
	_hp_label.add_theme_color_override(
		&"font_color",
		Config.HUD_LOSS_COLOR if low else Config.HUD_TEXT_COLOR,
	)


## Процент и полоска батареи фонаря только в ночном сценарии.
func _paint_battery(night: Node, bat: int) -> void:
	var on := night != null and bool(night.call(&"active"))
	if _battery_label != null:
		_battery_label.visible = on
		if on:
			_battery_label.text = "Батарея %d%%" % bat
	if _battery_bar != null:
		_battery_bar.visible = on
		if on:
			_battery_bar.value = clampf(float(bat) / 100.0, 0.0, 1.0)


## Панель ствола: имя, обойма, запас, вид патрона, Средства.
func _paint_weapon(
	weapon: Node,
	gun: StringName,
	mag: int,
	stock: int,
	ap: int,
	fire: int,
	shrap: int,
	scrap: int,
	active: int,
) -> void:
	if weapon == null or _ammo == null:
		return
	_weapon_name.text = String(weapon.call(&"hud_name"))
	_gun_mark.kind = _class_of(gun)
	_gun_mark.empty = false
	_gun_mark.dry = mag == 0
	_gun_mark.active = true
	_gun_mark.queue_redraw()
	_ammo.text = "Патроны: %d/%d" % [mag, stock]
	var rejected: bool = weapon.call(&"reject_active") == true
	_ammo.add_theme_color_override(
		&"font_color",
		Config.HUD_LOSS_COLOR if rejected or mag == 0 else Config.HUD_TEXT_COLOR,
	)
	var picked := StringName(weapon.get(&"wheel"))
	var ink := _type_ink(gun, picked, ap, fire)
	_type_label.visible = false
	_special_label.visible = false
	_weapon_panel.add_theme_stylebox_override(&"panel", _flat(ink, 1.0))
	var cap := maxi(1, int(weapon.call(&"active_cap")))
	_paint_mag(mag, cap, ink)
	_paint_picks(gun, picked, stock, ap, fire, shrap)
	_wheel_label.visible = true
	_wheel_label.text = _ammo_hint(gun, picked, ap, fire, shrap)
	var rifle := gun == &"rifle"
	_mode_label.visible = rifle
	if rifle:
		var mode_key := Text.key_name(&"fire_mode")
		var mode := StringName(String(weapon.get(&"fire_mode")))
		_mode_label.text = "%s — %s" % [
			mode_key if mode_key != "" else "B",
			Text.rifle_mode_name(mode),
		]
	_scrap_label.text = "Средства: %d" % scrap
	_paint_slots(weapon, active)


## Клетки обоймы: светлые — патроны, тёмные — пустые места. Их ровно столько, сколько влезает.
func _paint_mag(filled: int, cap: int, ink: Color) -> void:
	var count := maxi(1, cap)
	var loaded := clampi(filled, 0, count)
	var width := _cells.size.x if _cells != null else 0.0
	if width < 24.0 and _weapon_panel != null:
		width = maxf(24.0, _weapon_panel.size.x - 28.0)
	var key := "%d/%d/%d/%s" % [loaded, count, int(width), ink.to_html()]
	if _cells == null or key == _cell_key:
		return
	_cell_key = key
	for child: Node in _cells.get_children():
		child.free()
	var gap := 3.0
	var min_w := 6.0
	var max_w := 14.0
	var cols := count
	var cell_w := max_w
	var rows := 1
	while rows < count:
		var span := width - gap * float(maxi(0, cols - 1))
		var w := span / float(maxi(1, cols))
		if w >= min_w or cols <= 1:
			cell_w = minf(max_w, maxf(min_w, w))
			break
		rows += 1
		cols = int(ceil(float(count) / float(rows)))
	_cells.columns = maxi(1, cols)
	var cell_h := maxf(8.0, float(_font_px) * 0.55)
	for index: int in count:
		var cell := ColorRect.new()
		cell.custom_minimum_size = Vector2(cell_w, cell_h)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.color = ink if index < loaded else Config.HUD_BAR_BG_COLOR
		_cells.add_child(cell)


## Показывает полоску босса, если он на сцене.
func _show_boss_bar() -> void:
	var alive := _boss_node()
	if _boss_label != null:
		_boss_label.visible = alive != null
	if _boss_bar != null:
		_boss_bar.visible = alive != null
	if alive == null:
		return
	var cap := maxi(1, int(alive.get(&"_max_hp")))
	_boss_bar.max_value = cap
	_boss_bar.value = int(alive.get(&"hp"))
	_boss_label.text = "%s   %d / %d   фаза %d" % [
		String(alive.get(&"title")),
		int(alive.get(&"hp")),
		cap,
		int(alive.get(&"phase")),
	]


## Тело босса.
func _boss_node() -> Node:
	if _boss != null and is_instance_valid(_boss) and int(_boss.get(&"hp")) > 0:
		return _boss
	_boss = null
	_boss_scan -= get_process_delta_time()
	if _boss_scan > 0.0:
		return null
	_boss_scan = 0.5
	for node: Node in get_tree().get_nodes_in_group(&"bosses"):
		if int(node.get(&"hp")) > 0:
			_boss = node
			return _boss
	return null


## Клик по строке вида патрона.
func _pick_ammo(pool: StringName) -> void:
	if _weapon != null and is_instance_valid(_weapon) and _weapon.has_method(&"select_wheel"):
		_weapon.call(&"select_wheel", pool)
	_signature = ""


## Три кнопки видов патрона: обычные, бронебойные, огонь.
func _paint_picks(
	id: StringName,
	picked: StringName,
	stock: int,
	ap: int,
	fire: int,
	shrap: int,
) -> void:
	var names: PackedStringArray = [
		"Обычные (FMJ)",
		"Бронебойные (AP)",
		"Зажигательные",
		"Шрапнельная граната",
	]
	var pools: Array[StringName] = [&"fmj", &"ap", &"fire", &"shrap"]
	var counts: Array[int] = [stock, ap, fire, shrap]
	if id == &"launcher":
		names[0] = "Фугасная граната (HE)"
	for index: int in _ammo_picks.size():
		var button := _ammo_picks[index]
		var pool := pools[index]
		var show := (
			(id == &"launcher" and (pool == &"fmj" or pool == &"shrap"))
			or (id != &"launcher" and pool != &"shrap")
		)
		button.visible = show
		if not show:
			continue
		var blocked := id == &"launcher" and pool == &"ap"
		var selected := pool == picked
		var mark := "▶ " if selected else "○ "
		if blocked:
			button.text = "%s%s  нет" % [mark, names[index]]
		else:
			button.text = "%s%s  %d" % [mark, names[index], counts[index]]
		button.add_theme_font_size_override(&"font_size", maxi(12, _font_px - 2))
		var ink := Color(0.62, 0.64, 0.68)
		if selected:
			ink = _type_ink(id, pool, 1, 1)
		button.add_theme_color_override(&"font_color", ink)
		button.add_theme_color_override(&"font_hover_color", ink)
		button.add_theme_color_override(&"font_pressed_color", ink)
		var plate := StyleBoxFlat.new()
		plate.bg_color = Color(ink.r, ink.g, ink.b, 0.28) if selected else Color(
			0.08,
			0.09,
			0.12,
			0.9,
		)
		plate.border_color = ink
		plate.set_border_width_all(2 if selected else 1)
		plate.set_corner_radius_all(4)
		plate.content_margin_left = 6.0
		plate.content_margin_right = 6.0
		plate.content_margin_top = 1.0
		plate.content_margin_bottom = 1.0
		button.add_theme_stylebox_override(&"normal", plate)
		button.add_theme_stylebox_override(&"hover", plate)
		button.add_theme_stylebox_override(&"pressed", plate)
		button.add_theme_stylebox_override(&"focus", plate)


## Подсказка, как выбрать вид и чем заряжает R.
func _ammo_hint(id: StringName, picked: StringName, ap: int, fire: int, shrap: int = 0) -> String:
	if id != &"launcher" and picked == &"ap" and ap <= 0:
		return "Бронебойных нет. Перезарядка возьмёт FMJ."
	if id != &"launcher" and picked == &"fire" and fire <= 0:
		return "Зажигательных нет. Перезарядка возьмёт FMJ."
	if id == &"launcher" and picked == &"shrap" and shrap <= 0:
		return "Шрапнельных гранат нет. Перезарядка возьмёт HE."
	if id == &"launcher" and picked == &"ap":
		return "У гранатомёта нет AP."
	if picked == &"ap":
		return "Бронебойные (AP)."
	if picked == &"fire":
		return "Зажигательные."
	if picked == &"shrap":
		return "Шрапнельная граната."
	if id == &"launcher":
		return "Фугасная граната (HE)."
	return "Обычные (FMJ)."


## Имя выбранного вида.
func _type_name(id: StringName, wheel: StringName, ap: int, fire: int) -> String:
	if id == &"launcher":
		if wheel == &"shrap":
			return "Шрапнельная граната"
		return "Фугасная граната (HE)"
	if wheel == &"fire" and fire > 0:
		return "Зажигательные"
	if wheel == &"ap" and ap > 0:
		return "Бронебойные (AP)"
	return "Обычные (FMJ)"


## Цвет выбранного вида.
func _type_ink(id: StringName, wheel: StringName, ap: int, fire: int) -> Color:
	if id == &"launcher":
		if wheel == &"shrap":
			return Color(0.85, 0.75, 0.35)
		return Color(0.45, 0.7, 1.0)
	if wheel == &"fire" and fire > 0:
		return Color(1.0, 0.5, 0.15)
	if wheel == &"ap" and ap > 0:
		return Color(0.95, 0.78, 0.28)
	return Color(0.9, 0.9, 0.92)


## Красит клетки обоймы по буквам.
func _paint_cells(markup: String) -> void:
	if _cells == null or markup == _cell_key:
		return
	_cell_key = markup
	for child in _cells.get_children():
		child.free()
	_cells.visible = markup != ""
	for index: int in markup.length():
		var mark := markup.substr(index, 1)
		var cell := ColorRect.new()
		cell.custom_minimum_size = Vector2(8, 14)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if mark == "a":
			cell.color = Config.AP_CELL_COLOR
		elif mark == "r":
			cell.color = Config.RAW_CELL_COLOR
		else:
			cell.color = Config.HUD_BAR_BG_COLOR
		_cells.add_child(cell)
