## Награды комнаты, ряды лавки и выдача покупки со скрапа.
## Ходит по группам weapon, player, loadout и flow через host, саму сцену не собирает.
## Док: docs/IMPLEMENTED.md › Прокачка; docs/BALANCE.md › Деньги
extends RefCounted

const Config := preload("res://scripts/data/config.gd")
const Layout := preload("res://scripts/world/layout.gd")
const Relics := preload("res://scripts/data/relics.gd")
const PedestalScript := preload("res://scripts/world/pedestal.gd")
const MerchantScript := preload("res://scripts/world/merchant.gd")

## Узел сцены. Через него группы и постановка тумбы.
var host: Node

## Игрок выбрал ряд. Продажа, ствол или бесплатная выдача.
func apply_offer(offer: Dictionary) -> bool:
	var offer_id := StringName(offer.get("id", &""))
	if offer_id == &"sell_ammo" or offer_id == &"sell_special" or offer_id == &"sell_gun":
		return _sell_offer(offer)
	if offer_id == &"gun" or offer_id == &"shotgun":
		return _buy_gun(offer)
	if not _can_give(offer):
		return false
	var price := int(offer.get("price", 0))
	var weapon := host.get_tree().get_first_node_in_group(&"weapon")
	if price > 0 and (weapon == null or not bool(weapon.call(&"spend_reserve", price))):
		return false
	var given := _give_offer(offer)
	if given:
		var rules := host.get_tree().get_first_node_in_group(&"flow")
		if rules != null:
			rules.call(&"mark_reward")
	return given

## Продажа патронов или ствола из ряда лавки.
func _sell_offer(offer: Dictionary) -> bool:
	var weapon := host.get_tree().get_first_node_in_group(&"weapon")
	if weapon == null:
		return false
	var offer_id := StringName(offer.get("id", &""))
	if offer_id == &"sell_ammo":
		return int(weapon.call(&"sell_bundle")) > 0
	if offer_id == &"sell_special":
		return int(weapon.call(&"sell_special")) > 0
	if offer_id == &"sell_gun":
		return int(weapon.call(&"sell_slot", int(offer.get("slot", -1)))) > 0
	return false

## Покупка ствола в свободный слот или вопрос замены.
func _buy_gun(offer: Dictionary) -> bool:
	if not _can_give(offer):
		return false
	var weapon := host.get_tree().get_first_node_in_group(&"weapon")
	if weapon == null:
		return false
	var offer_id := StringName(offer.get("id", &""))
	var gun := &"shotgun" if offer_id == &"shotgun" else StringName(offer.get("gun", &""))
	var letters := ""
	var stock := -1
	if gun == &"shotgun":
		var loaded := mini(Config.SHOTGUN_START_TUBE, Config.SHOTGUN_RESERVE)
		letters = "a".repeat(loaded)
		stock = Config.SHOTGUN_RESERVE - loaded
	else:
		letters = String(weapon.call(&"partial_rounds", gun))
		stock = int(weapon.call(&"partial_stock", gun))
	var answer := String(weapon.call(&"try_take_gun", gun, letters, stock, 0, 0, int(offer.get("price", 0))))
	if answer != "taken":
		return false
	var rules := host.get_tree().get_first_node_in_group(&"flow")
	if rules != null:
		rules.call(&"mark_reward")
	return true

## Этот ряд сейчас можно выдать: есть кому, и мутатор не закрыл.
func _can_give(offer: Dictionary) -> bool:
	var offer_id := StringName(offer.get("id", &""))
	var weapon := host.get_tree().get_first_node_in_group(&"weapon")
	var player := host.get_tree().get_first_node_in_group(&"player")
	if offer_id == &"noop":
		return false
	if offer_id == &"ammo" or offer_id == &"shell":
		return weapon != null
	if offer_id == &"heal" or offer_id == &"event_risk":
		return player != null
	var rules := host.get_tree().get_first_node_in_group(&"flow")
	var one_gun := rules != null and bool(rules.call(&"has_mutator", &"one_gun"))
	if offer_id == &"shotgun":
		return weapon != null and not one_gun and not bool(weapon.get("has_shotgun"))
	if offer_id == &"relic" or offer_id == &"altar_curse" or offer_id == &"gadget":
		return host.get_tree().get_first_node_in_group(&"loadout") != null
	if offer_id == &"altar_hp":
		return player != null and int(player.get("hp")) > int(offer.get("amount", 0))
	if offer_id == &"altar_swap":
		return weapon != null and bool(weapon.call(&"has_second"))
	if offer_id == &"gun":
		return weapon != null and not one_gun
	return weapon != null and not bool(weapon.call(&"offer_closed", offer_id))

## Кладёт патроны, лечение, реликвию, гаджет или улучшение.
func _give_offer(offer: Dictionary) -> bool:
	var offer_id := StringName(offer.get("id", &""))
	var amount := int(offer.get("amount", 0))
	var weapon := host.get_tree().get_first_node_in_group(&"weapon")
	var player := host.get_tree().get_first_node_in_group(&"player")
	if offer_id == &"ammo":
		if weapon == null:
			return false
		weapon.call(&"add_reserve", amount)
		return true
	if offer_id == &"shell":
		if weapon == null:
			return false
		weapon.call(&"add_shells", amount)
		return true
	if offer_id == &"heal":
		if player == null:
			return false
		player.call(&"heal", amount)
		return true
	if offer_id == &"event_risk":
		if player == null or weapon == null:
			return false
		player.set(&"hp", maxi(1, int(player.get(&"hp")) - Config.EVENT_RISK_HURT))
		weapon.call(&"add_reserve", amount)
		return true
	if offer_id == &"shotgun":
		if weapon == null:
			return false
		weapon.call(&"equip_shotgun")
		return true
	var board := host.get_tree().get_first_node_in_group(&"loadout")
	if offer_id == &"relic" or offer_id == &"altar_curse":
		return board != null and bool(board.call(&"add_relic", StringName(offer.get("relic", &""))))
	if offer_id == &"altar_hp":
		if player == null or board == null:
			return false
		player.set("hp", maxi(1, int(player.get("hp")) - amount))
		return bool(board.call(&"add_relic", StringName(offer.get("relic", &""))))
	if offer_id == &"altar_swap":
		return weapon != null and bool(weapon.call(&"swap_second", StringName(offer.get("gun", &""))))
	if offer_id == &"gun":
		if weapon == null:
			return false
		weapon.call(&"equip_slot", StringName(offer.get("gun", &"")))
		return true
	if offer_id == &"gadget":
		if board == null:
			return false
		board.call(&"set_gadget", StringName(offer.get("gadget", &"")))
		return true
	if weapon == null:
		return false
	return bool(weapon.call(&"grant_offer", offer_id))

## Три ряда события: патроны, лечение или риск.
func _event_rows(flow: Node) -> Array:
	var ammo := Config.REWARD_AMMO
	var heal := int(Config.PLAYER_MAX_HP * 0.25)
	var risky := ammo * 2
	var second := {
		"id": &"heal",
		"amount": heal,
		"price": 0,
		"text": "Чужая аптечка. +%d здоровья." % heal,
	}
	if bool(flow.call(&"has_mutator", &"no_heal")):
		second = {
			"id": &"ammo",
			"amount": ammo,
			"price": 0,
			"text": "Ещё патроны, %d. Лечиться здесь нельзя." % ammo,
		}
	return [
		{
			"id": &"ammo",
			"amount": ammo,
			"price": 0,
			"text": "Ящик. Патроны лежат открыто, %d." % ammo,
		},
		second,
		{
			"id": &"event_risk",
			"amount": risky,
			"price": 0,
			"text": "Сигнал. +%d патронов и удар на %d. Ниже 1 здоровья не упадёте." % [risky, Config.EVENT_RISK_HURT],
		},
	]

## Ставит тумбу, торговца или ничего, смотря какой это тип комнаты.
func _furnish(flow: Node, node: Dictionary) -> void:
	host._free_group(&"goods")
	var room_type := StringName(node.get("type", &""))
	var spot := _reward_spot()
	var loot: RandomNumberGenerator = flow.get("streams").get("loot")
	var rich := (
		room_type == Layout.ROOM_ELITE
		or room_type == Layout.ROOM_MINIBOSS
		or room_type == Layout.ROOM_BOSS
	)
	if room_type == Layout.ROOM_EVENT:
		if not bool(flow.call(&"reward_taken")):
			_place_pedestal("Событие", _event_rows(flow), spot)
		return
	if room_type == Layout.ROOM_SHOP:
		_place_merchant(flow, spot, loot)
		return
	if room_type == Layout.ROOM_REST:
		if not bool(flow.call(&"reward_taken")):
			_place_pedestal("Привал", _rest_rows(loot), spot)
		return
	if room_type == Layout.ROOM_ALTAR:
		if bool(flow.call(&"reward_taken")):
			return
		var board := host.get_tree().get_first_node_in_group(&"loadout")
		var weapon := host.get_tree().get_first_node_in_group(&"weapon")
		var rows: Array = []
		if board != null:
			var second := weapon != null and bool(weapon.call(&"has_second"))
			rows = board.call(&"altar_rows", loot, second)
		_place_pedestal("Алтарь", rows, spot)
		return
	if bool(flow.call(&"reward_taken")):
		return
	if Layout.fights(room_type) or room_type == Layout.ROOM_CHEST:
		var item_choice := room_type == Layout.ROOM_BOSS or room_type == Layout.ROOM_MINIBOSS
		_place_pedestal("Награда", _reward_rows(loot, rich, item_choice), spot)

## Ставит тумбу с этими рядами.
func _place_pedestal(title: String, rows: Array, spot: Vector3) -> void:
	if rows.is_empty():
		return
	var pedestal := Node3D.new()
	pedestal.set_script(PedestalScript)
	pedestal.set(&"offer_title", title)
	pedestal.set(&"rows", rows)
	pedestal.position = spot
	host.add_child(pedestal)

## Ставит торговца. На этаже, где его нет, ряды пустые.
func _place_merchant(flow: Node, spot: Vector3, loot: RandomNumberGenerator) -> void:
	var merchant := Node3D.new()
	merchant.set_script(MerchantScript)
	var open := bool(flow.call(&"merchant_here"))
	merchant.set(&"open", open)
	if open:
		merchant.set(&"rows", _merchant_rows(loot))
	merchant.position = spot + Vector3(2.2, 0.0, 0.0)
	host.add_child(merchant)

## Точка награды на сетке комнаты.
func _reward_spot() -> Vector3:
	var cell: Dictionary = host._layout.get("reward", {"x": 0, "z": 0})
	return Vector3(float(cell.get("x", 0)) * Config.GRID_STEP, 0.0, float(cell.get("z", 0)) * Config.GRID_STEP)

## Ряды после боя или сундука: патроны, лечение и ещё один выбор.
func _reward_rows(loot: RandomNumberGenerator, rich: bool, item_choice: bool = false) -> Array:
	var scale := Config.ELITE_REWARD_MULT if rich else 1
	var rows: Array = [
		{"id": &"ammo", "amount": Config.REWARD_AMMO * scale, "price": 0, "text": "Патроны винтовки +%d" % (Config.REWARD_AMMO * scale)},
		{"id": &"heal", "amount": Config.REWARD_HEAL * scale, "price": 0, "text": "Лечение +%d" % (Config.REWARD_HEAL * scale)},
	]
	var upgrade := _open_upgrade(loot)
	if upgrade != &"":
		rows.append({"id": upgrade, "amount": 0, "price": 0, "text": _upgrade_name(upgrade)})
	else:
		rows.append({"id": &"shell", "amount": Config.REWARD_SHELLS * scale, "price": 0, "text": "Патроны дробовика +%d" % (Config.REWARD_SHELLS * scale)})
	var board := host.get_tree().get_first_node_in_group(&"loadout")
	if board == null:
		return rows
	if item_choice:
		var relic_row: Dictionary = board.call(&"offer_relic", loot, false)
		if not relic_row.is_empty():
			rows[rows.size() - 1] = relic_row
		return rows
	var roll := loot.randf()
	if roll < 0.5:
		var relic_row: Dictionary = board.call(&"offer_relic", loot, false)
		if not relic_row.is_empty():
			rows[rows.size() - 1] = relic_row
	elif roll < 0.75:
		rows[rows.size() - 1] = _gadget_row(loot)
	else:
		var gun_row := _gun_row(loot)
		if not gun_row.is_empty():
			rows[rows.size() - 1] = gun_row
	return rows

## Ряд со стволом, которого ещё нет на поясе.
func _gun_row(loot: RandomNumberGenerator) -> Dictionary:
	var weapon := host.get_tree().get_first_node_in_group(&"weapon")
	var held: Array[StringName] = []
	if weapon != null:
		held.append(StringName(String(weapon.get("slot_a"))))
		held.append(StringName(String(weapon.get("slot_b"))))
		held.append(StringName(String(weapon.get("slot_c"))))
	var pool: Array[StringName] = []
	for id: StringName in [&"smg", &"revolver", &"machine_gun", &"shotgun", &"rifle", &"launcher"]:
		if not held.has(id):
			pool.append(id)
	if pool.is_empty():
		return {}
	var pick: StringName = pool[loot.randi() % pool.size()]
	return {
		"id": &"gun",
		"gun": pick,
		"amount": 0,
		"price": 0,
		"text": "Ствол: %s. Встаёт в свой слот, прежний в этом слоте пропадает." % Relics.gun_name(pick),
	}

## Ряд с гаджетом в единственный слот.
func _gadget_row(loot: RandomNumberGenerator) -> Dictionary:
	var ids: Array[StringName] = [&"grenade", &"mine", &"turret", &"medkit"]
	var names := {&"grenade": "Граната", &"mine": "Мина", &"turret": "Турель", &"medkit": "Аптечка"}
	var pick: StringName = ids[loot.randi() % ids.size()]
	return {
		"id": &"gadget",
		"gadget": pick,
		"amount": 0,
		"price": 0,
		"text": "Гаджет: %s. Один слот, подбор меняет его. Q в бою." % String(names[pick]),
	}

## Привал: лечение и одно улучшение. Проклятие и мутатор лечение закрывают.
func _rest_rows(loot: RandomNumberGenerator) -> Array:
	var heal := int(Config.PLAYER_MAX_HP * Config.REST_HEAL_FRACTION)
	var board := host.get_tree().get_first_node_in_group(&"loadout")
	var heal_text := "Полечиться +%d" % heal
	var heal_id: StringName = &"heal"
	var rules := host.get_tree().get_first_node_in_group(&"flow")
	if rules != null and bool(rules.call(&"has_mutator", &"no_heal")):
		heal_text = "Мутатор: лечение закрыто"
		heal_id = &"noop"
		heal = 0
	elif board != null and bool(board.call(&"blocks_rest")):
		heal_text = "Проклятие: привал не лечит"
		heal_id = &"noop"
		heal = 0
	var rows: Array = [
		{"id": heal_id, "amount": heal, "price": 0, "text": heal_text},
	]
	var upgrade := _open_upgrade(loot)
	if upgrade != &"":
		rows.append({"id": upgrade, "amount": 0, "price": 0, "text": "Улучшить: %s" % _upgrade_name(upgrade)})
	return rows

## Ряды торговца за скрап.
func _merchant_rows(loot: RandomNumberGenerator) -> Array:
	var ammo_cost := _priced(Config.MERCHANT_AMMO_COST)
	var heal_cost := _priced(Config.MERCHANT_HEAL_COST)
	var shell_cost := _priced(Config.MERCHANT_SHELL_COST)
	var rules := host.get_tree().get_first_node_in_group(&"flow")
	var sealed := rules != null and bool(rules.call(&"has_mutator", &"no_heal"))
	var rows: Array = [
		{"id": &"ammo", "amount": Config.MERCHANT_PACK_AMMO, "price": ammo_cost, "text": "Патроны +%d — %d" % [Config.MERCHANT_PACK_AMMO, ammo_cost]},
		{"id": &"heal" if not sealed else &"noop", "amount": Config.MERCHANT_PACK_HEAL if not sealed else 0, "price": heal_cost if not sealed else 0, "text": "Лечение закрыто мутатором" if sealed else "Лечение +%d — %d" % [Config.MERCHANT_PACK_HEAL, heal_cost]},
		{"id": &"shell", "amount": Config.MERCHANT_PACK_SHELLS, "price": shell_cost, "text": "Дробь +%d — %d" % [Config.MERCHANT_PACK_SHELLS, shell_cost]},
	]
	var weapon := host.get_tree().get_first_node_in_group(&"weapon")
	var one_gun := rules != null and bool(rules.call(&"has_mutator", &"one_gun"))
	if weapon != null and not one_gun and not bool(weapon.get("has_shotgun")):
		var gun_cost := _priced(Config.MERCHANT_SHOTGUN_COST)
		rows.append({"id": &"shotgun", "amount": 0, "price": gun_cost, "text": "Дробовик — %d" % gun_cost})
	var upgrade := _open_upgrade(loot)
	if upgrade != &"" and rows.size() < 5:
		var weapon_node := host.get_tree().get_first_node_in_group(&"weapon")
		var label := String(weapon_node.call(&"describe_offer", upgrade)) if weapon_node != null else _upgrade_name(upgrade)
		rows.append({"id": upgrade, "amount": 0, "price": _offer_price(upgrade), "text": label})
	return rows

## Случайное улучшение, которое ещё не куплено до потолка.
func _open_upgrade(loot: RandomNumberGenerator) -> StringName:
	var deck: Array[StringName] = [
		&"reload", &"cover", &"magazine", &"spread", &"pierce", &"ricochet", &"barrel", &"reload_move"
	]
	var weapon := host.get_tree().get_first_node_in_group(&"weapon")
	var open: Array[StringName] = []
	for offer_id: StringName in deck:
		if weapon != null and bool(weapon.call(&"offer_closed", offer_id)):
			continue
		open.append(offer_id)
	if open.is_empty():
		return &""
	return open[loot.randi() % open.size()]

## Цена с множителем этажа.
func _priced(base: int) -> int:
	var flow := host.get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		return base
	return int(flow.call(&"priced", base))

## Цена этого улучшения.
func _offer_price(offer_id: StringName) -> int:
	return _priced(_raw_price(offer_id))

## Цена улучшения до множителя этажа.
func _raw_price(offer_id: StringName) -> int:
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

## Короткое имя улучшения на тумбе.
func _upgrade_name(offer_id: StringName) -> String:
	match offer_id:
		&"reload":
			return "Быстрее перезарядка"
		&"cover":
			return "Крепче укрытия"
		&"magazine":
			return "Больше магазин"
		&"spread":
			return "Ровнее ствол"
		&"pierce":
			return "Глубже пробитие"
		&"ricochet":
			return "Ещё рикошет"
		&"barrel":
			return "Толще бочки"
		&"reload_move":
			return "Быстрее на перезарядке"
	return "Улучшение"
