## Цифры панелей боя каждый кадр, даже на паузе: ствол, патроны, жизнь, подсказки.
## Наследует hud_view.gd (сборка панелей). Паузу ловит shell.gd, этот слой ввод паузы не берёт.
## Док: docs/IMPLEMENTED.md › Оружие; docs/IMPLEMENTED.md › Навигация
extends "res://scripts/ui/hud/hud_view.gd"

## Подключает hud_banners.gd.
const HudBanners := preload("res://scripts/ui/hud/hud_banners.gd")
## Подключает hud_ammo.gd.
const HudAmmo := preload("res://scripts/ui/hud/hud_ammo.gd")
## Подключает hud_status.gd.
const HudStatus := preload("res://scripts/ui/hud/hud_status.gd")

## Верхние баннеры событий помещения.
var _banner_mod := HudBanners.new()
## Панель ствола, клетки обоймы, выбор патрона.
var _ammo_mod := HudAmmo.new()
## Батарея фонаря и полоса командира.
var _status_mod := HudStatus.new()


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
	# Паузу ловит оболочка меню, иначе действие pause (пауза) открывает два слоя.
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
	_banner_mod.show_event(self, text)


## Действие hints прячет или показывает подсказки и помнит это.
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
	_banner_mod.tick(self, delta)


## Согласует текст баннеров с помещением.
func _sync_banners() -> void:
	_banner_mod.sync(self)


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


## Полоски здоровья, брони, кувырка и гранат.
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
		var armor := 0
		if _player != null:
			armor = int(_player.get(&"armor"))
		var armor_cap := Config.PLAYER_ARMOR_MAX
		if _player != null and _player.has_method(&"max_armor"):
			armor_cap = maxi(1, int(_player.call(&"max_armor")))
		_armor_bar.ratio = clampf(float(armor) / float(armor_cap), 0.0, 1.0)
		_armor_bar.modulate = Color(1.0, 1.0, 1.0, 0.35) if armor <= 0 else Color.WHITE
		_armor_bar.queue_redraw()
	if _kit_label != null:
		if _loadout == null or not is_instance_valid(_loadout):
			_loadout = get_tree().get_first_node_in_group(&"loadout")
		var n := 0
		if _loadout != null:
			n = int(_loadout.get(&"kits"))
		_kit_label.text = "Аптечка %d/%d  %s" % [n, Config.KIT_CAP, Text.action_line(&"heal", "Лечиться")]
		_kit_label.add_theme_color_override(
			&"font_color",
			Color(0.55, 0.55, 0.58) if n <= 0 else Config.HUD_TEXT_COLOR,
		)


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
	var armor := 0
	var grenades := 0
	if player != null:
		hp = int(player.get(&"hp"))
		armor = int(player.get(&"armor"))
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
	var sign := "%s|%s|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%s|%s|%d|%d|%d|%s" % [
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
		armor,
		grenades,
		enemies,
		wave,
		kind,
		biome,
		_hint_state(),
		bat,
		next_in,
		_stim_sign(),
	]
	if sign == _signature:
		_show_boss_bar()
		return
	_signature = sign
	_paint_status(floor_n, room, kind, enemies, wave, biome, hp, scrap, siege, armor)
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
	armor: int = 0,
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
	var stim := ""
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board != null and board.has_method(&"stim_label"):
		stim = String(board.call(&"stim_label"))
	var armor_cap := Config.PLAYER_ARMOR_MAX
	if _player != null and _player.has_method(&"max_armor"):
		armor_cap = int(_player.call(&"max_armor"))
	if stim != "":
		_hp_label.text = "Здоровье: %d\n%s" % [hp, stim]
	else:
		_hp_label.text = "Здоровье: %d" % hp
	if _armor_label != null:
		_armor_label.text = "Броня: %d/%d" % [armor, armor_cap]
		_armor_label.modulate = Color(1.0, 1.0, 1.0, 0.35) if armor <= 0 else Color.WHITE
	var low := hp <= int(float(Config.PLAYER_MAX_HP) * 0.3)
	_hp_label.add_theme_color_override(
		&"font_color",
		Config.HUD_LOSS_COLOR if low else Config.HUD_TEXT_COLOR,
	)


## Подпись первитина, чтобы панели боя перерисовывали отход каждую секунду.
func _stim_sign() -> String:
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board == null or not board.has_method(&"stim_label"):
		return ""
	return String(board.call(&"stim_label"))


## Процент и полоска батареи фонаря только в ночном сценарии.
func _paint_battery(night: Node, bat: int) -> void:
	_status_mod.paint_battery(self, night, bat)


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
	_ammo_mod.paint_weapon(self, weapon, gun, mag, stock, ap, fire, shrap, scrap, active)


## Клетки обоймы: светлые — патроны, тёмные — пустые места. Их ровно столько, сколько влезает.
func _paint_mag(filled: int, cap: int, ink: Color) -> void:
	_ammo_mod.paint_mag(self, filled, cap, ink)


## Показывает полоску босса, если он на сцене.
func _show_boss_bar() -> void:
	_status_mod.show_boss_bar(self)


## Тело босса.
func _boss_node() -> Node:
	return _status_mod.boss_node(self)


## Клик по строке вида патрона.
func _pick_ammo(pool: StringName) -> void:
	_ammo_mod.pick_ammo(self, pool)


## Три кнопки видов патрона: обычные, бронебойные, огонь.
func _paint_picks(
	id: StringName,
	picked: StringName,
	stock: int,
	ap: int,
	fire: int,
	shrap: int,
) -> void:
	_ammo_mod.paint_picks(self, id, picked, stock, ap, fire, shrap)


## Подсказка, как выбрать вид и чем заряжает R.
func _ammo_hint(id: StringName, picked: StringName, ap: int, fire: int, shrap: int = 0) -> String:
	return _ammo_mod.ammo_hint(id, picked, ap, fire, shrap)


## Имя выбранного вида.
func _type_name(id: StringName, wheel: StringName, ap: int, fire: int) -> String:
	return _ammo_mod.type_name(id, wheel, ap, fire)


## Цвет выбранного вида.
func _type_ink(id: StringName, wheel: StringName, ap: int, fire: int) -> Color:
	return _ammo_mod.type_ink(id, wheel, ap, fire)


## Красит клетки обоймы по буквам.
func _paint_cells(markup: String) -> void:
	_ammo_mod.paint_cells(self, markup)
