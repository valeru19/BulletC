## Карточки стволов (урон, обойма, отдача) и каталог снаряжения. Боевые эффекты предметов выключены.
## Числа силы здесь, не в weapon.gd. Штурмовая в сейве — ключ rifle.
## Док: docs/DESIGN_BIBLE.md › 5. Оружие; docs/DESIGN_BIBLE.md › 3. Потолки прокачки
extends RefCounted

## Числа стволов и потолков.
const Config := preload("res://scripts/data/config.gd")
## Имена и редкость на экране.
const Text := preload("res://scripts/data/text_ru.gd")

## Карточки снаряжения. Боевые эффекты выключены, каталог остаётся для досье.
const ITEMS: Array = [
	## Зажигательный состав: слабый ожог.
	{
		"id": &"spark_round",
		"name": "Зажигательный состав",
		"text": "",
		"why": "",
		"rarity": &"common",
		"effect": &"burn",
		"power": 1,
	},
	## Зажигательная насадка: сильнее ожог.
	{
		"id": &"incendiary",
		"name": "Зажигательная насадка",
		"text": "",
		"why": "",
		"rarity": &"rare",
		"effect": &"burn",
		"power": 2,
	},
	## Бронебойный сердечник: слабое пробитие.
	{
		"id": &"soft_lead",
		"name": "Бронебойный сердечник",
		"text": "",
		"why": "",
		"rarity": &"common",
		"effect": &"pierce",
		"power": 1,
	},
	## Экспансивный патрон: сильнее пробитие.
	{
		"id": &"hollow_point",
		"name": "Экспансивный патрон",
		"text": "",
		"why": "",
		"rarity": &"rare",
		"effect": &"pierce",
		"power": 2,
	},
	## Масло затвора: чуть быстрее перезарядка.
	{
		"id": &"oil_spring",
		"name": "Масло затвора",
		"text": "",
		"why": "",
		"rarity": &"common",
		"effect": &"reload",
		"power": 1,
	},
	## Облегчённый спуск: сильнее ускоряет перезарядку.
	{
		"id": &"hair_trigger",
		"name": "Облегчённый спуск",
		"text": "",
		"why": "",
		"rarity": &"rare",
		"effect": &"reload",
		"power": 2,
	},
	## Облегчённый затвор: короткий рывок скорости после уничтожения.
	{
		"id": &"light_bolt",
		"name": "Облегчённый затвор",
		"text": "",
		"why": "",
		"rarity": &"common",
		"effect": &"kill_speed",
		"power": 1,
	},
	## Беговые подмётки: сильнее рывок скорости после уничтожения.
	{
		"id": &"sprinter",
		"name": "Беговые подмётки",
		"text": "",
		"why": "",
		"rarity": &"rare",
		"effect": &"kill_speed",
		"power": 2,
	},
	## Дополнительный патрон: плюс один к обойме.
	{
		"id": &"extra_round",
		"name": "Дополнительный патрон",
		"text": "",
		"why": "",
		"rarity": &"common",
		"effect": &"mag",
		"power": 1,
	},
	## Запасная обойма: плюс два к обойме.
	{
		"id": &"spare_clip",
		"name": "Запасная обойма",
		"text": "",
		"why": "",
		"rarity": &"common",
		"effect": &"mag",
		"power": 2,
	},
	## Полевой бинт: малое лечение за уничтожение.
	{
		"id": &"salt_pack",
		"name": "Полевой бинт",
		"text": "",
		"why": "",
		"rarity": &"common",
		"effect": &"kill_heal",
		"power": 2,
	},
	## Полевая аптечка: большее лечение за уничтожение.
	{
		"id": &"blood_price",
		"name": "Полевая аптечка",
		"text": "",
		"why": "",
		"rarity": &"rare",
		"effect": &"kill_heal",
		"power": 6,
	},
	## Трофейная гильза: среднее лечение за уничтожение.
	{
		"id": &"lucky_case",
		"name": "Трофейная гильза",
		"text": "",
		"why": "",
		"rarity": &"rare",
		"effect": &"kill_heal",
		"power": 3,
	},
	## Метка рикошета: слабый урон рикошета.
	{
		"id": &"chalk_sight",
		"name": "Метка рикошета",
		"text": "",
		"why": "",
		"rarity": &"common",
		"effect": &"spark",
		"power": 1,
	},
	## Плита рикошета: сильнее урон рикошета.
	{
		"id": &"bounce_plate",
		"name": "Плита рикошета",
		"text": "",
		"why": "",
		"rarity": &"rare",
		"effect": &"spark",
		"power": 2,
	},
	## Бронепластина: одна пластина с укрытия.
	{
		"id": &"cracked_plate",
		"name": "Бронепластина",
		"text": "",
		"why": "",
		"rarity": &"common",
		"effect": &"cover_plate",
		"power": 1,
	},
	## Составной щит: две пластины с укрытия.
	{
		"id": &"scrap_shield",
		"name": "Составной щит",
		"text": "",
		"why": "",
		"rarity": &"rare",
		"effect": &"cover_plate",
		"power": 2,
	},
	## Запасной заряд: слабый взрыв при пустом стволе.
	{
		"id": &"loose_powder",
		"name": "Запасной заряд",
		"text": "",
		"why": "",
		"rarity": &"common",
		"effect": &"empty_blast",
		"power": 1,
	},
	## Усиленный заряд: сильнее взрыв при пустом стволе.
	{
		"id": &"barrel_tap",
		"name": "Усиленный заряд",
		"text": "",
		"why": "",
		"rarity": &"rare",
		"effect": &"empty_blast",
		"power": 2,
	},
	## Трофей подрывника: щит после уничтожения подрывника.
	{
		"id": &"sapper_tooth",
		"name": "Трофей подрывника",
		"text": "",
		"why": "",
		"rarity": &"rare",
		"effect": &"sapper",
		"power": 15,
	},
	## Расширенный боезапас: плюс три к обойме.
	{
		"id": &"ghost_load",
		"name": "Расширенный боезапас",
		"text": "",
		"why": "",
		"rarity": &"epic",
		"effect": &"mag",
		"power": 3,
	},
]

## Стартовое оружие на экране новой операции.
const KITS: Array = [
	## Только револьвер. Счёт в конце выше.
	{
		"name": "Без второго оружия",
		"weapon": &"",
		"role": "Только револьвер.",
		"score_mult": true,
	},
	## Пистолет-пулемёт: ближний бой, частый огонь, слабо против брони.
	{
		"name": "Пистолет-пулемёт",
		"weapon": &"smg",
		"role": "Ближний бой. Высокая скорострельность. Слабое против брони.",
	},
	## Штурмовая винтовка: средняя дистанция, три режима огня.
	{
		"name": "Штурмовая винтовка",
		"weapon": &"rifle",
		"role": "Универсальное. Средняя дистанция. Слабое против брони.",
	},
	## Дробовик: ближний бой, дробь, слабеет с дистанцией.
	{
		"name": "Дробовик",
		"weapon": &"shotgun",
		"role": "Ближний бой. Высокий урон. Неэффективен на дистанции.",
	},
	## Полуавтоматическая снайперская винтовка: средняя и дальняя дистанция.
	{
		"name": "Полуавтоматическая снайперская винтовка",
		"weapon": &"dmr",
		"role": "Средняя и дальняя дистанция. Точный урон. Слабое вблизи.",
	},
	## Снайперская винтовка: дальний тяжёлый выстрел, долгая перезарядка.
	{
		"name": "Снайперская винтовка",
		"weapon": &"sniper_rifle",
		"role": "Дальняя дистанция. Максимальный урон за выстрел. Долгая перезарядка.",
	},
	## Пулемёт: подавление, большая лента, медленная смена и перезарядка.
	{
		"name": "Пулемёт",
		"weapon": &"machine_gun",
		"role": "Подавление. Большой боезапас. Тяжёлый. Медленная перезарядка.",
	},
	## Гранатомёт: площадной взрыв, опасен вблизи, малый запас.
	{
		"name": "Гранатомёт",
		"weapon": &"launcher",
		"role": "Площадной урон. Опасен вблизи. Малый боезапас.",
	},
]


## Стартовый запас ствола. Числа те же, что поле запаса.
static func reserve_start(id: StringName) -> int:
	if id == &"rifle":
		return Config.START_RESERVE
	if id == &"shotgun":
		return Config.SHOTGUN_RESERVE
	return int(gun(id).get("reserve", 0))


## Этап 33: восемь стволов. Ключ "rifle" остаётся штурмовой (см. slot()), чтобы старый сейв
## не терял основной слот. Снайперская игрока — "sniper_rifle"; "sniper" в сейве читается как она.
const GUNS: Dictionary = {
	## Пистолет-пулемёт: удержание огня, частые слабые пули, ранний спад урона.
	&"smg": {
		"name": "Пистолет-пулемёт",
		"hold": true,
		"mag": 30,
		"reserve": 150,
		"interval": 0.08,
		"reload": 1.7,
		"fast": 0.8,
		"long": 1.7,
		"style": &"mag",
		"damage": 6,
		"ap_damage": 5,
		"fire_damage": 5,
		"pierce": 2,
		"ap_box": 35,
		"fire_box": 35,
		"bullet_speed": 32.0,
		"ap": false,
		"color": Color(0.55, 0.95, 0.55),
		"size": Vector3(0.07, 0.08, 0.55),
		"falloff_start": 5.0,
		"falloff_end": 20.0,
		"falloff_min": 0.45,
	},
	## Револьвер: одиночный огонь, высокий урон за выстрел, малый барабан.
	&"revolver": {
		"name": "Револьвер",
		"hold": false,
		"mag": 8,
		"reserve": 36,
		"interval": 0.40,
		"reload": 1.5,
		"fast": 0.9,
		"long": 1.5,
		"style": &"batch",
		"damage": 22,
		"ap_damage": 15,
		"fire_damage": 14,
		"pierce": 1,
		"ap_box": 14,
		"fire_box": 14,
		"bullet_speed": 34.0,
		"ap": false,
		"color": Color(0.82, 0.84, 0.9),
		"size": Vector3(0.1, 0.1, 0.42),
		"falloff_start": 8.0,
		"falloff_end": 22.0,
		"falloff_min": 0.5,
	},
	## Полуавтоматическая снайперская винтовка: точный урон, слабее вблизи, есть голова.
	&"dmr": {
		"name": "Полуавтоматическая снайперская винтовка",
		"hold": false,
		"mag": 10,
		"reserve": 60,
		"interval": 0.38,
		"reload": 2.0,
		"fast": 1.0,
		"long": 2.0,
		"style": &"mag",
		"damage": 38,
		"ap_damage": 32,
		"fire_damage": 28,
		"pierce": 3,
		"ricochet": 1,
		"ap_box": 12,
		"fire_box": 12,
		"bullet_speed": 46.0,
		"ap": false,
		"head": true,
		"close_range": 10.0,
		"close_mult": 0.7,
		"color": Color(0.45, 0.62, 0.95),
		"size": Vector3(0.08, 0.09, 0.95),
		"falloff_start": 30.0,
		"falloff_end": 70.0,
		"falloff_min": 0.8,
	},
	## Снайперская винтовка: самый тяжёлый выстрел, малая обойма, долгий цикл.
	&"sniper_rifle": {
		"name": "Снайперская винтовка",
		"hold": false,
		"mag": 4,
		"reserve": 24,
		"interval": 1.4,
		"reload": 2.4,
		"fast": 1.2,
		"long": 2.4,
		"style": &"mag",
		"damage": 120,
		"ap_damage": 105,
		"fire_damage": 90,
		"pierce": 4,
		"ricochet": 1,
		"ap_box": 6,
		"fire_box": 6,
		"bullet_speed": 70.0,
		"ap": false,
		"head": true,
		"color": Color(0.35, 0.4, 0.55),
		"size": Vector3(0.08, 0.09, 1.15),
		"falloff_start": 40.0,
		"falloff_end": 80.0,
		"falloff_min": 0.85,
	},
	## Пулемёт: разгон ствола, подавление, большая лента, долгая перезарядка.
	&"machine_gun": {
		"name": "Пулемёт",
		"hold": true,
		"mag": 100,
		"reserve": 200,
		"interval": 0.09,
		"spool": 0.4,
		"spool_interval": 0.14,
		"reload": 4.5,
		"fast": 2.0,
		"long": 4.5,
		"style": &"mag",
		"damage": 10,
		"ap_damage": 8,
		"fire_damage": 7,
		"pierce": 2,
		"ap_box": 58,
		"fire_box": 58,
		"suppress": 0.2,
		"suppress_time": 0.4,
		"bullet_speed": 32.0,
		"ap": false,
		"color": Color(0.3, 0.5, 0.32),
		"size": Vector3(0.09, 0.1, 0.85),
		"falloff_start": 12.0,
		"falloff_end": 35.0,
		"falloff_min": 0.55,
	},
	## Гранатомёт: навесная граната, радиус взрыва, самоурон вблизи.
	&"launcher": {
		"name": "Гранатомёт",
		"hold": false,
		"mag": 2,
		"reserve": 8,
		"interval": 0.6,
		"reload": 1.8,
		"fast": 1.0,
		"long": 1.8,
		"style": &"lob",
		"damage": 90,
		"fire_box": 5,
		"bullet_speed": 18.0,
		"ap": false,
		"color": Color(0.95, 0.35, 0.15),
		"size": Vector3(0.16, 0.16, 0.7),
		"range": 25.0,
		"radius": 4.0,
		"cover": 120,
		"self_damage": 40,
	},
}


## Карточка каталога. В бою не применяется.
static func item(id: StringName) -> Dictionary:
	for row: Dictionary in ITEMS:
		if StringName(row["id"]) == id:
			return row
	return { }


## Ключ ствола игрока. Старый сейв "sniper" — снайперская игрока, не враг.
static func live_id(id: StringName) -> StringName:
	if id == &"sniper":
		return &"sniper_rifle"
	return id


## В файл сейва пишется "sniper", в бою живёт "sniper_rifle".
static func save_id(id: StringName) -> StringName:
	if live_id(id) == &"sniper_rifle":
		return &"sniper"
	return live_id(id)


## Карточка ствола: урон, обойма, цвет, класс.
static func gun(id: StringName) -> Dictionary:
	return GUNS.get(live_id(id), { })


## Профиль перезарядки слотового ствола. Тип патрона зашит в ствол
## (поле "kind"), а не в способ перезарядки R. "fast"/"long" — только длительности, не буквы.
## У дробовика своё старое правило (мешаный тип по способу перезарядки) остаётся без изменений.
static func slot(id: StringName) -> Dictionary:
	## Штурмовая винтовка: три режима огня, числа в config, карточки нет в GUNS.
	if id == &"rifle":
		return {
			"feed": &"batch",
			"kind": &"raw",
			"fast": Config.RIFLE_FAST_TIME,
			"long": Config.RELOAD_TIME,
			"hold": true,
			"interval": Config.FIRE_INTERVAL,
			"single": Config.RIFLE_SINGLE_INTERVAL,
			"burst": Config.RIFLE_BURST_COUNT,
			"burst_interval": Config.RIFLE_BURST_INTERVAL,
			"burst_tail": Config.RIFLE_BURST_TAIL,
			"damage": Config.AP_DAMAGE,
			"ap_damage": 9,
			"fire_damage": 8,
			"pierce": 2,
			"ricochet": 1,
			"ap_box": 35,
			"fire_box": 35,
			"bullet_speed": Config.BULLET_SPEED,
			"shop_reload": true,
			"falloff_start": 15.0,
			"falloff_end": 40.0,
			"falloff_min": 0.6,
		}
	## Дробовик: гильзы по одной, мешаный тип, дробь, карточки нет в GUNS.
	if id == &"shotgun":
		return {
			"feed": &"shell",
			"kind": &"mixed",
			"fast": Config.SHOTGUN_FAST_SHELL_TIME,
			"long": Config.SHOTGUN_SHELL_TIME,
			"hold": false,
			"interval": Config.SHOTGUN_FIRE_INTERVAL,
			"damage": Config.SHOTGUN_AP_DAMAGE,
			"ap_damage": Config.SHOTGUN_AP_DAMAGE,
			"fire_damage": Config.SHOTGUN_FIRE_DAMAGE,
			"pierce": 1,
			"ap_box": 9,
			"fire_box": 9,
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
	copy["id"] = live_id(id)
	copy["feed"] = &"batch"
	copy["kind"] = &"ap" if bool(row.get("ap", false)) else &"raw"
	copy["fast"] = float(row.get("fast", row.get("reload", 1.0)))
	copy["long"] = float(row.get("long", row.get("reload", 1.0)))
	copy["shop_reload"] = false
	return copy


## Имя ствола на экране. Ключ rifle — штурмовая.
static func gun_name(id: StringName) -> String:
	return Text.gun_full(id)


## Отдача и разброс ствола.
static func feel(id: StringName) -> Dictionary:
	return FEEL.get(live_id(id), FEEL[&"rifle"])


## Этап 33: веса и разброс по карточкам. "на ходу ×N" — добавка к разбросу за секунду хода.
const FEEL := {
	## Отдача и разброс штурмовой винтовки.
	&"rifle": {
		"spread_step": 0.012,
		"spread_move": 0.016,
		"spread_recover": 0.18,
		"spread_max": 0.08,
		"recoil": 0.045,
		"turn": 14.0,
		"walk": 0.92,
		"draw": 0.25,
		"ready": 0.0,
		"kick": 0.09,
		"kick_time": 0.08,
		"shake": 0.035,
		"cam": 0.028,
		"stop": 0.04,
	},
	## Отдача и разброс пистолета-пулемёта.
	&"smg": {
		"spread_step": 0.014,
		"spread_move": 0.022,
		"spread_recover": 0.18,
		"spread_max": 0.10,
		"recoil": 0.012,
		"turn": 24.0,
		"walk": 1.0,
		"draw": 0.1,
		"ready": 0.0,
		"kick": 0.035,
		"kick_time": 0.05,
		"shake": 0.016,
		"cam": 0.012,
		"stop": 0.025,
	},
	## Отдача и разброс дробовика.
	&"shotgun": {
		"spread_step": 0.0,
		"spread_move": 0.0,
		"spread_recover": 0.05,
		"spread_max": 0.13,
		"recoil": 0.14,
		"turn": 9.0,
		"walk": 0.88,
		"draw": 0.28,
		"ready": 0.0,
		"kick": 0.18,
		"kick_time": 0.12,
		"shake": 0.05,
		"cam": 0.035,
		"stop": 0.055,
	},
	## Отдача и разброс револьвера.
	&"revolver": {
		"spread_step": 0.01,
		"spread_move": 0.016,
		"spread_recover": 0.09,
		"spread_max": 0.05,
		"recoil": 0.09,
		"turn": 13.0,
		"walk": 0.95,
		"draw": 0.2,
		"ready": 0.0,
		"kick": 0.12,
		"kick_time": 0.1,
		"shake": 0.045,
		"cam": 0.035,
		"stop": 0.045,
	},
	## Отдача и разброс полуавтоматической снайперской винтовки.
	&"dmr": {
		"spread_step": 0.005,
		"spread_move": 0.022,
		"spread_recover": 0.16,
		"spread_max": 0.04,
		"recoil": 0.11,
		"turn": 8.0,
		"walk": 0.88,
		"draw": 0.3,
		"ready": 0.0,
		"kick": 0.15,
		"kick_time": 0.12,
		"shake": 0.055,
		"cam": 0.045,
		"stop": 0.05,
	},
	## Отдача и разброс снайперской винтовки.
	&"sniper_rifle": {
		"spread_step": 0.0,
		"spread_move": 0.05,
		"spread_recover": 0.2,
		"spread_max": 0.03,
		"recoil": 0.22,
		"turn": 5.5,
		"walk": 0.82,
		"draw": 0.5,
		"ready": 0.15,
		"kick": 0.26,
		"kick_time": 0.18,
		"shake": 0.11,
		"cam": 0.09,
		"stop": 0.07,
	},
	## Отдача и разброс пулемёта.
	&"machine_gun": {
		"spread_step": 0.016,
		"spread_move": 0.028,
		"spread_recover": 0.08,
		"spread_max": 0.14,
		"recoil": 0.04,
		"turn": 7.0,
		"walk": 0.78,
		"draw": 0.5,
		"ready": 0.0,
		"kick": 0.035,
		"kick_time": 0.05,
		"shake": 0.016,
		"cam": 0.012,
		"stop": 0.03,
	},
	## Отдача и разброс гранатомёта.
	&"launcher": {
		"spread_step": 0.0,
		"spread_move": 0.0,
		"spread_recover": 0.2,
		"spread_max": 0.03,
		"recoil": 0.12,
		"turn": 8.0,
		"walk": 0.86,
		"draw": 0.3,
		"ready": 0.0,
		"kick": 0.14,
		"kick_time": 0.12,
		"shake": 0.12,
		"cam": 0.08,
		"stop": 0.06,
	},
}


## Подпись редкости предмета.
static func rarity_name(rarity: StringName) -> String:
	return Text.rarity_name(rarity)
