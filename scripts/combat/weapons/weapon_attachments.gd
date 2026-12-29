## Обвесы ствола: слоты, запрет дублей и множители к разбросу, отдаче, урону и обойме.
## extends RefCounted. Не узел. Список лежит в записи ствола; зовут weapon.gd, bullet.gd и модули выстрела.
## Док: docs/WEAPONS.md › Обвесы
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает attachments.gd (каталог обвесов).
const Catalog := preload("res://scripts/data/attachments.gd")


## Список обвесов этого ствола. Пустой, если записи ещё нет. Неизвестные id отбрасывает.
static func list_of(w: Node, id: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	var guns: Dictionary = w.get("_guns")
	if not guns.has(id):
		return out
	var raw: Variant = (guns[id] as Dictionary).get("attachments", [])
	if raw is Array:
		for item: Variant in raw:
			var key := StringName(String(item))
			if Catalog.known(key) and not out.has(key):
				out.append(key)
	return out


## Пишет список в запись ствола и обновляет зеркало рук.
static func store(w: Node, id: StringName, ids: Array[StringName]) -> void:
	var guns: Dictionary = w.get("_guns")
	if not guns.has(id):
		return
	var rec: Dictionary = guns[id]
	var packed: Array = []
	for item: StringName in ids:
		packed.append(String(item))
	rec["attachments"] = packed
	guns[id] = rec
	sync_active(w)


## Зеркало обвесов ствола в руках. Пустой слот — пустой список.
static func sync_active(w: Node) -> void:
	var id: StringName = &""
	if w.has_method(&"active_gun"):
		id = StringName(w.call(&"active_gun"))
	var packed: Array[StringName] = list_of(w, id) if id != &"" else []
	w.set("attachments", packed)


## Можно ли поставить этот обвес на ствол в руках: известный id, есть место, нет дубля.
static func can_install(w: Node, att: StringName) -> bool:
	if not Catalog.known(att):
		return false
	var id: StringName = StringName(w.call(&"active_gun")) if w.has_method(&"active_gun") else &""
	if id == &"":
		return false
	var have: Array[StringName] = list_of(w, id)
	if have.size() >= Config.ATTACH_SLOTS:
		return false
	return not have.has(att)


## Ставит обвес на ствол в руках. Снять нельзя.
static func install(w: Node, att: StringName) -> bool:
	if not can_install(w, att):
		return false
	var id: StringName = StringName(w.call(&"active_gun"))
	var have: Array[StringName] = list_of(w, id)
	have.append(att)
	store(w, id, have)
	return true


## Есть ли оба обвеса пары на этом стволе.
static func has_pair(w: Node, id: StringName, a: StringName, b: StringName) -> bool:
	var have: Array[StringName] = list_of(w, id)
	return have.has(a) and have.has(b)


## Множитель разброса без синергии первого выстрела. Доли в config.gd.
static func spread_mult(w: Node, id: StringName) -> float:
	var mult := 1.0
	var have: Array[StringName] = list_of(w, id)
	if have.has(&"optic"):
		mult *= 1.0 - Config.ATTACH_OPTIC_SPREAD
	if have.has(&"laser"):
		mult *= 1.0 - Config.ATTACH_LASER_SPREAD
	if have.has(&"collimator"):
		mult *= 1.0 - Config.ATTACH_COLLIMATOR_SPREAD
	if have.has(&"ext_mag"):
		mult *= 1.0 + Config.ATTACH_EXT_MAG_SPREAD
	if have.has(&"fast_reload"):
		mult *= 1.0 + Config.ATTACH_FAST_RELOAD_SPREAD
	return mult


## Разброс на ходу: множитель обвесов и синергия пары коллиматор плюс облегчённая.
static func move_spread_mult(w: Node, id: StringName) -> float:
	var mult := spread_mult(w, id)
	if has_pair(w, id, &"collimator", &"lightweight"):
		mult *= 1.0 - Config.ATTACH_PAIR_LIGHT_MOVE
	return mult


## Первый выстрел после перезарядки при паре оптика плюс лазер. Иначе множитель единица.
static func first_shot_spread_mult(w: Node, id: StringName) -> float:
	if has_pair(w, id, &"optic", &"laser") and bool(w.get("after_reload")):
		return 1.0 - Config.ATTACH_PAIR_MARKSMAN_SPREAD
	return 1.0


## Множитель отдачи. Облегчённая снижает отдачу. Доля в config.gd.
static func recoil_mult(w: Node, id: StringName) -> float:
	if list_of(w, id).has(&"lightweight"):
		return 1.0 - Config.ATTACH_LIGHT_RECOIL
	return 1.0


## Множитель хода. Расширенный магазин замедляет, облегчённая ускоряет. Пара с коллиматором даёт свою долю.
static func walk_mult(w: Node, id: StringName) -> float:
	var mult := 1.0
	var have: Array[StringName] = list_of(w, id)
	if have.has(&"ext_mag"):
		mult *= 1.0 - Config.ATTACH_EXT_MAG_WALK
	if have.has(&"lightweight"):
		if has_pair(w, id, &"collimator", &"lightweight"):
			mult *= 1.0 + Config.ATTACH_PAIR_LIGHT_WALK
		else:
			mult *= 1.0 + Config.ATTACH_LIGHT_WALK
	return mult


## Множитель скорости поворота оружия. Коллиматор ускоряет поворот.
static func turn_mult(w: Node, id: StringName) -> float:
	if list_of(w, id).has(&"collimator"):
		return 1.0 + Config.ATTACH_COLLIMATOR_TURN
	return 1.0


## Множитель времени перезарядки. Ускоренная перезарядка сокращает шаг.
static func reload_mult(w: Node, id: StringName) -> float:
	if list_of(w, id).has(&"fast_reload"):
		return 1.0 - Config.ATTACH_FAST_RELOAD_TIME
	return 1.0


## Множитель урона. Глушитель режет урон, пока нет пары с расширенным магазином. Облегчённая тоже режет.
static func damage_mult(w: Node, id: StringName) -> float:
	var mult := 1.0
	var have: Array[StringName] = list_of(w, id)
	if have.has(&"suppressor") and not has_pair(w, id, &"suppressor", &"ext_mag"):
		mult *= 1.0 - Config.ATTACH_SUPPRESSOR_DAMAGE
	if have.has(&"lightweight"):
		mult *= 1.0 - Config.ATTACH_LIGHT_DAMAGE
	return mult


## Урон после множителей обвесов, не ниже единицы.
static func scaled_damage(w: Node, id: StringName, base: int) -> int:
	return maxi(1, int(round(float(base) * damage_mult(w, id))))


## Ёмкость обоймы с расширенным магазином. Доля и минимум прибавки в config.gd.
static func mag_of(_w: Node, id: StringName, base: int, have: Array[StringName] = []) -> int:
	var ids: Array[StringName] = have
	if ids.is_empty() and _w != null:
		ids = list_of(_w, id)
	if not ids.has(&"ext_mag"):
		return base
	var grown := int(round(float(base) * (1.0 + Config.ATTACH_EXT_MAG_CAP)))
	return maxi(base + 1, grown)


## Начало падения урона. Оптика отодвигает его. Доля в config.gd.
static func falloff_start(w: Node, id: StringName, base: float) -> float:
	if list_of(w, id).has(&"optic"):
		return base * (1.0 + Config.ATTACH_OPTIC_FALLOFF)
	return base


## Дистанция слуха выстрела. Глушитель режет её. Доля в config.gd.
static func hear_mult(w: Node, id: StringName) -> float:
	if list_of(w, id).has(&"suppressor"):
		return 1.0 - Config.ATTACH_SUPPRESSOR_HEAR
	return 1.0


## Темп стрельбы обвесы не меняют.
static func tempo_mult(_w: Node, _id: StringName) -> float:
	return 1.0


## Обвесы, которых ещё нет на стволе в руках. Полные слоты — пустой список.
static func missing_on_active(w: Node) -> Array[StringName]:
	var out: Array[StringName] = []
	var id: StringName = StringName(w.call(&"active_gun")) if w.has_method(&"active_gun") else &""
	if id == &"":
		return out
	var have: Array[StringName] = list_of(w, id)
	if have.size() >= Config.ATTACH_SLOTS:
		return out
	for att: StringName in Catalog.IDS:
		if not have.has(att):
			out.append(att)
	return out


## Разбор поля сейва: известные id, без дублей, не больше числа слотов обвесов.
static func parse_field(text: String) -> Array[StringName]:
	var out: Array[StringName] = []
	if text.strip_edges().is_empty():
		return out
	for piece: String in text.split(",", false):
		var key := StringName(piece.strip_edges())
		if not Catalog.known(key) or out.has(key):
			continue
		out.append(key)
		if out.size() >= Config.ATTACH_SLOTS:
			break
	return out


## Поле сейва: id обвесов через запятую.
static func pack_field(ids: Array[StringName]) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for item: StringName in ids:
		parts.append(String(item))
	return ",".join(parts)


## Метки обвесов для панели. Пустой список — пустая строка.
static func hud_marks(ids: Array[StringName]) -> String:
	if ids.is_empty():
		return ""
	var parts: PackedStringArray = PackedStringArray()
	for item: StringName in ids:
		parts.append(Catalog.hud_tag(item))
	return " [%s]" % ", ".join(parts)
