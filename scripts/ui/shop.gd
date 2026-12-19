## Три случайных предложения между волнами. Покупка отказана, только если не хватает патронов или уровень уже максимальный.
## Цена списывается из запаса винтовки. Увеличение магазина само его не наполняет.
## Док: docs/IMPLEMENTED.md › Прокачка; docs/BALANCE.md › Деньги и модель склада
extends CanvasLayer

const Config := preload("res://scripts/data/config.gd")
const Relics := preload("res://scripts/data/relics.gd")

var _offer_buttons: Array[Button] = []
var _offers: Array[StringName] = []
var _title: Label
var _sell_ammo: Button
var _sell_special: Button
var _sell_slots: Array[Button] = []


## Готовит лавку между пачками.
func _ready() -> void:
	add_to_group(&"shop")
	layer = Config.SHOP_CANVAS_LAYER
	visible = false
	_build_ui()


## Открывает лавку.
func open_shop() -> void:
	_roll_offers()
	visible = true


## Закрывает лавку.
func close_shop() -> void:
	visible = false


## Прячет лавку, если бой уже идёт.
func _process(_delta: float) -> void:
	if visible:
		_refresh()


## Собирает кнопки товаров и продажи.
func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -Config.SHOP_PANEL_WIDTH * 0.5
	panel.offset_right = Config.SHOP_PANEL_WIDTH * 0.5
	panel.offset_top = -Config.SHOP_PANEL_HEIGHT * 0.5
	panel.offset_bottom = Config.SHOP_PANEL_HEIGHT * 0.5
	var style := StyleBoxFlat.new()
	style.bg_color = Config.SHOP_PANEL_COLOR
	style.content_margin_left = Config.SHOP_PANEL_PADDING
	style.content_margin_right = Config.SHOP_PANEL_PADDING
	style.content_margin_top = Config.SHOP_PANEL_PADDING
	style.content_margin_bottom = Config.SHOP_PANEL_PADDING
	panel.add_theme_stylebox_override(&"panel", style)
	root.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", int(Config.SHOP_ROW_GAP))
	panel.add_child(box)

	_title = Label.new()
	_title.text = "Магазин"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override(&"font_size", Config.SHOP_TITLE_FONT_SIZE)
	_title.add_theme_color_override(&"font_color", Config.HUD_TEXT_COLOR)
	box.add_child(_title)

	for slot: int in Config.SHOP_OFFER_COUNT:
		var button := _make_button(box)
		_offer_buttons.append(button)
		button.pressed.connect(_buy_slot.bind(slot))

	_sell_ammo = _make_button(box)
	_sell_ammo.pressed.connect(_sell_ammo_pressed)
	_sell_special = _make_button(box)
	_sell_special.pressed.connect(_sell_special_pressed)
	for slot: int in 3:
		var sell := _make_button(box)
		_sell_slots.append(sell)
		sell.pressed.connect(_sell_slot_pressed.bind(slot))

	var next_button := _make_button(box)
	next_button.text = "Следующая волна"
	next_button.pressed.connect(_next_wave)


## Кнопка товара.
func _make_button(parent: Node) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(
		Config.SHOP_PANEL_WIDTH - Config.SHOP_PANEL_PADDING * 2.0,
		Config.SHOP_BUTTON_HEIGHT
	)
	parent.add_child(button)
	return button


## Случайные улучшения на эту лавку.
func _roll_offers() -> void:
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	var deck: Array[StringName] = [
		&"reload", &"cover", &"magazine", &"spread", &"pierce", &"ricochet", &"barrel", &"reload_move"
	]
	deck.shuffle()
	_offers.clear()
	for offer_id: StringName in deck:
		if weapon != null and bool(weapon.call("offer_closed", offer_id)):
			continue
		_offers.append(offer_id)
		if _offers.size() >= Config.SHOP_OFFER_COUNT:
			break


## Обновляет подписи и цены.
func _refresh() -> void:
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon == null:
		return
	var reserve: int = int(weapon.get("scrap"))
	_title.text = "Магазин · скрап %d" % reserve
	_sell_ammo.text = "Сдать %d патронов за 1 скрап" % Config.AMMO_PER_SCRAP
	_sell_ammo.disabled = int(weapon.call(&"sell_quote_ammo")) < 1
	_sell_special.text = "Сдать %d спецпатронов за 1 скрап" % Config.SPECIAL_PER_SCRAP
	_sell_special.disabled = int(weapon.call(&"sell_quote_special")) < 1
	for slot: int in _sell_slots.size():
		var worth := int(weapon.call(&"quote_slot", slot))
		var id := StringName(weapon.call(&"slot_gun", slot))
		var button := _sell_slots[slot]
		if id == &"" or worth <= 0:
			button.visible = false
			continue
		button.visible = true
		button.text = "Продать %s за %d скрап" % [Relics.gun_name(id), worth]
		button.disabled = false
	for slot: int in _offer_buttons.size():
		var button := _offer_buttons[slot]
		if slot >= _offers.size():
			button.visible = false
			continue
		button.visible = true
		var offer_id: StringName = _offers[slot]
		button.text = String(weapon.call("describe_offer", offer_id))
		button.disabled = bool(weapon.call("offer_closed", offer_id)) or reserve < _offer_cost(offer_id)


## Цена товара.
func _offer_cost(offer_id: StringName) -> int:
	match offer_id:
		&"reload":
			return Config.SHOP_RELOAD_COST
		&"cover":
			return Config.SHOP_COVER_COST
		&"magazine":
			return Config.SHOP_MAG_COST
		&"spread":
			return Config.SHOP_SPREAD_COST
		&"pierce":
			return Config.SHOP_PIERCE_COST
		&"ricochet":
			return Config.SHOP_RICOCHET_COST
		&"barrel":
			return Config.SHOP_BARREL_COST
		&"reload_move":
			return Config.SHOP_RELOAD_MOVE_COST
	return 0


## Покупает улучшение слота.
func _buy_slot(slot: int) -> void:
	if slot < 0 or slot >= _offers.size():
		return
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon != null:
		weapon.call("try_buy_offer", _offers[slot])


## Продаёт пачку обычных патронов.
func _sell_ammo_pressed() -> void:
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon != null:
		weapon.call(&"sell_bundle")


## Продаёт пачку спецпатронов.
func _sell_special_pressed() -> void:
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon != null:
		weapon.call(&"sell_special")


## Продаёт ствол слота. Последний продать нельзя.
func _sell_slot_pressed(slot: int) -> void:
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon != null:
		weapon.call(&"sell_slot", slot)


## Закрывает лавку и выпускает следующую пачку.
func _next_wave() -> void:
	var waves := get_tree().get_first_node_in_group(&"waves")
	if waves != null:
		waves.call("start_next_wave")
