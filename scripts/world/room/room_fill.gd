## Что лежит на тумбе и у снабженца, и что происходит, когда герой тратит Средства. Поле ctx.fill.
## Сцену не собирает. Покупка идёт через группы weapon / player / loadout / flow.
## Док: docs/IMPLEMENTED.md › Прокачка; docs/BALANCE.md › Деньги
extends RefCounted

const Config := preload("res://scripts/data/config.gd")
const Layout := preload("res://scripts/world/room/layout.gd")
const Relics := preload("res://scripts/data/relics.gd")
const Text := preload("res://scripts/data/text_ru.gd")
const PedestalScript := preload("res://scripts/world/room/pedestal.gd")
const MerchantScript := preload("res://scripts/world/room/merchant.gd")
const SceneContext := preload("res://scripts/runtime/scene_context.gd")

## Узел сцены. Через него группы и постановка тумбы.
var host: Node


func setup(p_host: Node) -> void:
	host = p_host


## Игрок выбрал ряд. Ствол или бесплатная выдача.
func apply_offer(offer: Dictionary) -> bool:
	var offer_id := StringName(offer.get("id", &""))
	if offer_id == &"gun" or offer_id == &"shotgun":
		return _buy_gun(offer)
	if offer_id == &"cache":
		var rules := host.get_tree().get_first_node_in_group(&"flow")
		if rules != null and bool(rules.call(&"reward_taken")):
			return false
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
	var answer := String(
		weapon.call(&"try_take_gun", gun, letters, stock, 0, 0, int(offer.get("price", 0)))
	)
	if answer != "taken":
		return false
	var rules := host.get_tree().get_first_node_in_group(&"flow")
	if rules != null:
		rules.call(&"mark_reward")
	return true


## Этот ряд сейчас можно выдать: есть кому его принять.
func _can_give(offer: Dictionary) -> bool:
	var offer_id := StringName(offer.get("id", &""))
	var weapon := host.get_tree().get_first_node_in_group(&"weapon")
	var player := host.get_tree().get_first_node_in_group(&"player")
	if offer_id == &"noop":
		return false
	if offer_id == &"ammo" or offer_id == &"shell":
		return weapon != null
	if offer_id == &"heal":
		return player != null
	if offer_id == &"kit":
		var board := host.get_tree().get_first_node_in_group(&"loadout")
		return board != null and int(board.get(&"kits")) < Config.KIT_CAP
	if offer_id == &"shotgun":
		return weapon != null and not bool(weapon.get("has_shotgun"))
	if offer_id == &"relic":
		return host.get_tree().get_first_node_in_group(&"loadout") != null
	if offer_id == &"gadget":
		var board_g := host.get_tree().get_first_node_in_group(&"loadout")
		return board_g != null and int(board_g.get(&"kits")) < Config.KIT_CAP
	if offer_id == &"cache":
		return weapon != null or player != null
	if offer_id == &"gun":
		return weapon != null
	return false


## Кладёт патроны, лечение, реликвию или гаджет.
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
	if offer_id == &"kit":
		var board_kit := host.get_tree().get_first_node_in_group(&"loadout")
		return board_kit != null and bool(board_kit.call(&"add_kit"))
	if offer_id == &"shotgun":
		if weapon == null:
			return false
		weapon.call(&"equip_shotgun")
		return true
	var board := host.get_tree().get_first_node_in_group(&"loadout")
	if offer_id == &"relic":
		return board != null and bool(board.call(&"add_relic", StringName(offer.get("relic", &""))))
	if offer_id == &"cache":
		return _open_cache()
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
	return false


## Ставит тумбу, снабженца или ничего, смотря какой это тип помещения.
func furnish(flow: Node, node: Dictionary) -> void:
	host.free_group(&"goods")
	var room_type := StringName(node.get("type", &""))
	var spot := _reward_spot()
	var loot: RandomNumberGenerator = flow.get("streams").get("loot")
	var rich := (
		room_type == Layout.ROOM_ELITE or room_type == Layout.ROOM_MINIBOSS
		or room_type == Layout.ROOM_BOSS
	)
	if room_type == Layout.ROOM_SHOP:
		_place_merchant(flow, spot, loot)
		return
	if room_type == Layout.ROOM_REST:
		if not bool(flow.call(&"reward_taken")):
			_place_pedestal("Медпункт", _rest_rows(loot), spot)
		return
	if room_type == Layout.ROOM_CACHE:
		if bool(flow.call(&"reward_taken")):
			return
		_place_pedestal(
			"Тайник",
			[
				{
					"id": &"cache",
					"amount": 0,
					"price": 0,
					"text": (
						"Тайник. Содержимое: дефицитные патроны "
						+ "для одного оружия или другой лут."
					),
				}
			],
			spot,
		)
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


## Ставит снабженца. На объекте, где его нет, ряды пустые.
func _place_merchant(flow: Node, spot: Vector3, loot: RandomNumberGenerator) -> void:
	var merchant := Node3D.new()
	merchant.set_script(MerchantScript)
	var open := bool(flow.call(&"merchant_here"))
	merchant.set(&"open", open)
	if open:
		merchant.set(&"rows", _merchant_rows(loot))
	merchant.position = spot + Vector3(2.2, 0.0, 0.0)
	host.add_child(merchant)


## Точка награды на сетке помещения.
func _reward_spot() -> Vector3:
	var run = null if SceneContext.current == null else SceneContext.current.room_run
	var layout: Dictionary = { } if run == null else run.room_layout()
	var cell: Dictionary = layout.get("reward", { "x": 0, "z": 0 })
	return Vector3(
		float(cell.get("x", 0)) * Config.GRID_STEP,
		0.0,
		float(cell.get("z", 0)) * Config.GRID_STEP,
	)


## Ряды после боя или сундука: патроны, лечение и ещё один выбор.
func _reward_rows(loot: RandomNumberGenerator, rich: bool, item_choice: bool = false) -> Array:
	var scale := Config.ELITE_REWARD_MULT if rich else 1
	var rows: Array = [
		{
			"id": &"ammo",
			"amount": Config.REWARD_AMMO * scale,
			"price": 0,
			"text": "Патроны: +%d" % (Config.REWARD_AMMO * scale),
		},
		{
			"id": &"heal",
			"amount": Config.REWARD_HEAL * scale,
			"price": 0,
			"text": "Здоровье: +%d" % (Config.REWARD_HEAL * scale),
		},
	]
	rows.append(
		{
			"id": &"shell",
			"amount": Config.REWARD_SHELLS * scale,
			"price": 0,
			"text": "Патроны дробовика: +%d" % (Config.REWARD_SHELLS * scale),
		}
	)
	var board := host.get_tree().get_first_node_in_group(&"loadout")
	if board == null:
		return rows
	if item_choice:
		var relic_row: Dictionary = board.call(&"offer_relic", loot)
		if not relic_row.is_empty():
			rows[rows.size() - 1] = relic_row
		return rows
	var roll := loot.randf()
	if roll < 0.5:
		var relic_row: Dictionary = board.call(&"offer_relic", loot)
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
		held.append(StringName(String(weapon.get("slot_d"))))
	var pool: Array[StringName] = []
	for id: StringName in [&"smg", &"revolver", &"machine_gun", &"shotgun", &"rifle", &"launcher"]:
		if not held.has(id):
			pool.append(id)
	if pool.is_empty():
		return { }
	var pick: StringName = pool[loot.randi() % pool.size()]
	return {
		"id": &"gun",
		"gun": pick,
		"amount": 0,
		"price": 0,
		"text": "Взять оружие: %s." % Relics.gun_name(pick),
	}


## Ряд с аптечкой в запас, не в слот Q.
func _gadget_row(_loot: RandomNumberGenerator) -> Dictionary:
	return {
		"id": &"kit",
		"amount": 1,
		"price": 0,
		"text": "Аптечка в запас",
	}


## Медпункт: лечение.
func _rest_rows(_loot: RandomNumberGenerator) -> Array:
	var heal := int(Config.PLAYER_MAX_HP * Config.REST_HEAL_FRACTION)
	return [{ "id": &"heal", "amount": heal, "price": 0, "text": "Здоровье: +%d" % heal }]


## Ряды снабженца за Средства.
func _merchant_rows(loot: RandomNumberGenerator) -> Array:
	var ammo_cost := _priced(Config.MERCHANT_AMMO_COST)
	var heal_cost := _priced(Config.MERCHANT_HEAL_COST)
	var shell_cost := _priced(Config.MERCHANT_SHELL_COST)
	var rows: Array = [
		{
			"id": &"ammo",
			"amount": Config.MERCHANT_PACK_AMMO,
			"price": ammo_cost,
			"text": "Патроны +%d — %d" % [Config.MERCHANT_PACK_AMMO, ammo_cost],
		},
		{
			"id": &"kit",
			"amount": 1,
			"price": heal_cost,
			"text": "Аптечка — %d" % heal_cost,
		},
		{
			"id": &"shell",
			"amount": Config.MERCHANT_PACK_SHELLS,
			"price": shell_cost,
			"text": "Патроны дробовика +%d — %d" % [Config.MERCHANT_PACK_SHELLS, shell_cost],
		},
	]
	var weapon := host.get_tree().get_first_node_in_group(&"weapon")
	if weapon != null and not bool(weapon.get("has_shotgun")):
		var gun_cost := _priced(Config.MERCHANT_SHOTGUN_COST)
		rows.append(
			{ "id": &"shotgun", "amount": 0, "price": gun_cost, "text": "Дробовик — %d" % gun_cost }
		)
	var board := host.get_tree().get_first_node_in_group(&"loadout")
	if board != null:
		var relic_row: Dictionary = board.call(&"offer_relic", loot)
		if not relic_row.is_empty() and rows.size() < 5:
			relic_row["price"] = _priced(Config.MERCHANT_HEAL_COST)
			rows.append(relic_row)
	return rows


## Один раз: спецпатроны к носимому стволу или аптечка/снаряжение.
func _open_cache() -> bool:
	var flow := host.get_tree().get_first_node_in_group(&"flow")
	var loot := RandomNumberGenerator.new()
	if flow != null:
		var streams: Object = flow.get(&"streams")
		if streams != null:
			loot = streams.get(&"loot")
	var weapon := host.get_tree().get_first_node_in_group(&"weapon")
	var guns: Array[StringName] = []
	if weapon != null:
		for slot: StringName in [&"slot_a", &"slot_b", &"slot_c", &"slot_d"]:
			var id := StringName(String(weapon.get(slot)))
			if id != &"" and not guns.has(id):
				guns.append(id)
	var want_ammo := loot.randf() < Config.CACHE_AMMO_CHANCE
	if want_ammo and not guns.is_empty():
		var pick: StringName = guns[loot.randi() % guns.size()]
		var pool: StringName = &"fire" if pick == &"launcher" or loot.randf() < 0.5 else &"ap"
		if pick == &"launcher":
			pool = &"fire"
		weapon.call(&"add_special", pick, pool, Config.CACHE_SPECIAL_STACK)
		return true
	var board := host.get_tree().get_first_node_in_group(&"loadout")
	if loot.randf() < 0.5 and board != null:
		if bool(board.call(&"add_kit")):
			return true
	var player := host.get_tree().get_first_node_in_group(&"player")
	if player != null:
		player.call(&"heal", Config.MERCHANT_PACK_HEAL)
		return true
	return false


## Цена с множителем объекта.
func _priced(base: int) -> int:
	var flow := host.get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		return base
	return int(flow.call(&"priced", base))
