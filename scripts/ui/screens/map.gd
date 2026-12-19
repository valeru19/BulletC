## Карта этажа слева направо и выбор стартового набора.
## Док: docs/IMPLEMENTED.md › Навигация
extends Control

const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const Layout := preload("res://scripts/world/layout.gd")
const Relics := preload("res://scripts/data/relics.gd")
const Biomes := preload("res://scripts/data/biomes.gd")

var _host: Node


## Рисует карту этажа или выбор набора, если забег ещё не начат.
func open(host: Node) -> void:
	_host = host
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var page := StringName(host.get(&"page"))
	if page == &"kit":
		_build_kit()
		return
	_build_map()


## Кнопки стартовых наборов.
func _build_kit() -> void:
	var view: Vector2 = _host.call(&"view_size")
	var user := float(_host.call(&"user_scale"))
	var section_px := UiTheme.font_px(view.y, user, "section")
	var cap_px := UiTheme.font_px(view.y, user, "caption")
	var height := UiTheme.button_h(view.y, user)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(minf(640, UiTheme.content_width(view, user)), 0)
	UiTheme.panel(panel)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	panel.add_child(box)
	box.add_child(UiTheme.label("Стартовый набор", section_px))
	box.add_child(UiTheme.label("Один ствол и один предмет. В правилах забега до выбора остаётся револьвер.", cap_px, UiTheme.MUTED))
	var board := get_tree().get_first_node_in_group(&"loadout")
	var kits: Array = []
	if board != null:
		kits = board.get(&"choices")
	if kits.is_empty():
		kits = Relics.KITS
	for index: int in kits.size():
		var kit: Dictionary = kits[index]
		var gun := Relics.gun_name(StringName(kit.get("weapon", &"revolver")))
		var relic := String(Relics.item(StringName(kit.get("relic", &""))).get("name", "предмет"))
		var button := UiTheme.button("%s — %s, %s" % [String(kit.get("name", "Набор")), gun, relic], "", "normal", height)
		if index == 0:
			button.set_meta(&"nav_focus", &"room")
		button.pressed.connect(_pick.bind(index))
		box.add_child(button)


## Выбирает набор. Обновление откладывается, чтобы не удалить кнопку внутри сигнала.
func _pick(index: int) -> void:
	_host.call(&"_pick_kit", index)


## Узлы комнат слева направо и линии между ними.
func _build_map() -> void:
	var view: Vector2 = _host.call(&"view_size")
	var user := float(_host.call(&"user_scale"))
	var section_px := UiTheme.font_px(view.y, user, "section")
	var cap_px := UiTheme.font_px(view.y, user, "caption")
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override(&"separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	var side := PanelContainer.new()
	side.custom_minimum_size = Vector2(minf(280, view.x * 0.28), 0)
	side.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	UiTheme.panel(side)
	row.add_child(side)
	var info := VBoxContainer.new()
	info.add_theme_constant_override(&"separation", 4)
	side.add_child(info)
	var flow := get_tree().get_first_node_in_group(&"flow")
	var title := "Этаж"
	var mood := ""
	var progress := "комната 0 из 0"
	if flow != null:
		title = str(flow.call(&"floor_title"))
		mood = Biomes.mood(int(flow.call(&"current_biome")))
		progress = _progress(flow)
	info.add_child(UiTheme.label(title, section_px))
	info.add_child(UiTheme.label(mood, cap_px, UiTheme.MUTED))
	info.add_child(UiTheme.label(progress, cap_px))
	info.add_child(UiTheme.label(_vitals(), cap_px))
	info.add_child(UiTheme.label("Бой, лавка, сундук, босс.", cap_px, UiTheme.DIM))
	if flow != null and int(flow.get(&"node_id")) >= 0:
		var back := UiTheme.button("Назад в комнату", "", "normal", UiTheme.button_h(view.y, user))
		back.pressed.connect(_back_room)
		info.add_child(back)
	var graph := Graph.new()
	graph.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	graph.size_flags_vertical = Control.SIZE_EXPAND_FILL
	graph.host = _host
	row.add_child(graph)
	graph.setup(flow, cap_px)


## Строка этажа и пройденных комнат.
func _progress(flow: Node) -> String:
	var pack := _nodes(flow)
	var here := int(flow.get(&"node_id"))
	var current := 0 if here < 0 else here + 1
	return "комната %d из %d" % [current, pack.size()]


## Здоровье и скрап на карте.
func _vitals() -> String:
	var player := get_tree().get_first_node_in_group(&"player")
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	var hp := 0 if player == null else int(player.get(&"hp"))
	var scrap := 0 if weapon == null else int(weapon.get(&"scrap"))
	var guns: PackedStringArray = []
	if weapon != null and weapon.has_method(&"slot_gun"):
		for slot: int in 3:
			var id := StringName(weapon.call(&"slot_gun", slot))
			if id != &"":
				guns.append(Relics.gun_name(id))
	var belt := "пусто" if guns.is_empty() else ", ".join(guns)
	return "HP %d, скрап %d\n%s" % [hp, scrap, belt]


## С карты обратно в зачищенную комнату.
func _back_room() -> void:
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow != null:
		flow.call(&"back_to_cleared")


## Комнаты текущего этажа.
static func _nodes(flow: Node) -> Array:
	var raw: Variant = flow.get(&"run_map")
	if typeof(raw) != TYPE_DICTIONARY:
		return []
	var run_map: Dictionary = raw
	var floors: Array = run_map.get("floors", [])
	var floor_index := int(flow.get(&"floor_index"))
	if floor_index < 0 or floor_index >= floors.size():
		return []
	var floor: Dictionary = floors[floor_index]
	return floor.get("nodes", [])


## Граф комнат этажа: слои слева направо и линии между ними.
class Graph extends Control:
	const UiTheme := preload("res://scripts/ui/ui_theme.gd")
	const Layout := preload("res://scripts/world/layout.gd")
	var host: Node
	var _flow: Node
	var _tip: Label
	var _buttons: Array[Button] = []

	## Собирает граф комнат.
	func setup(flow: Node, cap_px: int) -> void:
		_flow = flow
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tip = UiTheme.label("Наведите на комнату", cap_px, UiTheme.MUTED)
		_tip.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		_tip.offset_top = -36
		_tip.offset_bottom = -4
		add_child(_tip)
		if flow == null:
			return
		var nodes := _pack()
		if nodes.is_empty():
			_tip.text = "Карта появится после старта забега"
			var dummy := Button.new()
			dummy.text = "Ждать"
			dummy.set_meta(&"nav_focus", &"room")
			UiTheme.tag(dummy)
			add_child(dummy)
			return
		for index: int in nodes.size():
			var node: Dictionary = nodes[index]
			var button := Button.new()
			button.focus_mode = Control.FOCUS_ALL
			button.alignment = HORIZONTAL_ALIGNMENT_CENTER
			button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			button.set_meta(&"room_index", index)
			button.set_meta(&"room_layer", int(node.get("layer", 0)))
			UiTheme.tag(button)
			var hidden := bool(node.get("hidden", false)) and not bool(flow.call(&"seen", index))
			var title := "?" if hidden else Layout.room_title(StringName(node.get("type", &"combat")), false)
			button.text = title
			button.clip_text = true
			button.pressed.connect(_travel.bind(index))
			button.mouse_entered.connect(_hover.bind(index))
			button.focus_entered.connect(_hover.bind(index))
			if index == 0:
				button.set_meta(&"nav_focus", &"room")
			add_child(button)
			_buttons.append(button)
		_place()
		resized.connect(_place)

	## Вход в выбранную комнату.
	func _travel(index: int) -> void:
		if _flow == null or not bool(_flow.call(&"can_travel", index)):
			return
		_flow.call(&"travel", index)

	## Подпись комнаты под курсором.
	func _hover(index: int) -> void:
		if _flow == null:
			return
		var nodes := _pack()
		if index < 0 or index >= nodes.size():
			return
		var node: Dictionary = nodes[index]
		var hidden := bool(node.get("hidden", false)) and not bool(_flow.call(&"seen", index))
		var kind := StringName(node.get("type", &"combat"))
		_tip.text = _blurb(kind, hidden)

	## Раскладывает кнопки комнат по слоям.
	func _place() -> void:
		if _buttons.is_empty() or _flow == null:
			return
		var nodes := _pack()
		var layers: Dictionary = {}
		var order: Array[int] = []
		for index: int in nodes.size():
			var layer := int(nodes[index].get("layer", 0))
			if not layers.has(layer):
				layers[layer] = []
				order.append(layer)
			(layers[layer] as Array).append(index)
		order.sort()
		var cols := maxi(order.size(), 1)
		var rows := 1
		for layer: int in order:
			rows = maxi(rows, (layers[layer] as Array).size())
		var col_w := size.x / float(cols)
		var row_h := size.y / float(rows)
		var node_w := maxf(4.0, col_w - 12.0)
		var node_h := maxf(4.0, row_h - 10.0)
		for layer_index: int in order.size():
			var layer: int = order[layer_index]
			var members: Array = layers[layer]
			for row_index: int in members.size():
				var room: int = int(members[row_index])
				var button := _buttons[room]
				var w := minf(node_w, 160.0)
				var h := minf(node_h, 64.0)
				button.custom_minimum_size = Vector2(w, h)
				button.size = Vector2(w, h)
				var x := clampf(col_w * (float(layer_index) + 0.5) - w * 0.5, 0.0, maxf(0.0, size.x - w))
				var y := clampf(row_h * (float(row_index) + 0.5) - h * 0.5, 0.0, maxf(0.0, size.y - h))
				button.position = Vector2(x, y)
				_paint_room(button, room, nodes[room])
		_link(order, layers)

	## Красит кнопку: тип, скрытая, уже пройдена.
	func _paint_room(button: Button, index: int, node: Dictionary) -> void:
		var here := index == int(_flow.get(&"node_id"))
		var seen := bool(_flow.call(&"seen", index))
		var open := bool(_flow.call(&"can_travel", index)) or here
		var kind := "ghost"
		if here:
			kind = "primary"
		elif open:
			kind = "normal"
		UiTheme.paint_button(button, kind, false)
		button.modulate = Color(0.55, 0.58, 0.62) if seen and not here else Color.WHITE
		if not open and not here:
			button.modulate = Color(0.45, 0.48, 0.52)

	## Рисует линии между комнатами.
	func _link(order: Array[int], layers: Dictionary) -> void:
		for layer_index: int in order.size():
			var layer: int = order[layer_index]
			for room: int in layers[layer]:
				var button := _buttons[room]
				var next_layer := layer_index + 1
				if next_layer >= order.size():
					button.focus_neighbor_right = NodePath()
				else:
					var right: Array = layers[order[next_layer]]
					button.focus_neighbor_right = _buttons[int(right[0])].get_path()
				if layer_index == 0:
					button.focus_neighbor_left = NodePath()
				else:
					var left: Array = layers[order[layer_index - 1]]
					button.focus_neighbor_left = _buttons[int(left[0])].get_path()
				var members: Array = layers[layer]
				var row := members.find(room)
				if row > 0:
					button.focus_neighbor_top = _buttons[int(members[row - 1])].get_path()
				if row >= 0 and row + 1 < members.size():
					button.focus_neighbor_bottom = _buttons[int(members[row + 1])].get_path()

	## Слои графа слева направо.
	func _pack() -> Array:
		if _flow == null:
			return []
		var raw: Variant = _flow.get(&"run_map")
		if typeof(raw) != TYPE_DICTIONARY:
			return []
		var run_map: Dictionary = raw
		var floors: Array = run_map.get("floors", [])
		var floor_index := int(_flow.get(&"floor_index"))
		if floor_index < 0 or floor_index >= floors.size():
			return []
		var floor: Dictionary = floors[floor_index]
		return floor.get("nodes", [])


	## Текст подсказки комнаты.
	func _blurb(kind: StringName, hidden: bool) -> String:
		if hidden:
			return "Неизвестная комната. Тип откроется, когда дойдёте."
		match kind:
			&"combat":
				return "Бой. Волны, затем награда и двери."
			&"elite":
				return "Элита. Тяжелее обычного боя."
			&"shop":
				return "Лавка. Покупка и сдача за скрап."
			&"chest":
				return "Сундук. Награда без боя."
			&"altar":
				return "Алтарь. Один предмет."
			&"event":
				return "Событие. Выбор, в одной строке есть риск."
			&"rest":
				return "Привал. Лечение или улучшение."
			&"miniboss":
				return "Мини-босс и выбор предмета."
			&"boss":
				return "Босс этажа. Дальше — следующий этаж или победа."
			_:
				return "Комната"

	## Рисует линии графа или иконку комнаты.
	func _draw() -> void:
		if _flow == null or _buttons.is_empty():
			return
		var nodes := _pack()
		for index: int in nodes.size():
			var node: Dictionary = nodes[index]
			var nxt: Array = node.get("next", [])
			var from: Vector2 = _buttons[index].position + _buttons[index].size * 0.5
			for child: Variant in nxt:
				var target := int(child)
				if target < 0 or target >= _buttons.size():
					continue
				var to: Vector2 = _buttons[target].position + _buttons[target].size * 0.5
				draw_line(from, to, Color(UiTheme.CYAN.r, UiTheme.CYAN.g, UiTheme.CYAN.b, 0.85), 2.0)

	## Подсветка наведения.
	func _process(_delta: float) -> void:
		if _flow == null:
			return
		var pulse := 0.82 + 0.18 * sin(float(Time.get_ticks_msec()) / 280.0)
		for button: Button in _buttons:
			var index := int(button.get_meta(&"room_index"))
			var open := bool(_flow.call(&"can_travel", index))
			var here := index == int(_flow.get(&"node_id"))
			if open and not here:
				button.modulate.a = pulse


## Иконка типа комнаты на карте.
class Icon extends Control:
	const UiTheme := preload("res://scripts/ui/ui_theme.gd")
	var kind: String = "combat"

	## Готовит иконку комнаты.
	func _ready() -> void:
		custom_minimum_size = Vector2(18, 18)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	## Рисует линии графа или иконку комнаты.
	func _draw() -> void:
		match kind:
			"boss", "miniboss":
				draw_circle(Vector2(9, 9), 7, UiTheme.AMBER)
			"shop":
				draw_rect(Rect2(2, 4, 14, 10), UiTheme.CYAN)
			"chest":
				draw_rect(Rect2(3, 6, 12, 8), UiTheme.TEXT)
			"altar":
				draw_line(Vector2(9, 2), Vector2(9, 16), UiTheme.AMBER, 2)
			"event", "unknown":
				draw_arc(Vector2(9, 9), 7, 0, TAU, 12, UiTheme.MUTED, 2.0)
			"rest":
				draw_rect(Rect2(4, 4, 10, 10), UiTheme.TEXT)
			"elite":
				draw_colored_polygon(PackedVector2Array([Vector2(9, 1), Vector2(16, 16), Vector2(2, 16)]), UiTheme.AMBER)
			_:
				draw_circle(Vector2(9, 9), 5, UiTheme.CYAN)
