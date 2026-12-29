## Ряды тумбы и снабженца: что лежит и что происходит при трате Средств.
## Поле ctx.fill. Ставит pedestal.gd и merchant.gd. extends RefCounted. Сцену не собирает.
## Док: docs/BALANCE.md
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает layout.gd.
const Layout := preload("res://scripts/world/room/layout.gd")
## Подключает relics.gd (карточки стволов).
const Relics := preload("res://scripts/data/relics.gd")
## Подключает text_ru.gd (строки экрана).
const Text := preload("res://scripts/data/text_ru.gd")
## Подключает attachments.gd (каталог обвесов).
const AttachCatalog := preload("res://scripts/data/attachments.gd")
## Подключает weapon_attachments.gd.
const Attach := preload("res://scripts/combat/weapons/weapon_attachments.gd")
## Подключает pedestal.gd.
const PedestalScript := preload("res://scripts/world/room/pedestal.gd")
## Подключает merchant.gd.
const MerchantScript := preload("res://scripts/world/room/merchant.gd")
## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")

## Узел сцены. Через него группы и постановка тумбы.
var host: Node


## Запоминает узел сцены для групп и постановки тумбы.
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
	if given and offer_id == &"cache":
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
		letters = String(weapon.call(&"full_rounds", gun))
		stock = int(weapon.call(&"full_stock", gun))
	var answer := String(
		weapon.call(&"try_take_gun", gun, letters, stock, 0, 0, int(offer.get("price", 0)))
	)
	if answer != "taken":
		return false
	return true


## Этот ряд сейчас можно выдать: есть кому его принять.
func _can_give(offer: Dictionary) -> bool:
	var offer_id := StringName(offer.get("id", &""))
	var weapon := host.get_tree().get_first_node_in_group(&"weapon")
	var player := host.get_tree().get_first_node_in_group(&"player")
	if offer_id == &"noop":
		return false
	if offer_id == &"ammo" or offer_id == &"shell":
		if weapon == null:
			return false
		var pool := StringName(offer.get("pool", &"fmj"))
		var gun := StringName(weapon.call(&"active_gun"))
		if pool == &"ap" and gun == &"launcher":
			return false
		if pool == &"shrap" and gun != &"launcher":
			return false
		return true
	if offer_id == &"stim":
		if _in_siege():
			return false
		var board_s := host.get_tree().get_first_node_in_group(&"loadout")
		return board_s != null and not bool(board_s.call(&"stim_high"))
	if offer_id == &"heal":
		return player != null
	if offer_id == &"armor":
		if player == null:
			return false
		var cap := int(offer.get("cap", Config.PLAYER_ARMOR_MAX))
		if player.has_method(&"max_armor"):
			cap = maxi(cap, int(player.call(&"max_armor")))
		return int(player.get(&"armor")) < cap
	if offer_id == &"armor_heavy":
		if player == null:
			return false
		if player.has_method(&"has_heavy_armor") and bool(player.call(&"has_heavy_armor")):
			return false
		return true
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
	if offer_id == &"attachment":
		if weapon == null:
			return false
		return bool(weapon.call(&"can_install_attachment", StringName(offer.get("att", &""))))
	return false


## Кладёт патроны, лечение, бронежилет, аптечку, ствол или первитин.
func _give_offer(offer: Dictionary) -> bool:
	var offer_id := StringName(offer.get("id", &""))
	var amount := int(offer.get("amount", 0))
	var weapon := host.get_tree().get_first_node_in_group(&"weapon")
	var player := host.get_tree().get_first_node_in_group(&"player")
	if offer_id == &"ammo":
		if weapon == null:
			return false
		var pool := StringName(offer.get("pool", &""))
		var gun := StringName(offer.get("gun", &""))
		if gun == &"":
			gun = StringName(weapon.call(&"active_gun"))
		var uncapped := bool(offer.get("uncapped", false))
		if pool == &"ap" or pool == &"fire" or pool == &"shrap":
			weapon.call(&"add_special", gun, pool, amount, uncapped)
			return true
		weapon.call(&"add_gun_ammo", gun, amount, uncapped)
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
	if offer_id == &"armor":
		var cap := int(offer.get("cap", Config.PLAYER_ARMOR_MAX))
		if player != null and player.has_method(&"max_armor"):
			cap = int(player.call(&"max_armor"))
		return player != null and int(player.call(&"add_armor", amount, cap)) > 0
	if offer_id == &"armor_heavy":
		return player != null and player.has_method(&"wear_heavy_armor") and bool(
			player.call(&"wear_heavy_armor")
		)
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
	if offer_id == &"stim":
		return board != null and bool(board.call(&"take_stim"))
	if offer_id == &"attachment":
		if weapon == null:
			return false
		return bool(weapon.call(&"install_attachment", StringName(offer.get("att", &""))))
	return false


## Ставит тумбу, снабженца или ничего, смотря какой это тип помещения.
func furnish(flow: Node, node: Dictionary) -> void:
	host.free_group(&"goods")
	var room_type := StringName(node.get("type", &""))
	var spot := _reward_spot()
	var loot: RandomNumberGenerator = flow.get("streams").get("loot")
	if room_type == Layout.ROOM_SHOP:
		_place_merchant(flow, spot, loot)
		return
	if room_type == Layout.ROOM_REST:
		if not bool(flow.call(&"reward_taken")):
			_place_pedestal("Медпункт", _rest_rows(loot), spot, &"rest")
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
			&"cache",
		)
		return
	if _in_siege(flow):
		return
	if bool(flow.call(&"reward_taken")):
		return
	if Layout.fights(room_type) and int(flow.get(&"node_id")) != 0:
		var left: Array = []
		if flow.has_method(&"crate_rows"):
			left = flow.call(&"crate_rows")
		if left.is_empty():
			left = _reward_rows(loot, false, false)
			if flow.has_method(&"set_crate_rows"):
				flow.call(&"set_crate_rows", left)
		_place_pedestal("Ящик зачистки", left, spot, &"clearance")


## Ставит тумбу с этими рядами.
func _place_pedestal(title: String, rows: Array, spot: Vector3, kind: StringName = &"") -> void:
	if rows.is_empty():
		return
	var pedestal := Node3D.new()
	pedestal.set_script(PedestalScript)
	pedestal.set(&"offer_title", title)
	pedestal.set(&"rows", rows)
	pedestal.set(&"kind", kind)
	pedestal.set(&"once", kind != &"clearance")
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


## Ряды после боя: бронебойные, зажигательные, полный жилет, аптечка, обвес или патроны, ствол если его ещё нет.
func _reward_rows(_loot: RandomNumberGenerator, _rich: bool = false, _item_choice: bool = false) -> Array:
	var weapon := host.get_tree().get_first_node_in_group(&"weapon")
	var gun := &"rifle"
	if weapon != null:
		gun = StringName(weapon.call(&"active_gun"))
	var ap_n := Config.REWARD_AP
	var fire_n := Config.REWARD_FIRE
	var ap_pool: StringName = &"fire" if gun == &"launcher" else &"ap"
	var player := host.get_tree().get_first_node_in_group(&"player")
	var armor_cap := Config.PLAYER_ARMOR_MAX
	if player != null and player.has_method(&"max_armor"):
		armor_cap = int(player.call(&"max_armor"))
	var armor_row: Dictionary = {
		"id": &"armor",
		"amount": armor_cap,
		"cap": armor_cap,
		"price": 0,
		"text": "Бронежилет: полный",
	}
	var rows: Array = [
		{
			"id": &"ammo",
			"amount": ap_n,
			"price": 0,
			"uncapped": true,
			"text": "Бронебойные: +%d" % ap_n if ap_pool == &"ap" else "Зажигательные: +%d" % ap_n,
			"gun": gun,
			"pool": ap_pool,
		},
		{
			"id": &"ammo",
			"amount": fire_n,
			"price": 0,
			"uncapped": true,
			"text": "Зажигательные: +%d" % fire_n,
			"gun": gun,
			"pool": &"fire",
		},
		armor_row,
		_kit_or_ammo_row(),
		_crate_attach_row(_loot),
	]
	var gun_row := _gun_row(_loot)
	if not gun_row.is_empty():
		rows.append(gun_row)
	return rows


## Ящик: случайный обвес, которого нет на стволе в руках. Иначе патроны.
func _crate_attach_row(loot: RandomNumberGenerator) -> Dictionary:
	var weapon := host.get_tree().get_first_node_in_group(&"weapon")
	var gun := &"rifle"
	var marks := "Обвесов нет"
	if weapon != null:
		gun = StringName(weapon.call(&"active_gun"))
		if weapon.has_method(&"gun_attachments"):
			marks = AttachCatalog.list_text(weapon.call(&"gun_attachments", gun))
		var missing: Array[StringName] = Attach.missing_on_active(weapon)
		if not missing.is_empty():
			var pick: StringName = missing[loot.randi_range(0, missing.size() - 1)]
			return {
				"id": &"attachment",
				"att": pick,
				"amount": 1,
				"price": 0,
				"text": "%s. %s" % [AttachCatalog.title(pick), marks],
			}
	return {
		"id": &"ammo",
		"amount": Config.REWARD_KIT_AMMO,
		"price": 0,
		"text": "Патроны: +%d. %s" % [Config.REWARD_KIT_AMMO, marks],
		"gun": gun,
		"pool": &"fmj",
	}


## Аптечка, либо патроны если запас аптечек уже полный.
func _kit_or_ammo_row() -> Dictionary:
	var board := host.get_tree().get_first_node_in_group(&"loadout")
	if board != null and int(board.get(&"kits")) >= Config.KIT_CAP:
		var weapon := host.get_tree().get_first_node_in_group(&"weapon")
		var gun := &"rifle"
		if weapon != null:
			gun = StringName(weapon.call(&"active_gun"))
		return {
			"id": &"ammo",
			"amount": Config.REWARD_KIT_AMMO,
			"price": 0,
			"text": "Патроны: +%d" % Config.REWARD_KIT_AMMO,
			"gun": gun,
			"pool": &"fmj",
		}
	return _gadget_row(RandomNumberGenerator.new())


## Ряд со стволом, которого ещё нет на поясе. Обойма и запас полные.
func _gun_row(_loot: RandomNumberGenerator) -> Dictionary:
	var weapon := host.get_tree().get_first_node_in_group(&"weapon")
	if weapon == null:
		return { }
	var pick := StringName(weapon.call(&"missing_gun"))
	if pick == &"":
		return { }
	return {
		"id": &"gun",
		"gun": pick,
		"amount": 0,
		"price": 0,
		"text": "Взять оружие: %s. Полная обойма и запас." % Relics.gun_name(pick),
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
func _merchant_rows(_loot: RandomNumberGenerator) -> Array:
	var ammo_cost := _priced(Config.MERCHANT_AMMO_COST)
	var spec_cost := _priced(Config.MERCHANT_SPECIAL_COST)
	var kit_cost := _priced(Config.MERCHANT_HEAL_COST)
	var armor_cost := _priced(Config.MERCHANT_ARMOR_COST)
	var heavy_cost := _priced(Config.MERCHANT_ARMOR_HEAVY_COST)
	var stim_cost := _priced(Config.MERCHANT_STIM_COST)
	var weapon := host.get_tree().get_first_node_in_group(&"weapon")
	var gun := &"rifle"
	if weapon != null:
		gun = StringName(weapon.call(&"active_gun"))
	var fmj_id: StringName = &"shell" if gun == &"shotgun" else &"ammo"
	var rows: Array = [
		{
			"id": fmj_id,
			"amount": Config.MERCHANT_PACK_AMMO,
			"price": ammo_cost,
			"pool": &"fmj",
			"text": "Патроны обычные +%d — %d" % [Config.MERCHANT_PACK_AMMO, ammo_cost],
		},
	]
	if gun != &"launcher":
		rows.append(
			{
				"id": &"ammo",
				"amount": Config.MERCHANT_PACK_SPECIAL,
				"price": spec_cost,
				"pool": &"ap",
				"gun": gun,
				"text": "Бронебойные +%d — %d" % [Config.MERCHANT_PACK_SPECIAL, spec_cost],
			}
		)
	rows.append(
		{
			"id": &"ammo",
			"amount": Config.MERCHANT_PACK_SPECIAL,
			"price": spec_cost,
			"pool": &"fire",
			"gun": gun,
			"text": "Зажигательные +%d — %d" % [Config.MERCHANT_PACK_SPECIAL, spec_cost],
		}
	)
	if gun == &"launcher":
		rows.append(
			{
				"id": &"ammo",
				"amount": Config.MERCHANT_PACK_SPECIAL,
				"price": spec_cost,
				"pool": &"shrap",
				"gun": &"launcher",
				"text": "Осколочные +%d — %d" % [Config.MERCHANT_PACK_SPECIAL, spec_cost],
			}
		)
	rows.append(
		{
			"id": &"kit",
			"amount": 1,
			"price": kit_cost,
			"text": "Аптечка — %d" % kit_cost,
		}
	)
	rows.append(
		{
			"id": &"armor",
			"amount": Config.PLAYER_ARMOR_MAX,
			"cap": Config.PLAYER_ARMOR_MAX,
			"price": armor_cost,
			"text": "Бронежилет полный — %d" % armor_cost,
		}
	)
	rows.append(
		{
			"id": &"armor_heavy",
			"amount": Config.PLAYER_ARMOR_HEAVY,
			"price": heavy_cost,
			"text": "Усиленный бронежилет — %d" % heavy_cost,
		}
	)
	rows.append(
		{
			"id": &"stim",
			"amount": 1,
			"price": stim_cost,
			"text": "Первитин — %d" % stim_cost,
		}
	)
	var marks := "Обвесов нет"
	if weapon != null and weapon.has_method(&"gun_attachments"):
		marks = AttachCatalog.list_text(weapon.call(&"gun_attachments", gun))
	for att: StringName in AttachCatalog.IDS:
		if weapon != null and not bool(weapon.call(&"can_install_attachment", att)):
			continue
		var cost := _priced(AttachCatalog.price(att))
		rows.append(
			{
				"id": &"attachment",
				"att": att,
				"amount": 1,
				"price": cost,
				"text": "%s — %d. %s" % [AttachCatalog.title(att), cost, marks],
			}
		)
	if _in_siege():
		var filtered: Array = []
		for row: Dictionary in rows:
			if StringName(row.get("id", &"")) != &"stim":
				filtered.append(row)
		return filtered
	return rows


## Один раз: спецпатроны к носимому стволу, аптечка, жилет или лечение.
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
	if (
		player != null
		and player.has_method(&"add_armor")
		and int(player.call(&"add_armor", Config.ARMOR_VEST)) > 0
	):
		return true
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


## «Осада»: ящик зачистки и первитин не используются.
func _in_siege(flow: Node = null) -> bool:
	var rules: Node = flow
	if rules == null and host != null and host.is_inside_tree():
		rules = host.get_tree().get_first_node_in_group(&"flow")
	if rules != null and rules.get(&"mode") == &"siege":
		return true
	if host == null or not host.is_inside_tree():
		return false
	var siege := host.get_tree().get_first_node_in_group(&"siege")
	return siege != null and bool(siege.call(&"active"))
