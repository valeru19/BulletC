## Старт героя на эту операцию: второй ствол с экрана новой операции, запас аптечек, бронежилет, первитин.
## Узел на главной сцене, не автозагрузка. Каталог карточек в relics.gd; боевых эффектов предметов нет.
## Док: docs/DESIGN_BIBLE.md › 3. Потолки прокачки; docs/IMPLEMENTED.md › Прокачка
extends Node

## Подключает config.gd (числа игры).
const Config = preload("res://scripts/data/config.gd")
## Подключает relics.gd (карточки стволов).
const Relics = preload("res://scripts/data/relics.gd")
## Подключает text_ru.gd (строки экрана).
const Text = preload("res://scripts/data/text_ru.gd")

## Каталог карточек в этой операции. Боевых эффектов нет.
var owned: Array[StringName] = []
## Расходник в единственном слоте. Сейчас Q не лечит.
var gadget: StringName = &""
## Стартовый набор уже выбран.
var kit_chosen: bool = false
## Запас аптечек. Старт пустой, потолок KIT_CAP.
var kits: int = 0
## Секунды до следующего рывка.
var dodge_left: float = 0.0
## Объект, на котором действует первитин. −1 — нет.
var stim_floor: int = -1
## Секунды отхода после объекта с первитином.
var stim_crash: float = 0.0
## Метка реального времени для отхода.
var _crash_stamp: int = 0
## Восемь карточек стартового ствола.
var choices: Array = []


## Встаёт в группу loadout. Пауза не останавливает таймер отхода.
func _ready() -> void:
	add_to_group(&"loadout")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_crash_stamp = Time.get_ticks_msec()


## Доигрывает откат кувырка и отход первитина. Отход идёт по реальному времени, пауза его не держит.
func _process(delta: float) -> void:
	if dodge_left > 0.0 and not get_tree().paused:
		dodge_left = maxf(0.0, dodge_left - delta)
	_tick_crash()


## Пустой набор новой операции.
func reset_run() -> void:
	owned.clear()
	gadget = &""
	kit_chosen = true
	kits = 0
	dodge_left = 0.0
	stim_floor = -1
	stim_crash = 0.0
	choices = Relics.KITS.duplicate(true)
	var player := get_tree().get_first_node_in_group(&"player")
	if player != null:
		player.set(&"armor", 0)
		player.set(&"armor_heavy", false)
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


## Кладёт карточку в каталог операции. В бою эффекта нет.
func add_relic(id: StringName) -> bool:
	if id == &"" or owned.has(id) or Relics.item(id).is_empty():
		return false
	owned.append(id)
	var player := get_tree().get_first_node_in_group(&"player")
	if player != null and player.has_method(&"clamp_to_max"):
		player.call("clamp_to_max")
	return true


## Больше не кладёт лечение в действие magnet. Старый вызов medkit кладёт аптечку в запас.
func set_gadget(id: StringName) -> void:
	if id != &"medkit":
		return
	add_kit()


## Кувырок, если заряд есть. Откат короче на первитине, длиннее на отходе.
func try_dodge() -> bool:
	if dodge_left > 0.0:
		return false
	dodge_left = dodge_span()
	return true


## Сколько секунд копится рывок при текущем первитине.
func dodge_span() -> float:
	return Config.DODGE_COOLDOWN / maxf(0.2, stim_speed())


## Множитель хода, рывка и зарядки рывка: ускорение на объекте с первитином, замедление на отходе.
func stim_speed() -> float:
	if stim_crash > 0.0:
		return 1.0 - Config.STIM_CRASH
	if stim_floor < 0:
		return 1.0
	var rules := get_tree().get_first_node_in_group(&"flow")
	var floor_n := 0 if rules == null else int(rules.get(&"floor_index"))
	if floor_n == stim_floor:
		return 1.0 + Config.STIM_BUFF
	return 1.0


## Длительность шага перезарядки: быстрее на первитине, медленнее на отходе.
func stim_reload() -> float:
	return 1.0 / maxf(0.2, stim_speed())


## Берёт первитин на текущий объект. Снимает отход. В «Осаде» не действует.
func take_stim() -> bool:
	if _in_siege():
		return false
	if stim_high():
		return false
	var rules := get_tree().get_first_node_in_group(&"flow")
	stim_floor = 0 if rules == null else int(rules.get(&"floor_index"))
	stim_crash = 0.0
	return true


## Уже под первитином на этом объекте.
func stim_high() -> bool:
	if stim_floor < 0 or stim_crash > 0.0:
		return false
	var rules := get_tree().get_first_node_in_group(&"flow")
	var floor_n := 0 if rules == null else int(rules.get(&"floor_index"))
	return floor_n == stim_floor


## Уход с объекта: если был первитин — запускает отход на STIM_CRASH_TIME.
func stim_leave_floor() -> void:
	if stim_floor < 0:
		return
	stim_floor = -1
	stim_crash = Config.STIM_CRASH_TIME
	_crash_stamp = Time.get_ticks_msec()


## Подпись первитина или отхода для панелей боя.
func stim_label() -> String:
	_tick_crash()
	if stim_high():
		return "Первитин"
	if stim_crash > 0.0:
		return "Отход %.0f с" % stim_crash
	return ""


## Списывает отход по реальному времени.
func _tick_crash() -> void:
	if stim_crash <= 0.0:
		_crash_stamp = Time.get_ticks_msec()
		return
	var now := Time.get_ticks_msec()
	if _crash_stamp <= 0:
		_crash_stamp = now
		return
	var dt := float(now - _crash_stamp) / 1000.0
	_crash_stamp = now
	stim_crash = maxf(0.0, stim_crash - dt)


## Действие magnet больше не лечит: только магнит добычи на коробках.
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


## Кладёт броню герою. Ложь, если пул уже полный.
func add_armor(amount: int, cap: int = -1) -> bool:
	var hero := get_tree().get_first_node_in_group(&"player")
	if hero == null or not hero.has_method(&"add_armor"):
		return false
	return int(hero.call(&"add_armor", amount, cap)) > 0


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


## Снаряжение не выдаётся. Каталог ITEMS в relics.gd сохранён.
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
		"armor": _live_armor(),
		"armor_heavy": _live_heavy(),
		"kits": kits,
		"stim_floor": stim_floor,
		"stim_crash": stim_crash,
	}


## Читает набор из сейва.
func import_state(data: Dictionary) -> void:
	owned.clear()
	for piece: String in String(data.get("relics", "")).split(",", false):
		add_relic(StringName(piece))
	var packed := StringName(String(data.get("gadget", "")))
	gadget = &""
	kit_chosen = data.get("kit", true) != false
	kits = int(data.get("kits", 0))
	stim_floor = int(data.get("stim_floor", -1))
	stim_crash = float(data.get("stim_crash", 0.0))
	_crash_stamp = Time.get_ticks_msec()
	var armor_n := 0
	if data.has("armor"):
		armor_n = maxi(0, int(data.get("armor", 0)))
	var heavy: bool = data.get("armor_heavy", false) == true
	var hero := get_tree().get_first_node_in_group(&"player")
	if hero != null:
		hero.set(&"armor_heavy", heavy)
		var cap := Config.PLAYER_ARMOR_HEAVY if heavy else Config.PLAYER_ARMOR_MAX
		hero.set(&"armor", mini(cap, armor_n))
	if packed == &"medkit":
		add_kit()


## Текущая броня героя для сейва.
func _live_armor() -> int:
	var hero := get_tree().get_first_node_in_group(&"player")
	if hero == null:
		return 0
	return int(hero.get(&"armor"))


## На герое усиленный жилет.
func _live_heavy() -> bool:
	var hero := get_tree().get_first_node_in_group(&"player")
	if hero == null:
		return false
	return bool(hero.get(&"armor_heavy"))


## «Осада»: первитин не берётся.
func _in_siege() -> bool:
	if not is_inside_tree():
		return false
	var rules := get_tree().get_first_node_in_group(&"flow")
	if rules != null and rules.get(&"mode") == &"siege":
		return true
	var siege := get_tree().get_first_node_in_group(&"siege")
	return siege != null and bool(siege.call(&"active"))
