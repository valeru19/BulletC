## Реликвии, синергии и профили новых стволов. Эффект — короткое имя,
## которое читает узел забега. Цифры силы лежат здесь, не в логике боя.
## Док: docs/DESIGN_BIBLE.md › 5. Оружие; docs/DESIGN_BIBLE.md › 3. Потолки прокачки
extends RefCounted

const Config := preload("res://scripts/data/config.gd")

const ITEMS: Array = [
	{"id": &"spark_round", "name": "Искровой патрон", "text": "Пули оставляют ожог.", "why": "В порох подмешана магниевая крошка.", "rarity": &"common", "tags": [&"fire"], "effect": &"burn", "power": 1},
	{"id": &"hot_primer", "name": "Горячий капсюль", "text": "Выстрел чуть жарче.", "why": "Капсюль вспыхивает дольше нужного.", "rarity": &"common", "tags": [&"fire"], "effect": &"burn", "power": 1},
	{"id": &"magnesium", "name": "Магниевая крошка", "text": "Пули жгутся заметнее.", "why": "Крошка цепляется за оболочку пули.", "rarity": &"common", "tags": [&"fire"], "effect": &"burn", "power": 2},
	{"id": &"soft_lead", "name": "Мягкий свинец", "text": "Пуля глубже входит в строй.", "why": "Мягкий носик не рвётся о первую цель.", "rarity": &"common", "tags": [&"pierce"], "effect": &"pierce", "power": 1},
	{"id": &"long_case", "name": "Длинная гильза", "text": "Ещё одно пробитие.", "why": "Больше пороха, дольше прямой полёт.", "rarity": &"common", "tags": [&"pierce"], "effect": &"pierce", "power": 1},
	{"id": &"oil_spring", "name": "Масляная пружина", "text": "Затвор возвращается быстрее.", "why": "Масло снимает липкость с боевой пружины.", "rarity": &"common", "tags": [&"speed"], "effect": &"reload", "power": 1},
	{"id": &"light_bolt", "name": "Лёгкий затвор", "text": "После убийства шаг легче.", "why": "Затвор из дырявого сплава меньше тянет руки.", "rarity": &"common", "tags": [&"speed"], "effect": &"kill_speed", "power": 1},
	{"id": &"spare_clip", "name": "Запасная обойма", "text": "В магазин влезает больше.", "why": "В подсумке лежит вторая, уже набитая.", "rarity": &"common", "tags": [&"ammo"], "effect": &"mag", "power": 2},
	{"id": &"extra_round", "name": "Лишний патрон", "text": "Магазин чуть длиннее.", "why": "Один патрон всегда досылают сверх счёта.", "rarity": &"common", "tags": [&"ammo"], "effect": &"mag", "power": 1},
	{"id": &"cloth_wrap", "name": "Тряпичный бинт", "text": "Убийство чуть затягивает рану.", "why": "Бинт пропитан самой простой мазью.", "rarity": &"common", "tags": [&"blood"], "effect": &"kill_heal", "power": 4},
	{"id": &"salt_pack", "name": "Солевой пакет", "text": "С смерти врага капает здоровье.", "why": "Соль стягивает порез, пока стреляешь.", "rarity": &"common", "tags": [&"blood"], "effect": &"kill_heal", "power": 2},
	{"id": &"chalk_sight", "name": "Меловой прицел", "text": "Отскок бьёт больнее.", "why": "Мел отмечает грань, от которой пуля прыгает.", "rarity": &"common", "tags": [&"ricochet"], "effect": &"spark", "power": 1},
	{"id": &"bent_sight", "name": "Погнутый целик", "text": "Рикошет оставляет искру.", "why": "Целик смотрит чуть в сторону стены.", "rarity": &"common", "tags": [&"ricochet"], "effect": &"spark", "power": 1},
	{"id": &"cracked_plate", "name": "Треснувшая плита", "text": "Сломанное укрытие даёт пластину.", "why": "Осколок плиты ещё держит удар.", "rarity": &"common", "tags": [&"cover"], "effect": &"cover_plate", "power": 1},
	{"id": &"rag_armor", "name": "Тряпичная броня", "text": "Обломок укрытия закрывает один удар.", "why": "Тряпка набита пылью от бетона.", "rarity": &"common", "tags": [&"cover"], "effect": &"cover_plate", "power": 1},
	{"id": &"loose_powder", "name": "Рассыпанный порох", "text": "Пустой магазин хлопает взрывом.", "why": "Порох сыплется на пол у ног.", "rarity": &"common", "tags": [&"explosion"], "effect": &"empty_blast", "power": 1},
	{"id": &"incendiary", "name": "Зажигательный", "text": "Пули поджигают цель.", "why": "Носик пули набит зажигательным составом.", "rarity": &"rare", "tags": [&"fire"], "effect": &"burn", "power": 2},
	{"id": &"tracer_mix", "name": "Трассер", "text": "Горящий след и лёгкий ожог.", "why": "Смесь светится и липнет к броне.", "rarity": &"rare", "tags": [&"fire", &"ricochet"], "effect": &"burn", "power": 1},
	{"id": &"hollow_point", "name": "Экспансивная", "text": "Пуля раскрывается и проходит дальше.", "why": "Полость в носике рвёт первую преграду.", "rarity": &"rare", "tags": [&"pierce"], "effect": &"pierce", "power": 2},
	{"id": &"match_barrel", "name": "Ствол в размер", "text": "Пробитие и место в магазине.", "why": "Ствол расточен ровно под ваш патрон.", "rarity": &"rare", "tags": [&"pierce", &"ammo"], "effect": &"pierce", "power": 1},
	{"id": &"sprinter", "name": "Бегун", "text": "Убийство на миг ускоряет шаг.", "why": "Подошвы стёрты так, что нога сама несёт.", "rarity": &"rare", "tags": [&"speed"], "effect": &"kill_speed", "power": 2},
	{"id": &"hair_trigger", "name": "Мягкий спуск", "text": "Перезарядка короче.", "why": "Спуск почти не держит шептало.", "rarity": &"rare", "tags": [&"speed"], "effect": &"reload", "power": 2},
	{"id": &"blood_price", "name": "Кровавая цена", "text": "Чужая смерть заметно лечит.", "why": "На прикладе засохшая метка.", "rarity": &"rare", "tags": [&"blood"], "effect": &"kill_heal", "power": 6},
	{"id": &"lucky_case", "name": "Счастливая гильза", "text": "Убийство лечит и помнит обойму.", "why": "Эту гильзу не выкидывают.", "rarity": &"rare", "tags": [&"blood", &"ammo"], "effect": &"kill_heal", "power": 3},
	{"id": &"bounce_plate", "name": "Плита отскока", "text": "Рикошет бьёт вторым жаром.", "why": "Сталь отполирована до зеркала.", "rarity": &"rare", "tags": [&"ricochet"], "effect": &"spark", "power": 2},
	{"id": &"barrel_tap", "name": "Кран бочки", "text": "Пустой магазин рвёт сильнее.", "why": "Кран всегда чуть открыт.", "rarity": &"rare", "tags": [&"explosion"], "effect": &"empty_blast", "power": 2},
	{"id": &"scrap_shield", "name": "Щит из обрезков", "text": "Сломанное укрытие даёт две пластины.", "why": "Обрезки склёпаны на скорую руку.", "rarity": &"rare", "tags": [&"cover"], "effect": &"cover_plate", "power": 2},
	{"id": &"sapper_tooth", "name": "Зуб подрывника", "text": "Смерть подрывника закрывает щитом.", "why": "Зуб ещё пахнет его запалом.", "rarity": &"rare", "tags": [&"blood", &"explosion"], "effect": &"sapper", "power": 15},
	{"id": &"kiln_round", "name": "Печной патрон", "text": "Пули жгутся по-настоящему.", "why": "Состав грели в печи до спекания.", "rarity": &"epic", "tags": [&"fire", &"explosion"], "effect": &"burn", "power": 3},
	{"id": &"chain_spark", "name": "Цепная искра", "text": "Отскок разносит огонь.", "why": "Искра живёт дольше самой пули.", "rarity": &"epic", "tags": [&"ricochet", &"fire"], "effect": &"spark", "power": 2},
	{"id": &"artery", "name": "Артерия", "text": "Чужая кровь почти закрывает рану.", "why": "На ремне узел, который помнит пульс.", "rarity": &"epic", "tags": [&"blood"], "effect": &"kill_heal", "power": 10},
	{"id": &"ghost_load", "name": "Призрачная обойма", "text": "Магазин длинный, шаг после убийства быстрый.", "why": "Патроны легче, чем должны быть.", "rarity": &"epic", "tags": [&"speed", &"ammo"], "effect": &"mag", "power": 3},
	{"id": &"needle", "name": "Игла", "text": "Пуля шьёт строй насквозь.", "why": "Носик сточен в иглу.", "rarity": &"epic", "tags": [&"pierce", &"ricochet"], "effect": &"pierce", "power": 2},
	{"id": &"bomb_pocket", "name": "Карман бомбы", "text": "Пустой магазин — уже взрыв.", "why": "В кармане всегда лежит лишний заряд.", "rarity": &"epic", "tags": [&"explosion"], "effect": &"empty_blast", "power": 3},
	{"id": &"bunker", "name": "Бункер", "text": "Обломки укрытия держат два удара.", "why": "Пыль бетона въелась в куртку.", "rarity": &"epic", "tags": [&"cover", &"explosion"], "effect": &"cover_plate", "power": 2},
	{"id": &"war_drum", "name": "Барабан", "text": "Убийство бросает вперёд.", "why": "Ритм слышен только стрелку.", "rarity": &"epic", "tags": [&"blood", &"speed"], "effect": &"kill_speed", "power": 2},
	{"id": &"blood_pact", "name": "Кровавый договор", "text": "Пули жгутся, сердце меньше.", "why": "Договор нацарапан на гильзе.", "rarity": &"cursed", "tags": [&"curse", &"blood", &"fire"], "effect": &"burn", "power": 2, "curse": &"hp", "curse_power": 25},
	{"id": &"whip", "name": "Кнут", "text": "Вы стреляете больнее, враги быстрее.", "why": "Кнут не отличает своих от чужих.", "rarity": &"cursed", "tags": [&"curse", &"speed"], "effect": &"burn", "power": 2, "curse": &"haste", "curse_power": 1},
	{"id": &"dry_font", "name": "Сухой источник", "text": "Магазин больше, привал не лечит.", "why": "Колодец на этаже высох из-за этой фляги.", "rarity": &"cursed", "tags": [&"curse", &"ammo"], "effect": &"mag", "power": 2, "curse": &"rest", "curse_power": 1},
	{"id": &"glass_heart", "name": "Стеклянное сердце", "text": "Меньше здоровья, больше пластин с укрытий.", "why": "Сердце звенит, когда рядом ломается бетон.", "rarity": &"cursed", "tags": [&"curse", &"cover"], "effect": &"cover_plate", "power": 2, "curse": &"hp", "curse_power": 15},
	{"id": &"hungry_barrel", "name": "Голодная бочка", "text": "Пустой магазин взрывается, враги спешат.", "why": "Бочка пьёт темп чужих шагов.", "rarity": &"cursed", "tags": [&"curse", &"explosion"], "effect": &"empty_blast", "power": 2, "curse": &"haste", "curse_power": 1},
	{"id": &"oath", "name": "Клятва", "text": "Пуля пробивает дальше, привал молчит.", "why": "Клятва не оставляет воды на отдых.", "rarity": &"cursed", "tags": [&"curse", &"pierce"], "effect": &"pierce", "power": 2, "curse": &"rest", "curse_power": 1},
]

const SYNERGIES: Array = [
	{"id": &"sparks", "name": "Искры в бочках", "line": "Огонь и взрыв шире рвут бочки.", "need": {"fire": 1, "explosion": 1}},
	{"id": &"hot_bounce", "name": "Горячий отскок", "line": "Рикошет тоже жжёт.", "need": {"ricochet": 1, "fire": 1}},
	{"id": &"thick_blood", "name": "Густая кровь", "line": "Лечение с убийства удвоено.", "need": {"blood": 2}},
	{"id": &"light_mag", "name": "Лёгкий магазин", "line": "На перезарядке шаг ещё легче.", "need": {"speed": 1, "ammo": 1}},
	{"id": &"dry_mag", "name": "Сухой хлопок", "line": "Взрыв пустого магазина сильнее.", "need": {"explosion": 2}},
	{"id": &"long_bounce", "name": "Длинный отскок", "line": "Пробитие и рикошет дают ещё одну цель.", "need": {"pierce": 1, "ricochet": 1}},
	{"id": &"rubble", "name": "Обломки", "line": "Сломанное укрытие взрывается.", "need": {"cover": 1, "explosion": 1}},
	{"id": &"blood_due", "name": "Плата кровью", "line": "Проклятие добавляет урон и запрещает лечение с трупов.", "need": {"curse": 1, "blood": 1}},
	{"id": &"hot_feet", "name": "Горячие ноги", "line": "Огонь дольше держит ускорение.", "need": {"speed": 1, "fire": 1}},
	{"id": &"heavy_mag", "name": "Тяжёлая обойма", "line": "Патроны и пробитие бьют на единицу больнее.", "need": {"ammo": 1, "pierce": 1}},
]

const KITS: Array = [
	{"name": "Стрелок", "weapon": &"rifle", "relic": &"spark_round", "blurb": "Винтовка и искровой патрон"},
	{"name": "Окоп", "weapon": &"shotgun", "relic": &"loose_powder", "blurb": "Дробовик и рассыпанный порох"},
	{"name": "Очередь", "weapon": &"smg", "relic": &"light_bolt", "blurb": "Пистолет-пулемёт и лёгкий затвор"},
]

## Этап 33: восемь стволов. id "rifle" остаётся штурмовой (см. slot()), чтобы старый сейв
## не терял основной слот. "sniper" здесь — снайперская винтовка игрока, не враг-снайпер.
const GUNS: Dictionary = {
	&"smg": {"name": "Пистолет-пулемёт", "hold": true, "mag": 30, "reserve": 150, "interval": 0.08, "reload": 1.7, "fast": 0.8, "long": 1.7, "style": &"mag", "damage": 6, "ap_damage": 5, "fire_damage": 5, "pierce": 2, "ap_box": 30, "fire_box": 30, "bullet_speed": 32.0, "ap": false, "color": Color(0.55, 0.95, 0.55), "size": Vector3(0.07, 0.08, 0.55), "falloff_start": 5.0, "falloff_end": 14.0, "falloff_min": 0.35},
	&"revolver": {"name": "Револьвер", "hold": false, "mag": 6, "reserve": 36, "interval": 0.40, "reload": 1.5, "fast": 0.9, "long": 1.5, "style": &"batch", "damage": 18, "ap_damage": 15, "fire_damage": 14, "pierce": 1, "ap_box": 12, "fire_box": 12, "bullet_speed": 34.0, "ap": false, "color": Color(0.82, 0.84, 0.9), "size": Vector3(0.1, 0.1, 0.42), "falloff_start": 8.0, "falloff_end": 22.0, "falloff_min": 0.5},
	&"dmr": {"name": "Марксман", "hold": false, "mag": 10, "reserve": 60, "interval": 0.38, "reload": 2.0, "fast": 1.0, "long": 2.0, "style": &"mag", "damage": 38, "ap_damage": 32, "fire_damage": 28, "pierce": 3, "ricochet": 1, "ap_box": 10, "fire_box": 10, "bullet_speed": 46.0, "ap": false, "head": true, "color": Color(0.45, 0.62, 0.95), "size": Vector3(0.08, 0.09, 0.95), "falloff_start": 30.0, "falloff_end": 70.0, "falloff_min": 0.8},
	&"sniper": {"name": "Снайперская", "hold": false, "mag": 4, "reserve": 24, "interval": 1.4, "reload": 2.4, "fast": 1.2, "long": 2.4, "style": &"mag", "damage": 120, "ap_damage": 105, "fire_damage": 90, "pierce": 4, "ricochet": 1, "ap_box": 5, "fire_box": 5, "bullet_speed": 70.0, "ap": false, "head": true, "color": Color(0.35, 0.4, 0.55), "size": Vector3(0.08, 0.09, 1.15), "falloff_start": 40.0, "falloff_end": 80.0, "falloff_min": 0.85},
	&"machine_gun": {"name": "Пулемёт", "hold": true, "mag": 100, "reserve": 200, "interval": 0.09, "spool": 0.4, "spool_interval": 0.14, "reload": 4.5, "fast": 2.0, "long": 4.5, "style": &"mag", "damage": 9, "ap_damage": 8, "fire_damage": 7, "pierce": 2, "ap_box": 50, "fire_box": 50, "suppress": 0.2, "suppress_time": 0.4, "bullet_speed": 32.0, "ap": false, "color": Color(0.3, 0.5, 0.32), "size": Vector3(0.09, 0.1, 0.85), "falloff_start": 12.0, "falloff_end": 35.0, "falloff_min": 0.55},
	&"launcher": {"name": "Гранатомёт", "hold": false, "mag": 2, "reserve": 8, "interval": 0.6, "reload": 1.8, "fast": 1.0, "long": 1.8, "style": &"lob", "damage": 90, "fire_box": 4, "bullet_speed": 18.0, "ap": false, "color": Color(0.95, 0.35, 0.15), "size": Vector3(0.16, 0.16, 0.7), "range": 25.0, "radius": 4.0, "cover": 120, "self_damage": 40},
}


## Карточка реликвии.
static func item(id: StringName) -> Dictionary:
	for row: Dictionary in ITEMS:
		if StringName(row["id"]) == id:
			return row
	return {}


## Карточка ствола: урон, магазин, цвет, класс.
static func gun(id: StringName) -> Dictionary:
	return GUNS.get(id, {})


## Slotted guns share one reload profile. Этап 26, правило 0.2: тип патрона зашит в ствол
## (поле "kind"), а не в способ перезарядки R. "fast"/"long" — только тайминги, не буквы.
## У дробовика своё старое правило (мешаный тип по способу перезарядки) остаётся без изменений.
static func slot(id: StringName) -> Dictionary:
	if id == &"rifle":
		return {
			"feed": &"batch",
			"kind": &"raw",
			"fast": Config.RIFLE_FAST_TIME,
			"long": Config.RELOAD_TIME,
			"hold": true,
			"interval": Config.FIRE_INTERVAL,
			"single": Config.RIFLE_SINGLE_INTERVAL,
			"damage": Config.AP_DAMAGE,
			"ap_damage": 9,
			"fire_damage": 8,
			"pierce": 2,
			"ricochet": 1,
			"ap_box": 30,
			"fire_box": 30,
			"bullet_speed": Config.BULLET_SPEED,
			"shop_reload": true,
			"falloff_start": 15.0,
			"falloff_end": 40.0,
			"falloff_min": 0.6,
		}
	if id == &"shotgun":
		return {
			"feed": &"shell",
			"kind": &"mixed",
			"fast": Config.SHOTGUN_SHELL_TIME * Config.SHOTGUN_FAST_SHELL_SCALE,
			"long": Config.SHOTGUN_SHELL_TIME,
			"hold": false,
			"interval": Config.SHOTGUN_FIRE_INTERVAL,
			"damage": Config.SHOTGUN_AP_DAMAGE,
			"ap_damage": Config.SHOTGUN_AP_DAMAGE,
			"fire_damage": Config.SHOTGUN_FIRE_DAMAGE,
			"pierce": 1,
			"ap_box": 8,
			"fire_box": 8,
			"bullet_speed": Config.BULLET_SPEED,
			"shop_reload": false,
			"falloff_start": 3.0,
			"falloff_end": 10.0,
			"falloff_min": 0.15,
		}
	var row: Dictionary = gun(id)
	if row.is_empty():
		return row
	var copy := row.duplicate()
	copy["feed"] = &"batch"
	copy["kind"] = &"ap" if bool(row.get("ap", false)) else &"raw"
	copy["fast"] = float(row.get("fast", row.get("reload", 1.0)))
	copy["long"] = float(row.get("long", row.get("reload", 1.0)))
	copy["shop_reload"] = false
	return copy


## Имя ствола на экране. id rifle — штурмовая.
static func gun_name(id: StringName) -> String:
	if id == &"rifle":
		return "Штурмовая винтовка"
	if id == &"shotgun":
		return "Дробовик"
	var row := gun(id)
	return String(row.get("name", "Ствол"))


## Отдача и разброс ствола.
static func feel(id: StringName) -> Dictionary:
	return FEEL.get(id, FEEL[&"rifle"])


## Этап 33: веса и разброс по карточкам. "на ходу ×N" — добавка к разбросу за секунду хода.
const FEEL := {
	&"rifle": {
		"spread_step": 0.01, "spread_move": 0.015, "spread_recover": 0.2, "spread_max": 0.08,
		"recoil": 0.04, "turn": 14.0, "walk": 0.92, "draw": 0.25, "ready": 0.0,
		"kick": 0.08, "kick_time": 0.08, "shake": 0.04, "cam": 0.03, "stop": 0.04,
	},
	&"smg": {
		"spread_step": 0.018, "spread_move": 0.024, "spread_recover": 0.11, "spread_max": 0.12,
		"recoil": 0.015, "turn": 22.0, "walk": 1.0, "draw": 0.1, "ready": 0.0,
		"kick": 0.04, "kick_time": 0.05, "shake": 0.02, "cam": 0.016, "stop": 0.03,
	},
	&"shotgun": {
		"spread_step": 0.0, "spread_move": 0.0, "spread_recover": 0.05, "spread_max": 0.13,
		"recoil": 0.12, "turn": 9.0, "walk": 0.88, "draw": 0.28, "ready": 0.0,
		"kick": 0.16, "kick_time": 0.12, "shake": 0.08, "cam": 0.06, "stop": 0.055,
	},
	&"revolver": {
		"spread_step": 0.008, "spread_move": 0.014, "spread_recover": 0.08, "spread_max": 0.05,
		"recoil": 0.07, "turn": 12.0, "walk": 0.95, "draw": 0.2, "ready": 0.0,
		"kick": 0.1, "kick_time": 0.1, "shake": 0.05, "cam": 0.04, "stop": 0.045,
	},
	&"dmr": {
		"spread_step": 0.004, "spread_move": 0.02, "spread_recover": 0.16, "spread_max": 0.04,
		"recoil": 0.1, "turn": 8.0, "walk": 0.88, "draw": 0.3, "ready": 0.0,
		"kick": 0.14, "kick_time": 0.12, "shake": 0.06, "cam": 0.05, "stop": 0.05,
	},
	&"sniper": {
		"spread_step": 0.0, "spread_move": 0.03, "spread_recover": 0.2, "spread_max": 0.03,
		"recoil": 0.2, "turn": 5.5, "walk": 0.82, "draw": 0.4, "ready": 0.15,
		"kick": 0.24, "kick_time": 0.18, "shake": 0.12, "cam": 0.1, "stop": 0.07,
	},
	&"machine_gun": {
		"spread_step": 0.02, "spread_move": 0.02, "spread_recover": 0.09, "spread_max": 0.14,
		"recoil": 0.05, "turn": 7.0, "walk": 0.78, "draw": 0.5, "ready": 0.0,
		"kick": 0.05, "kick_time": 0.06, "shake": 0.03, "cam": 0.025, "stop": 0.04,
	},
	&"launcher": {
		"spread_step": 0.0, "spread_move": 0.0, "spread_recover": 0.2, "spread_max": 0.03,
		"recoil": 0.1, "turn": 8.0, "walk": 0.86, "draw": 0.3, "ready": 0.0,
		"kick": 0.12, "kick_time": 0.12, "shake": 0.16, "cam": 0.1, "stop": 0.06,
	},
}


## Подпись редкости предмета.
static func rarity_name(rarity: StringName) -> String:
	match rarity:
		&"common":
			return "обычная"
		&"rare":
			return "редкая"
		&"epic":
			return "эпическая"
		&"cursed":
			return "проклятая"
	return ""
