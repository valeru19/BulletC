## Состояние забега: реликвии, синергии, гаджет и стартовый набор.
## Узел сцены, не автозагрузка. Цифры предметов лежат в data/relics.gd.
## Док: docs/DESIGN_BIBLE.md › 3. Потолки прокачки; docs/IMPLEMENTED.md › Прокачка
extends Node

const Config = preload("res://scripts/data/config.gd")
const Relics = preload("res://scripts/data/relics.gd")
const Modes = preload("res://scripts/data/modes.gd")
const GadgetScript = preload("res://scripts/world/gadget.gd")
const Harm = preload("res://scripts/combat/harm.gd")
const GrenadeScript = preload("res://scripts/world/grenade.gd")

## Реликвии на этом забеге.
var owned: Array[StringName] = []
## Гаджет в единственном слоте.
var gadget: StringName = &""
var kit_chosen: bool = false
## Живые пластины. Потолок в конфиге.
var plates: int = 0
var speed_left: float = 0.0
var dodge_left: float = 0.0
var choices: Array = []


## Встаёт в группу loadout и слушает убийства и сломанные укрытия.
func _ready() -> void:
	add_to_group(&"loadout")
	var bus := get_tree().get_first_node_in_group(&"bus")
	if bus != null:
		bus.connect(&"enemy_killed", _on_kill)
		bus.connect(&"cover_destroyed", _on_cover)


## Доигрывает ускорение и кувырок от предметов.
func _process(delta: float) -> void:
	if dodge_left > 0.0:
		dodge_left = maxf(0.0, dodge_left - delta)
	if speed_left > 0.0:
		speed_left = maxf(0.0, speed_left - delta)


## Пустой набор нового забега.
func reset_run() -> void:
	owned.clear()
	gadget = &""
	kit_chosen = false
	plates = 0
	speed_left = 0.0
	dodge_left = 0.0
	choices = Relics.KITS.duplicate(true)
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon != null and weapon.has_method(&"reset_slots"):
		weapon.call("reset_slots")
		var rules := get_tree().get_first_node_in_group(&"flow")
		if rules != null and StringName(rules.get(&"mode")) == &"tactical":
			weapon.call(&"apply_start", StringName(String(rules.get(&"start_gun"))))


## Готовит стартовые наборы, какие уже открыты.
func prepare_kits(rng: RandomNumberGenerator) -> void:
	choices = Relics.KITS.duplicate(true)
	var extra: Array[StringName] = []
	for id: StringName in _known_weapons():
		if id != &"rifle" and id != &"shotgun" and id != &"smg":
			extra.append(id)
	if extra.is_empty():
		return
	var gun: StringName = extra[rng.randi() % extra.size()]
	var relic: StringName = &"spark_round"
	var found := _known_relics()
	if not found.is_empty():
		relic = found[rng.randi() % found.size()]
	choices[2] = {
		"name": "Из кодекса",
		"weapon": gun,
		"relic": relic,
		"blurb": "%s и %s" % [Relics.gun_name(gun), String(Relics.item(relic).get("name", "предмет"))],
	}


## Выдаёт ствол и предмет выбранного набора.
func apply_kit(index: int) -> void:
	if index < 0 or index >= choices.size() or kit_chosen:
		return
	var kit: Dictionary = choices[index]
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon != null:
		weapon.call("clear_slot", 0)
		weapon.call("clear_slot", 1)
		weapon.call("clear_slot", 2)
		weapon.call("equip_slot", StringName(kit["weapon"]))
	add_relic(StringName(kit["relic"]))
	_remember_weapon(StringName(kit["weapon"]))
	kit_chosen = true
	var rules := get_tree().get_first_node_in_group(&"flow")
	if rules != null and bool(rules.call(&"has_mutator", &"scarce")) and weapon != null:
		weapon.call(&"clamp_reserve", Config.MUTATOR_RESERVE)


## Кладёт реликвию. Второй источник слабее, дальше ещё слабее, есть потолок.
func add_relic(id: StringName) -> bool:
	if id == &"" or owned.has(id) or Relics.item(id).is_empty():
		return false
	owned.append(id)
	_remember_relic(id)
	var player := get_tree().get_first_node_in_group(&"player")
	if player != null and player.has_method(&"clamp_to_max"):
		player.call("clamp_to_max")
	return true


## Помечает ствол увиденным для кодекса.
func note_weapon(id: StringName) -> void:
	_remember_weapon(id)


## Ставит гаджет в единственный слот.
func set_gadget(id: StringName) -> void:
	gadget = id
	_remember_gadget(id)


## Кувырок от предмета, если заряд есть.
func try_dodge() -> bool:
	if dodge_left > 0.0:
		return false
	dodge_left = Config.DODGE_COOLDOWN
	return true


## Q: магнит, мина, турель или аптечка.
func use_gadget(from: Vector3, aim: Vector3) -> bool:
	if gadget == &"":
		return false
	var spent := gadget
	gadget = &""
	match spent:
		&"grenade":
			var shell := Node3D.new()
			shell.set_script(GrenadeScript)
			get_tree().current_scene.add_child(shell)
			shell.call("launch", from + Vector3(0.0, 1.1, 0.0), aim)
		&"mine", &"turret":
			var body := Node3D.new()
			body.set_script(GadgetScript)
			body.set("mode", spent)
			get_tree().current_scene.add_child(body)
			body.global_position = from
		&"medkit":
			var player := get_tree().get_first_node_in_group(&"player")
			if player != null:
				player.call("heal", Config.GADGET_HEAL)
	return true


## Множитель урона реликвий, не выше потолка.
func tune_damage(base: int, bounced: bool) -> int:
	var damage := base + _sum(&"burn")
	if bounced:
		damage += _sum(&"spark")
		if _synergy(&"hot_bounce"):
			damage += _sum(&"burn")
	if _synergy(&"heavy_mag"):
		damage += 1
	var limit := maxi(1, int(floor(float(base) * Config.DAMAGE_MULT_CAP)))
	return mini(limit, maxi(1, damage))


## Бонус пробития, не больше плюс двух.
func pierce_extra() -> int:
	var extra := _sum(&"pierce")
	if _synergy(&"long_bounce"):
		extra += 1
	return mini(Config.PIERCE_CAP, extra)


## Сколько патронов реликвии добавляют к магазину.
func mag_bonus() -> int:
	return _sum(&"mag")


## Множитель времени перезарядки, не быстрее потолка.
func reload_mult() -> float:
	return maxf(Config.RELOAD_MULT_FLOOR, 1.0 - 0.12 * float(_sum(&"reload")))


## Множитель шага на перезарядке.
func reload_move_mult() -> float:
	return 1.25 if _synergy(&"light_mag") else 1.0


## Множитель шага игрока.
func player_speed_mult() -> float:
	if speed_left <= 0.0 or _sum(&"kill_speed") <= 0:
		return 1.0
	var boost := 0.25 * float(_sum(&"kill_speed"))
	if _synergy(&"hot_feet"):
		boost += 0.25
	return 1.0 + boost


## Множитель шага врагов от проклятия.
func enemy_speed_mult() -> float:
	return 1.22 if _curse(&"haste") else 1.0


## Проклятие закрыло лечение на привале.
func blocks_rest() -> bool:
	return _curse(&"rest")


## Сколько здоровья срезает проклятие.
func max_hp_penalty() -> int:
	var lost := 0
	for id: StringName in owned:
		var row := Relics.item(id)
		if StringName(row.get("curse", &"")) == &"hp":
			lost += int(row.get("curse_power", 0))
	return lost


## Множитель взрыва реликвии, не выше потолка.
func blast_scale() -> float:
	var scale := 0.65 + 0.2 * float(_sum(&"empty_blast"))
	if _synergy(&"dry_mag"):
		scale *= 1.4
	if _synergy(&"sparks"):
		scale *= 1.35
	return minf(Config.BLAST_CAP, scale)


## Съедает одну пластину и возвращает истину: здоровье не трогать.
func absorb_plate() -> bool:
	if plates <= 0:
		return false
	plates -= 1
	return true


## Пустой магазин: часть реликвий срабатывает здесь.
func on_mag_empty(place: Vector3) -> void:
	if _sum(&"empty_blast") <= 0:
		return
	var effects := get_tree().get_first_node_in_group(&"effects")
	var player := get_tree().get_first_node_in_group(&"player")
	if effects != null:
		effects.call("explode", place, player, blast_scale())


## Строка набора для экрана.
func preview(id: StringName) -> String:
	var row := Relics.item(id)
	if row.is_empty():
		return ""
	var text := "%s (%s). %s %s" % [
		String(row["name"]),
		Relics.rarity_name(StringName(row["rarity"])),
		String(row["text"]),
		String(row["why"]),
	]
	if row.has("curse"):
		text += " Минус: %s." % _curse_line(StringName(row["curse"]), int(row.get("curse_power", 0)))
	for syn: Dictionary in Relics.SYNERGIES:
		if _synergy(StringName(syn["id"]), id):
			text += " Синергия: %s — %s" % [String(syn["name"]), String(syn["line"])]
	return text


## Помечает вид увиденным для кодекса.
func note_enemy(kind: StringName) -> void:
	if kind == &"":
		return
	_remember("enemies", kind)
	if String(kind).begins_with("boss_"):
		_remember("unlocks", kind)


## Эта реликвия уже находилась.
func relic_open(id: StringName) -> bool:
	for lock: Dictionary in Modes.LOCKS:
		if lock["id"] != id:
			continue
		return _read_list("unlocks").has(StringName(lock["need"]))
	return true


## Текст кодекса по ключу.
func codex_text() -> String:
	var lines: PackedStringArray = PackedStringArray()
	lines.append("Открытое")
	var weapons := _known_weapons()
	var relics := _known_relics()
	var enemies := _read_list("enemies")
	if weapons.is_empty() and relics.is_empty() and enemies.is_empty():
		lines.append("Пока пусто. Набор на старте забега попадёт сюда.")
	for id: StringName in weapons:
		lines.append("Ствол: %s" % Relics.gun_name(id))
	for id: StringName in enemies:
		lines.append("Враг: %s" % Modes.enemy_name(id))
	for id: StringName in relics:
		var row := Relics.item(id)
		lines.append("%s — %s" % [String(row.get("name", id)), String(row.get("text", ""))])
	for lock: Dictionary in Modes.LOCKS:
		if relic_open(StringName(lock["id"])):
			lines.append("Открыт предмет: %s" % String(Relics.item(StringName(lock["id"])).get("name", lock["id"])))
		else:
			lines.append("Закрыто: %s. %s." % [String(Relics.item(StringName(lock["id"])).get("name", lock["id"])), String(lock["line"])])
	return "\n".join(lines)


## Ряд тумбы со случайной реликвией.
func offer_relic(rng: RandomNumberGenerator, cursed_only: bool) -> Dictionary:
	var pool: Array[StringName] = []
	for row: Dictionary in Relics.ITEMS:
		var id := StringName(row["id"])
		if owned.has(id) or not relic_open(id):
			continue
		var cursed: bool = StringName(row["rarity"]) == &"cursed"
		if cursed_only != cursed:
			continue
		pool.append(id)
	if pool.is_empty():
		return {}
	var pick: StringName = pool[rng.randi() % pool.size()]
	return {"id": &"relic", "relic": pick, "amount": 0, "price": 0, "text": preview(pick)}


## Ряды алтаря: здоровье, проклятие или обмен ствола.
func altar_rows(rng: RandomNumberGenerator, has_second: bool) -> Array:
	var gift := offer_relic(rng, false)
	var curse := offer_relic(rng, true)
	var guns: Array[StringName] = [&"smg", &"revolver", &"machine_gun", &"rifle", &"shotgun", &"launcher"]
	var gun: StringName = guns[rng.randi() % guns.size()]
	var rows: Array = []
	if gift.is_empty():
		rows.append({"id": &"noop", "text": "Предметы этого забега уже у вас", "amount": 0, "price": 0})
	else:
		rows.append({
			"id": &"altar_hp",
			"relic": gift["relic"],
			"amount": Config.ALTAR_HP_COST,
			"price": 0,
			"text": "Отдать %d здоровья.\n%s" % [Config.ALTAR_HP_COST, preview(StringName(gift["relic"]))],
		})
	if curse.is_empty():
		rows.append({"id": &"noop", "text": "Проклятий больше нет", "amount": 0, "price": 0})
	else:
		rows.append({
			"id": &"altar_curse",
			"relic": curse["relic"],
			"amount": 0,
			"price": 0,
			"text": "Принять проклятие.\n%s" % preview(StringName(curse["relic"])),
		})
	if has_second:
		rows.append({
			"id": &"altar_swap",
			"gun": gun,
			"amount": 0,
			"price": 0,
			"text": "Отдать второй ствол.\nПолучить: %s" % Relics.gun_name(gun),
		})
	else:
		rows.append({"id": &"noop", "text": "Жертва ствола: второго оружия нет", "amount": 0, "price": 0})
	return rows


## Снимок набора в сейв.
func export_state() -> Dictionary:
	var ids: PackedStringArray = PackedStringArray()
	for id: StringName in owned:
		ids.append(String(id))
	return {"relics": ",".join(ids), "gadget": String(gadget), "kit": kit_chosen, "plates": plates}


## Читает набор из сейва.
func import_state(data: Dictionary) -> void:
	owned.clear()
	for piece: String in String(data.get("relics", "")).split(",", false):
		add_relic(StringName(piece))
	gadget = StringName(String(data.get("gadget", "")))
	kit_chosen = bool(data["kit"]) if data.has("kit") else true
	plates = int(data.get("plates", 0))


## Лечение с трупа и прочие срабатывания на смерти, с потолком.
func _on_kill(kind: StringName, _place: Vector3, _by_ap: bool) -> void:
	var heal := _sum(&"kill_heal")
	if _synergy(&"thick_blood"):
		heal *= 2
	if _synergy(&"blood_due"):
		heal = 0
	if kind == &"sapper":
		heal += _sum(&"sapper")
	var player := get_tree().get_first_node_in_group(&"player")
	if player != null and heal > 0:
		player.call("heal", heal)
	if _sum(&"kill_speed") > 0:
		speed_left = 1.8 if _synergy(&"hot_feet") else 0.9


## Срабатывание на сломанном укрытии.
func _on_cover(place: Vector3) -> void:
	plates += _sum(&"cover_plate")
	if not _synergy(&"rubble"):
		return
	var effects := get_tree().get_first_node_in_group(&"effects")
	if effects != null:
		effects.call("explode", place, null, 0.75)


## Складывает бонусы реликвий с затуханием повторных источников.
func _sum(effect: StringName) -> int:
	var total := 0
	for id: StringName in owned:
		var row := Relics.item(id)
		if StringName(row.get("effect", &"")) == effect:
			total += int(row.get("power", 0))
	return total


## Проклятие алтаря.
func _curse(kind: StringName) -> bool:
	for id: StringName in owned:
		if StringName(Relics.item(id).get("curse", &"")) == kind:
			return true
	return false


## Синергия двух предметов.
func _synergy(id: StringName, extra: StringName = &"") -> bool:
	for syn: Dictionary in Relics.SYNERGIES:
		if StringName(syn["id"]) != id:
			continue
		var need: Dictionary = syn["need"]
		for tag: Variant in need.keys():
			if _tags(StringName(tag), extra) < int(need[tag]):
				return false
		return true
	return false


## Метки предмета для синергий.
func _tags(tag: StringName, extra: StringName) -> int:
	var count := 0
	for id: StringName in owned:
		var tags: Array = Relics.item(id).get("tags", [])
		if tags.has(tag):
			count += 1
	if extra != &"" and not owned.has(extra):
		var extra_tags: Array = Relics.item(extra).get("tags", [])
		if extra_tags.has(tag):
			count += 1
	return count


## Строка проклятия на алтаре.
func _curse_line(kind: StringName, power: int) -> String:
	match kind:
		&"hp":
			return "максимум здоровья −%d" % power
		&"haste":
			return "враги быстрее"
		&"rest":
			return "привал не лечит"
	return "постоянная цена"


## Какие стволы уже видели.
func _known_weapons() -> Array[StringName]:
	return _read_list("weapons")


## Какие реликвии уже видели.
func _known_relics() -> Array[StringName]:
	return _read_list("relics")


## Запоминает ствол для кодекса.
func _remember_weapon(id: StringName) -> void:
	_remember("weapons", id)


## Запоминает реликвию для кодекса.
func _remember_relic(id: StringName) -> void:
	_remember("relics", id)


## Запоминает гаджет для кодекса.
func _remember_gadget(id: StringName) -> void:
	_remember("gadgets", id)


## Пишет ключ в список увиденного.
func _remember(section_key: String, id: StringName) -> void:
	var file := ConfigFile.new()
	file.load("user://codex.cfg")
	file.set_value("found", section_key, _join(_read_list(section_key), id))
	file.save("user://codex.cfg")


## Читает список из сейва.
func _read_list(section_key: String) -> Array[StringName]:
	var file := ConfigFile.new()
	if file.load("user://codex.cfg") != OK:
		return []
	var raw := String(file.get_value("found", section_key, ""))
	var list: Array[StringName] = []
	for piece: String in raw.split(",", false):
		var id := StringName(piece)
		if not list.has(id):
			list.append(id)
	return list


## Список в строку сейва.
func _join(list: Array[StringName], id: StringName) -> String:
	if not list.has(id):
		list.append(id)
	var parts: PackedStringArray = PackedStringArray()
	for item_id: StringName in list:
		parts.append(String(item_id))
	return ",".join(parts)
