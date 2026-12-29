## Сейв и миграция слотов стволов, букв обоймы и обвесов.
## extends RefCounted. Не узел. Зовут weapon_fire.gd (выстрел и перезарядка); аргумент w — тот же узел Weapon.
## Док: docs/DESIGN_BIBLE.md › 5. Оружие; docs/IMPLEMENTED.md › Оружие
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает relics.gd (карточки стволов).
const Relics := preload("res://scripts/data/relics.gd")
## Подключает weapon_attachments.gd.
const Attach := preload("res://scripts/combat/weapons/weapon_attachments.gd")


## Читает сейв операции в поля ствола: слоты, запас, Средства, строка стволов, режим штурмовой.
func apply_run(w: Node, data: Dictionary) -> void:
	w.reload_time = Config.RELOAD_TIME
	w.mag_size = Config.MAG_SIZE
	w.upgrades = { }
	if data.has("upgrades") and data["upgrades"] is Dictionary:
		w.upgrades = (data["upgrades"] as Dictionary).duplicate(true)
	w.mag = int(data.get("mag", w.mag_size))
	w.reserve = int(data.get("reserve", 0))
	w.pierce_bonus = 0
	w.ricochet_bonus = 0
	if data.has("scrap"):
		w.scrap = int(data.get("scrap", 0))
	else:
		w.scrap = Config.SCRAP_START
	w.has_shotgun = bool(data.get("has_shotgun", false))
	w.tube = int(data.get("tube", 0))
	w.shotgun_reserve = int(data.get("shotgun_reserve", 0))
	w.guns.clear()
	var guns_text: String = migrate_blob(String(data.get("guns", "")))
	w.slot_a = &""
	w.slot_b = &""
	w.slot_c = &""
	w.slot_d = &""
	if data.has("slot_a"):
		w.slot_a = migrate_id(StringName(String(data.get("slot_a", ""))))
		w.slot_b = migrate_id(StringName(String(data.get("slot_b", ""))))
		w.slot_c = migrate_id(StringName(String(data.get("slot_c", ""))))
		w.slot_d = migrate_id(StringName(String(data.get("slot_d", ""))))
		w.active_slot = int(data.get("active_slot", 0))
		read_blob(w, guns_text)
	elif w.has_shotgun:
		w.slot_a = &"revolver"
		w.slot_b = &"shotgun"
		w.active_slot = 1
	if w.has_shotgun and not w.guns.has(&"shotgun"):
		w.guns[&"shotgun"] = {
			"rounds": "a".repeat(maxi(0, w.tube)),
			"reserve": w.shotgun_reserve,
			"ap": 0,
			"fire": 0,
			"shrap": 0,
			"attachments": [],
		}
	w.drop_special_slots()
	w.mirror()
	w.sync_wheel()
	read_fire_mode(w, data)
	w.stop_burst()
	w.transition(w.State.READY)
	w.draw_left = 0.0
	w.ready_left = 0.0
	w.need_ready = false
	w.queued_shot = false


## Старый сейв: веер вычёркивается. Ключ sniper читается как снайперская игрока.
func migrate_blob(text: String) -> String:
	var kept: PackedStringArray = []
	for piece: String in text.split("|", false):
		if piece.begins_with("fan:"):
			continue
		if piece.begins_with("sniper:") and not piece.begins_with("sniper_rifle:"):
			piece = "sniper_rifle:" + piece.substr("sniper:".length())
		kept.append(piece)
	return "|".join(kept)


## Старый id ствола: веер вычёркивается. Дальше id приводит Relics.live_id (живой id ствола).
func migrate_id(id: StringName) -> StringName:
	if id == &"fan":
		return &""
	return Relics.live_id(id)


## Режим штурмовой из сейва. Старая запись без поля — автоматический.
func read_fire_mode(w: Node, data: Dictionary) -> void:
	var packed: StringName = StringName(String(data.get("fire_mode", "auto")))
	if packed != &"single" and packed != &"burst":
		packed = &"auto"
	w.fire_mode = packed
	w.fire_single = w.fire_mode == &"single"


## Читает строку сейва стволов в словарь записей.
func read_blob(w: Node, blob: String) -> void:
	for piece: String in blob.split("|", false):
		var bits: PackedStringArray = piece.split(":")
		if bits.size() < 3:
			continue
		var id: StringName = StringName(bits[0])
		var ap: int = 0
		var fire: int = 0
		# Старый сейв: после запаса идут числа бронебойных и зажигательных.
		if bits.size() >= 5 and digits(bits[3]) and digits(bits[4]):
			ap = int(bits[3])
			fire = int(bits[4])
		var shrap: int = 0
		if bits.size() >= 6 and digits(bits[5]):
			shrap = int(bits[5])
		id = Relics.live_id(id)
		var chosen: StringName = &"fmj"
		if bits.size() >= 7:
			chosen = wheel_id(StringName(bits[6]))
		var packed_atts: Array = []
		if bits.size() >= 8:
			for item: StringName in Attach.parse_field(bits[7]):
				packed_atts.append(String(item))
		# Самый старый сейв: только обойма и запас, без букв патрона.
		if bits.size() == 3 and digits(bits[2]) and digits(bits[1]):
			w.guns[id] = {
				"rounds": "a".repeat(maxi(0, int(bits[1]))),
				"reserve": int(bits[2]),
				"ap": 0,
				"fire": 0,
				"shrap": 0,
				"wheel": String(chosen),
				"attachments": packed_atts,
			}
			continue
		var letters: String = letters_only(bits[2])
		# Промежуточный сейв: запас числом, без строки букв обоймы.
		if letters.is_empty() and bits[2] != "." and digits(bits[1]) and digits(bits[2]):
			w.guns[id] = {
				"rounds": "a".repeat(maxi(0, int(bits[1]))),
				"reserve": int(bits[2]),
				"ap": ap,
				"fire": fire,
				"shrap": shrap,
				"wheel": String(chosen),
				"attachments": packed_atts,
			}
			continue
		w.guns[id] = {
			"rounds": letters,
			"reserve": int(bits[1]) if digits(bits[1]) else 0,
			"ap": ap,
			"fire": fire,
			"shrap": shrap,
			"wheel": String(chosen),
			"attachments": packed_atts,
		}


## Идентификатор типа патрона из сейва. Неизвестное значение читается как обычные.
func wheel_id(value: StringName) -> StringName:
	if value == &"ap" or value == &"fire" or value == &"shrap":
		return value
	return &"fmj"


## В куске сейва только цифры.
func digits(text: String) -> bool:
	if text.is_empty():
		return false
	for index: int in text.length():
		var code: int = text.unicode_at(index)
		if code < 48 or code > 57:
			return false
	return true


## Оставляет в обойме только буквы r, a, f и s.
func letters_only(text: String) -> String:
	if text == ".":
		return ""
	var out: String = ""
	for index: int in text.length():
		var ch: String = text.substr(index, 1)
		if ch == "a" or ch == "r" or ch == "f" or ch == "s":
			out += ch
	return out


## Строка сейва: каждый ствол, его запас, буквы обоймы, спецпатроны, колесо и обвесы.
func guns_blob(w: Node) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for id: Variant in w.guns.keys():
		var key: StringName = StringName(String(id))
		var state: Dictionary = w.guns[key]
		var extra: int = w.pending if w.state == w.State.RELOADING and key == w.active_gun() else 0
		var rounds: String = String(state.get("rounds", ""))
		var shown: String = "." if rounds.is_empty() else rounds
		parts.append(
			"%s:%d:%s:%d:%d:%d:%s:%s"
			% [
				String(Relics.save_id(key)),
				int(state.get("reserve", 0)) + extra,
				shown,
				int(state.get("ap", 0)),
				int(state.get("fire", 0)),
				int(state.get("shrap", 0)),
				String(state.get("wheel", "fmj")),
				Attach.pack_field(Attach.list_of(w, key)),
			]
		)
	return "|".join(parts)
