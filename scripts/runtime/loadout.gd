## Старт героя на эту операцию: второй ствол с экрана новой операции, расходник, пластины.
## Узел на главной сцене, не autoload. Каталог снаряжения в relics.gd; боевых эффектов предметов
## сейчас нет.
## Док: docs/DESIGN_BIBLE.md › 3. Потолки прокачки; docs/IMPLEMENTED.md › Прокачка
extends Node

const Config = preload("res://scripts/data/config.gd")
const Relics = preload("res://scripts/data/relics.gd")
const Text = preload("res://scripts/data/text_ru.gd")

## Снаряжение в этой операции. Каталог в данных, боевых эффектов нет.
var owned: Array[StringName] = []
## Гаджет в единственном слоте.
var gadget: StringName = &""
var kit_chosen: bool = false
## Живые пластины. Потолок в конфиге.
var plates: int = 0
## Запас аптечек. Старт 0, потолок KIT_CAP.
var kits: int = 0
var dodge_left: float = 0.0
var choices: Array = []


## Встаёт в группу loadout.
func _ready() -> void:
	add_to_group(&"loadout")


## Доигрывает откат кувырка игрока.
func _process(delta: float) -> void:
	if dodge_left > 0.0:
		dodge_left = maxf(0.0, dodge_left - delta)


## Пустой набор новой операции.
func reset_run() -> void:
	owned.clear()
	gadget = &""
	kit_chosen = true
	plates = 0
	kits = 0
	dodge_left = 0.0
	choices = Relics.KITS.duplicate(true)
	var player := get_tree().get_first_node_in_group(&"player")
	if player != null:
		player.set(&"grenades", Config.START_GRENADES)
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon != null and weapon.has_method(&"apply_start"):
		var rules := get_tree().get_first_node_in_group(&"flow")
		var second := &""
		if rules != null:
			second = StringName(String(rules.get(&"start_gun")))
		weapon.call(&"apply_start", second)


## Восемь вариантов старта. Разблокировок нет.
func prepare_kits(_rng: RandomNumberGenerator) -> void:
	choices = Relics.KITS.duplicate(true)


## Выдаёт второй ствол выбранного старта. Снаряжение не выдаёт.
func apply_kit(index: int) -> void:
	if index < 0 or index >= Relics.KITS.size():
		return
	var kit: Dictionary = Relics.KITS[index]
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon != null:
		weapon.call(&"apply_start", StringName(kit.get("weapon", &"")))
	var player := get_tree().get_first_node_in_group(&"player")
	if player != null:
		player.set(&"grenades", Config.START_GRENADES)
	kit_chosen = true


## Кладёт реликвию. Второй источник слабее, дальше ещё слабее, есть потолок.
func add_relic(id: StringName) -> bool:
	if id == &"" or owned.has(id) or Relics.item(id).is_empty():
		return false
	owned.append(id)
	var player := get_tree().get_first_node_in_group(&"player")
	if player != null and player.has_method(&"clamp_to_max"):
		player.call("clamp_to_max")
	return true


## Больше не кладёт лечение в Q. Старый вызов medkit кладёт аптечку в запас.
func set_gadget(id: StringName) -> void:
	if id != &"medkit":
		return
	add_kit()


## Кувырок от предмета, если заряд есть. Во время лечения герой не зовёт.
func try_dodge() -> bool:
	if dodge_left > 0.0:
		return false
	dodge_left = Config.DODGE_COOLDOWN
	return true


## Q больше не лечит: только магнит лута на коробках.
func use_gadget(_from: Vector3, _aim: Vector3) -> bool:
	gadget = &""
	return false


## Кладёт аптечку в запас, не выше потолка.
func add_kit() -> bool:
	if kits >= Config.KIT_CAP:
		return false
	kits += 1
	return true


## Снимает одну аптечку в конце применения.
func spend_kit() -> bool:
	if kits <= 0:
		return false
	kits -= 1
	return true


## Съедает одну пластину и возвращает истину: здоровье не трогать.
func absorb_plate() -> bool:
	if plates <= 0:
		return false
	plates -= 1
	return true


## Строка набора для экрана.
func preview(id: StringName) -> String:
	var row := Relics.item(id)
	if row.is_empty():
		return ""
	return "%s (%s). %s" % [
		String(row["name"]),
		Relics.rarity_name(StringName(row["rarity"])),
		Text.item_card(row),
	]


## Снаряжение не выдаётся. Каталог ITEMS сохранён.
func offer_relic(_rng: RandomNumberGenerator) -> Dictionary:
	return { }


## Снимок набора в сейв.
func export_state() -> Dictionary:
	var ids: PackedStringArray = PackedStringArray()
	for id: StringName in owned:
		ids.append(String(id))
	var packed := String(gadget) if gadget == &"medkit" else ""
	return {
		"relics": ",".join(ids),
		"gadget": packed,
		"kit": kit_chosen,
		"plates": plates,
		"kits": kits,
	}


## Читает набор из сейва.
func import_state(data: Dictionary) -> void:
	owned.clear()
	for piece: String in String(data.get("relics", "")).split(",", false):
		add_relic(StringName(piece))
	var packed := StringName(String(data.get("gadget", "")))
	gadget = &""
	kit_chosen = data.get("kit", true) != false
	plates = int(data.get("plates", 0))
	kits = int(data.get("kits", 0))
	if packed == &"medkit":
		add_kit()
