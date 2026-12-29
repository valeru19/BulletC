## Формула удара: броня, пластины, щит, падение урона по дистанции, потолок удара по боссу, горение.
## extends Object. Не узел сцены. Зовут bullet.gd (пуля), тела врагов, герой и effects.gd (взрывы).
## Док: docs/DESIGN_BIBLE.md › 2. Броня, пластины, щит, падение, огонь; docs/WEAPONS.md › Расчёт Harm.strike
extends Object

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")


## Множитель урона по дистанции: до start полный, после end_at минимум, между ними линейно.
static func falloff(distance: float, start: float, end_at: float, min_mult: float) -> float:
	if distance <= start:
		return 1.0
	if end_at <= start:
		return min_mult
	if distance >= end_at:
		return min_mult
	var span := (distance - start) / (end_at - start)
	return lerpf(1.0, min_mult, span)


## Доля урона, которая доходит до тела после брони. Вид удара задаёт, сколько брони игнорируется.
static func resist(armor: float, kind: StringName) -> float:
	var plate := clampf(armor, 0.0, Config.ARMOR_CAP)
	if kind == &"ap":
		return 1.0 - plate * (1.0 - Config.AP_ARMOR_IGNORE)
	if kind == &"burn":
		return 1.0 - plate * (1.0 - Config.BURN_ARMOR_IGNORE)
	if kind == &"blast":
		return 1.0
	return 1.0 - plate


## Множитель удара, пока у цели жива пластина. Числа в config.gd.
static func plate_factor(kind: StringName) -> float:
	if kind == &"ap":
		return Config.PLATE_AP
	if kind == &"fire" or kind == &"burn":
		return Config.PLATE_FIRE
	if kind == &"blast":
		return Config.PLATE_BLAST
	return Config.PLATE_FMJ


## Сумма бонусов карточек с убывающим весом, не выше потолка. В бою сейчас не вызывается.
static func relic_multiplier(parts: Array[float]) -> float:
	if parts.is_empty():
		return 1.0
	parts.sort()
	parts.reverse()
	var bonus := 0.0
	for index: int in parts.size():
		var weight := 0.25
		if index == 0:
			weight = 1.0
		elif index == 1:
			weight = 0.5
		bonus += parts[index] * weight
	return minf(Config.DAMAGE_MULT_CAP, 1.0 + bonus)


## Потолок одного удара по боссу. Без живых пластин потолок выше. Доли в config.gd.
static func boss_cap(amount: int, max_hp: int, weak: bool) -> int:
	var frac := Config.BOSS_HIT_CAP_WEAK if weak else Config.BOSS_HIT_CAP
	var limit := maxi(1, int(floor(float(max_hp) * frac)))
	return mini(amount, limit)


## Считает итог удара: щит, броня, голова, пластина, открытая зона, потолки. Списывает здоровье.
static func strike(
	body: Node,
	amount: int,
	travel: Vector3,
	kind: StringName,
	head: bool = false,
) -> int:
	if amount <= 0:
		return 0
	var hp := int(body.get(&"hp"))
	if hp <= 0:
		return 0
	var zone := _zone(body, travel)
	amount = _shield(body, amount, zone, kind)
	if amount <= 0:
		return 0
	var dealt := maxi(1, int(round(float(amount) * resist(_armor(body), kind))))
	if head:
		dealt = maxi(1, int(round(float(dealt) * 1.5)))
	dealt = _plate(body, dealt, zone, kind)
	if dealt <= 0:
		return 0
	if _open(body, zone):
		dealt = maxi(1, int(round(float(dealt) * Config.OPEN_ZONE)))
	if _bossy(body):
		var weak := _int(body, &"plate_front") <= 0 and _int(body, &"plate_side") <= 0
		dealt = boss_cap(dealt, maxi(1, _int(body, &"_max_hp")), weak)
	var cap := _int(body, &"_max_hp")
	# Первое попадание по целому охраняемому телу не убивает сразу: остаётся 1 здоровья.
	if _guarded(body) and cap > 0 and hp == cap and dealt >= hp:
		dealt = hp - 1
	body.set(&"hp", hp - dealt)
	if hp - dealt <= 0 and body.has_method(&"_die"):
		body.call(&"_die")
	return dealt


## Урон горения за этот кадр. Раз в секунду снимает здоровье. Броню режет по resist (доля после брони).
static func burn_tick(body: Node, delta: float) -> void:
	if body.is_in_group(&"covers"):
		return
	if bool(body.get_meta(&"dead", false)):
		return
	var left := float(body.get_meta(&"burn", 0.0))
	if left <= 0.0:
		return
	body.set_meta(&"burn", maxf(0.0, left - delta))
	var lock := float(body.get_meta(&"heal_lock", 0.0))
	if lock > 0.0:
		body.set_meta(&"heal_lock", maxf(0.0, lock - delta))
	var bucket := float(body.get_meta(&"burn_bucket", 0.0)) + delta
	var tick := maxi(1, int(round(float(Config.BURN_DPS) * resist(_armor(body), &"burn"))))
	while bucket >= 1.0 and is_instance_valid(body) and int(body.get(&"hp")) > 0:
		bucket -= 1.0
		var hp_now := int(body.get(&"hp"))
		var next := hp_now - tick
		body.set(&"hp", next)
		if next <= 0:
			body.set(&"hp", 0)
			body.set_meta(&"burn", 0.0)
			if body.has_method(&"_die"):
				body.call(&"_die")
			break
	if is_instance_valid(body):
		body.set_meta(&"burn_bucket", bucket)


## Вешает горение и запрет лечения на цель. Длительности в config.gd.
static func ignite(body: Node) -> void:
	body.set_meta(&"burn", Config.BURN_TIME)
	body.set_meta(&"heal_lock", Config.BURN_HEAL_LOCK)


## Сколько удара съедает щит спереди. Опущенный щит и удар не спереди щит не держат.
static func _shield(body: Node, amount: int, zone: StringName, _kind: StringName) -> int:
	if zone != &"front" or _int(body, &"shield_hp") <= 0:
		return amount
	if body.get(&"shield_raised") == false:
		return amount
	var pool := _int(body, &"shield_hp")
	var soak := mini(pool, amount)
	body.set(&"shield_hp", pool - soak)
	return amount - soak


## Живая пластина груди или бока забирает удар целиком. Остаток в здоровье не идёт.
static func _plate(body: Node, amount: int, zone: StringName, kind: StringName) -> int:
	var field := &""
	if zone == &"front":
		field = &"plate_front"
	elif zone == &"side":
		field = &"plate_side"
	if field == &"" or _int(body, field) <= 0:
		return amount
	var scaled := maxi(1, int(round(float(amount) * plate_factor(kind))))
	var plate := _int(body, field)
	if scaled < plate:
		body.set(field, plate - scaled)
		return 0
	body.set(field, 0)
	if field == &"plate_front":
		body.set(&"front_open", true)
	else:
		body.set(&"side_open", true)
	return 0


## Зона попадания относительно морды цели: грудь, бок или спина.
static func _zone(body: Node, travel: Vector3) -> StringName:
	var spatial := body as Node3D
	if spatial == null:
		return &"front"
	var dir := travel
	if dir.length_squared() <= 0.0001:
		return &"front"
	dir = dir.normalized()
	var facing := -spatial.global_transform.basis.z
	var dot := facing.dot(dir)
	if dot < -Config.SHIELD_BLOCK_DOT:
		return &"front"
	if dot > Config.SHIELD_BLOCK_DOT:
		return &"back"
	return &"side"


## Пластина этой зоны уже сломана: удар по телу идёт с множителем открытой зоны.
static func _open(body: Node, zone: StringName) -> bool:
	if zone == &"front":
		return bool(body.get(&"front_open"))
	if zone == &"side":
		return bool(body.get(&"side_open"))
	return false


## Броня цели. Нет поля — брони нет.
static func _armor(body: Node) -> float:
	var raw: Variant = body.get(&"armor")
	if raw == null:
		return 0.0
	return float(raw)


## Целое поле тела. Нет поля — ноль.
static func _int(body: Node, field: StringName) -> int:
	var raw: Variant = body.get(field)
	if raw == null:
		return 0
	return int(raw)


## Цель — босс или мини-босс: для неё есть потолок одного удара.
static func _bossy(body: Node) -> bool:
	var kind := String(body.get(&"kind"))
	return kind.begins_with("boss") or kind.begins_with("mini")


## С полного здоровья одним ударом не убиваются босс, мини-босс и названные поведения.
static func _guarded(body: Node) -> bool:
	if _bossy(body):
		return true
	var behavior := String(body.get(&"behavior"))
	return (
		behavior == "elite"
		or behavior == "officer"
		or behavior == "heavy"
		or behavior == "commander"
	)
