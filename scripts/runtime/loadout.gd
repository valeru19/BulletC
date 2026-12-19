## Состояние операции: реликвии, гаджет и стартовый набор.
## Узел сцены, не автозагрузка. Цифры предметов лежат в data/relics.gd.
## Док: docs/DESIGN_BIBLE.md › 3. Потолки прокачки; docs/IMPLEMENTED.md › Прокачка
extends Node

const Config = preload("res://scripts/data/config.gd")
const Relics = preload("res://scripts/data/relics.gd")
const Text = preload("res://scripts/data/text_ru.gd")
const Harm = preload("res://scripts/combat/harm.gd")
const GrenadeScript = preload("res://scripts/world/grenade.gd")

## Снаряжение в этой операции.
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


## Пустой набор новой операции.
func reset_run() -> void:
	owned.clear()
	gadget = &""
	kit_chosen = true
	plates = 0
	speed_left = 0.0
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


## Ставит гаджет в единственный слот.
func set_gadget(id: StringName) -> void:
	if id != &"grenade" and id != &"medkit":
		return
	gadget = id


## Кувырок от предмета, если заряд есть.
func try_dodge() -> bool:
	if dodge_left > 0.0:
		return false
	dodge_left = Config.DODGE_COOLDOWN
	return true


## Q: граната или аптечка из единственного слота расходника.
func use_gadget(from: Vector3, aim: Vector3) -> bool:
	if gadget != &"grenade" and gadget != &"medkit":
		gadget = &""
		return false
	var spent := gadget
	gadget = &""
	if spent == &"grenade":
		var shell := Node3D.new()
		shell.set_script(GrenadeScript)
		get_tree().current_scene.add_child(shell)
		shell.call("launch", from + Vector3(0.0, 1.1, 0.0), aim)
		return true
	var player := get_tree().get_first_node_in_group(&"player")
	if player != null:
		player.call("heal", Config.GADGET_HEAL)
	return true


## Множитель урона реликвий, не выше потолка.
func tune_damage(base: int, bounced: bool) -> int:
	var damage := base + _sum(&"burn")
	if bounced:
		damage += _sum(&"spark")
	var limit := maxi(1, int(floor(float(base) * Config.DAMAGE_MULT_CAP)))
	return mini(limit, maxi(1, damage))


## Бонус пробития, не больше плюс двух.
func pierce_extra() -> int:
	return mini(Config.PIERCE_CAP, _sum(&"pierce"))


## Сколько патронов реликвии добавляют к обойме.
func mag_bonus() -> int:
	return _sum(&"mag")


## Множитель времени перезарядки, не быстрее потолка.
func reload_mult() -> float:
	return maxf(Config.RELOAD_MULT_FLOOR, 1.0 - 0.12 * float(_sum(&"reload")))


## Множитель шага на перезарядке.
func reload_move_mult() -> float:
	return 1.0


## Множитель шага игрока.
func player_speed_mult() -> float:
	if speed_left <= 0.0 or _sum(&"kill_speed") <= 0:
		return 1.0
	var boost := 0.25 * float(_sum(&"kill_speed"))
	return 1.0 + boost


## Множитель взрыва реликвии, не выше потолка.
func blast_scale() -> float:
	var scale := 0.65 + 0.2 * float(_sum(&"empty_blast"))
	return minf(Config.BLAST_CAP, scale)


## Съедает одну пластину и возвращает истину: здоровье не трогать.
func absorb_plate() -> bool:
	if plates <= 0:
		return false
	plates -= 1
	return true


## Пустая обойма: часть снаряжения срабатывает здесь.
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
	return "%s (%s). %s" % [
		String(row["name"]),
		Relics.rarity_name(StringName(row["rarity"])),
		Text.item_card(row),
	]


## Ряд тумбы со случайной реликвией.
func offer_relic(rng: RandomNumberGenerator) -> Dictionary:
	var pool: Array[StringName] = []
	for row: Dictionary in Relics.ITEMS:
		var id := StringName(row["id"])
		if owned.has(id):
			continue
		pool.append(id)
	if pool.is_empty():
		return {}
	var pick: StringName = pool[rng.randi() % pool.size()]
	return {"id": &"relic", "relic": pick, "amount": 0, "price": 0, "text": preview(pick)}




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
	var packed := StringName(String(data.get("gadget", "")))
	gadget = packed if packed == &"grenade" or packed == &"medkit" else &""
	kit_chosen = bool(data["kit"]) if data.has("kit") else true
	plates = int(data.get("plates", 0))


## Лечение с трупа и прочие срабатывания на смерти, с потолком.
func _on_kill(kind: StringName, _place: Vector3, _by_ap: bool) -> void:
	var heal := _sum(&"kill_heal")
	if kind == &"sapper":
		heal += _sum(&"sapper")
	var player := get_tree().get_first_node_in_group(&"player")
	if player != null and heal > 0:
		player.call("heal", heal)
	if _sum(&"kill_speed") > 0:
		speed_left = 0.9


## Срабатывание на сломанном укрытии.
func _on_cover(_place: Vector3) -> void:
	plates += _sum(&"cover_plate")


## Складывает бонусы реликвий.
func _sum(effect: StringName) -> int:
	var total := 0
	for id: StringName in owned:
		var row := Relics.item(id)
		if StringName(row.get("effect", &"")) == effect:
			total += int(row.get("power", 0))
	return total
