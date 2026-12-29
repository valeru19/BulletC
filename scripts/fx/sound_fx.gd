## Процедурные звуки боя кроме выстрела героя: перезарядка, щелчок пустой обоймы, удар, рикошет, взрыв, выстрел врага, гул луча.
## Не играет сам и не трогает урон. sound.gd (узел звука) берёт готовый буфер и ставит громкость и стену.
## Док: docs/WEAPONS.md › Звук боя
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")

## Стволы, для которых собирают звук перезарядки.
const GUNS: Array[StringName] = [
	&"revolver", &"smg", &"rifle", &"shotgun", &"dmr", &"sniper_rifle", &"machine_gun", &"launcher",
]
## Материалы удара, для которых собирают тембр.
const HITS: Array[StringName] = [
	&"flesh", &"head", &"armor", &"shield", &"wood", &"metal", &"concrete", &"gas", &"block",
]
## Источники взрыва, для которых собирают тембр.
const BLASTS: Array[StringName] = [&"grenade", &"he", &"shrap", &"barrel", &"gas"]
## Роли противника и луч командира, для которых собирают выстрел.
const FOES: Array[StringName] = [
	&"shooter", &"sniper", &"grenadier", &"heavy", &"elite", &"officer", &"medic", &"beam",
]

## Готовые буферы по ключу вид|материал|источник.
var _cache: Dictionary = { }
## Кэш уже собран: повторный warm ничего не считает.
var _ready: bool = false
## Сколько раз собирали новый шум.
var _builds: int = 0


## Собирает все базы на старте. Повторный вызов ничего не считает.
func warm() -> void:
	if _ready:
		return
	_builds = 0
	for gun: StringName in GUNS:
		_store(&"reload", gun, &"short")
		_store(&"reload", gun, &"long")
		_store(&"reload", gun, &"step")
		_store(&"reload", gun, &"end")
		_store(&"reload", gun, &"cancel")
	_store(&"dry", &"", &"")
	_store(&"ricochet", &"metal", &"ap")
	for hit: StringName in HITS:
		_store(&"hit", hit, &"")
	for blast: StringName in BLASTS:
		_store(&"blast", blast, &"")
	for foe: StringName in FOES:
		_store(&"shot", foe, &"")
	_ready = true


## Сколько раз собирали новый шум. Проверка смотрит, что событие кэш не растит.
func builds() -> int:
	return _builds


## Базовый буфер без стены и дистанции. Нет ключа — щелчок пустой обоймы.
func base(kind: StringName, material: StringName = &"", source: StringName = &"") -> PackedFloat32Array:
	warm()
	var id := _key(kind, material, source)
	if _cache.has(id):
		return _cache[id]
	return _cache[_key(&"dry", &"", &"")]


## Копия базы со стеной и дистанцией. Шум заново не собирает.
func render(
	kind: StringName,
	material: StringName = &"",
	source: StringName = &"",
	wall: bool = false,
	distance: float = 1.0,
) -> PackedFloat32Array:
	var src := base(kind, material, source)
	var out := src.duplicate()
	var gain := _distance_gain(distance)
	if wall:
		_lowpass(out, Config.SOUND_WALL_LP)
		gain *= Config.SOUND_WALL_GAIN
	_apply_gain(out, gain)
	_limit(out, Config.SOUND_PEAK)
	return out


## Длительность буфера в секундах.
func duration_of(buf: PackedFloat32Array) -> float:
	return float(buf.size()) / float(Config.SOUND_RATE)


## Пик модуля.
func peak_of(buf: PackedFloat32Array) -> float:
	var peak := 0.0
	for sample: float in buf:
		peak = maxf(peak, absf(sample))
	return peak


## Грубая полоса: низ, середина, верх. Для отличия стволов, материалов и взрывов.
func spectrum_of(buf: PackedFloat32Array) -> Vector3:
	var low := _band(buf, 90.0)
	var mid := _band(buf, 1800.0)
	var high := _band(buf, 3200.0)
	return Vector3(low, mid, high)


## Кладёт один буфер в кэш и считает сборку.
func _store(kind: StringName, material: StringName, source: StringName) -> void:
	var id := _key(kind, material, source)
	_cache[id] = _build(kind, material, source)
	_builds += 1


## Ключ кэша вид|материал|источник.
func _key(kind: StringName, material: StringName, source: StringName) -> String:
	return "%s|%s|%s" % [String(kind), String(material), String(source)]


## Собирает слои под вид события.
func _build(kind: StringName, material: StringName, source: StringName) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(_key(kind, material, source))
	match kind:
		&"reload":
			return _reload(rng, material, source)
		&"dry":
			return _dry(rng)
		&"hit":
			return _hit(rng, material)
		&"ricochet":
			return _ricochet(rng)
		&"blast":
			return _blast(rng, material)
		&"shot":
			return _foe(rng, material)
		_:
			return _dry(rng)


## Перезарядка ствола: короткая — один шаг, долгая — полный цикл, отмена — короткий стоп.
func _reload(rng: RandomNumberGenerator, gun: StringName, stage: StringName) -> PackedFloat32Array:
	var recipe := _reload_recipe(gun)
	var seconds := float(recipe["short_s"])
	if stage == &"long":
		seconds = float(recipe["long_s"])
	elif stage == &"end":
		seconds = float(recipe["end_s"])
	elif stage == &"cancel":
		seconds = 0.05
	elif stage == &"step":
		seconds = float(recipe["step_s"])
	var out := _blank(seconds)
	if stage == &"cancel":
		_add_init(out, rng, 0.018, 2200.0, 0.55)
		_add_thump(out, 180.0, 0.04, 0.28)
		_limit(out, 0.55)
		return out
	if stage == &"step" or (stage == &"short" and gun == &"shotgun"):
		_add_init(out, rng, 0.02, float(recipe["init_hp"]), 0.45)
		_add_thump(out, float(recipe["thump_hz"]), 0.05, float(recipe["thump_g"]) * 0.7)
		_add_res(out, float(recipe["res_hz"]), 0.04, float(recipe["res_g"]) * 0.6)
		_limit(out, 0.62)
		return out
	if stage == &"short":
		_add_init(out, rng, 0.022, float(recipe["init_hp"]), 0.50)
		_add_thump(out, float(recipe["thump_hz"]), 0.05, float(recipe["thump_g"]) * 0.65)
		_add_res(out, float(recipe["res_hz"]), 0.05, float(recipe["res_g"]) * 0.7)
		_limit(out, 0.60)
		return out
	if stage == &"end":
		_add_init(out, rng, 0.016, float(recipe["init_hp"]) * 1.1, 0.42)
		_add_res(out, float(recipe["res_hz"]) * 1.15, 0.05, float(recipe["res_g"]))
		_add_thump(out, float(recipe["thump_hz"]) * 1.2, 0.04, 0.22)
		_limit(out, 0.58)
		return out
	_add_init(out, rng, 0.03, float(recipe["init_hp"]), 0.48)
	_add_gap_click(out, rng, 0.08, float(recipe["res_hz"]), float(recipe["res_g"]))
	if gun == &"revolver":
		_add_spin(out, rng, 0.12, 0.22)
	elif gun == &"machine_gun":
		_add_rattle(out, rng, 0.10, 0.28)
	elif gun == &"launcher":
		_add_thump(out, 70.0, 0.10, 0.40)
	_add_thump(out, float(recipe["thump_hz"]), float(recipe["thump_s"]), float(recipe["thump_g"]))
	_add_res(out, float(recipe["res_hz"]), float(recipe["res_s"]), float(recipe["res_g"]))
	_add_echo(out, 0.08)
	_limit(out, 0.68)
	return out


## Тембр механики ствола. Длительности короче самой перезарядки, шаги не добавляет.
func _reload_recipe(gun: StringName) -> Dictionary:
	match gun:
		&"revolver":
			return {
				"init_hp": 900.0, "thump_hz": 140.0, "thump_s": 0.07, "thump_g": 0.38,
				"res_hz": 1600.0, "res_s": 0.08, "res_g": 0.28,
				"short_s": 0.09, "long_s": 0.34, "step_s": 0.07, "end_s": 0.08,
			}
		&"smg":
			return {
				"init_hp": 2400.0, "thump_hz": 210.0, "thump_s": 0.04, "thump_g": 0.22,
				"res_hz": 2800.0, "res_s": 0.06, "res_g": 0.34,
				"short_s": 0.07, "long_s": 0.26, "step_s": 0.06, "end_s": 0.06,
			}
		&"shotgun":
			return {
				"init_hp": 700.0, "thump_hz": 110.0, "thump_s": 0.06, "thump_g": 0.42,
				"res_hz": 980.0, "res_s": 0.07, "res_g": 0.22,
				"short_s": 0.08, "long_s": 0.12, "step_s": 0.08, "end_s": 0.07,
			}
		&"dmr":
			return {
				"init_hp": 1800.0, "thump_hz": 160.0, "thump_s": 0.05, "thump_g": 0.30,
				"res_hz": 2400.0, "res_s": 0.07, "res_g": 0.36,
				"short_s": 0.08, "long_s": 0.22, "step_s": 0.07, "end_s": 0.07,
			}
		&"sniper_rifle":
			return {
				"init_hp": 1100.0, "thump_hz": 95.0, "thump_s": 0.08, "thump_g": 0.48,
				"res_hz": 1500.0, "res_s": 0.10, "res_g": 0.32,
				"short_s": 0.10, "long_s": 0.30, "step_s": 0.09, "end_s": 0.09,
			}
		&"machine_gun":
			return {
				"init_hp": 800.0, "thump_hz": 88.0, "thump_s": 0.08, "thump_g": 0.40,
				"res_hz": 1300.0, "res_s": 0.09, "res_g": 0.26,
				"short_s": 0.10, "long_s": 0.36, "step_s": 0.08, "end_s": 0.08,
			}
		&"launcher":
			return {
				"init_hp": 500.0, "thump_hz": 72.0, "thump_s": 0.09, "thump_g": 0.50,
				"res_hz": 860.0, "res_s": 0.10, "res_g": 0.20,
				"short_s": 0.11, "long_s": 0.32, "step_s": 0.09, "end_s": 0.08,
			}
		_:
			return {
				"init_hp": 1400.0, "thump_hz": 150.0, "thump_s": 0.05, "thump_g": 0.32,
				"res_hz": 2100.0, "res_s": 0.07, "res_g": 0.34,
				"short_s": 0.08, "long_s": 0.28, "step_s": 0.07, "end_s": 0.07,
			}


## Короткий щелчок пустой обоймы, без выстрела.
func _dry(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := _blank(0.035)
	_add_init(out, rng, 0.012, 3200.0, 0.70)
	_add_res(out, 2600.0, 0.02, 0.28)
	_limit(out, 0.48)
	return out


## Удар по поверхности. Мясо глухое, металл звенит, щит без звона.
func _hit(rng: RandomNumberGenerator, material: StringName) -> PackedFloat32Array:
	var row := _hit_recipe(material)
	var out := _blank(float(row["seconds"]))
	_add_init(out, rng, float(row["init_s"]), float(row["init_hp"]), float(row["init_g"]))
	_add_thump(out, float(row["thump_hz"]), float(row["thump_s"]), float(row["thump_g"]))
	if float(row["res_g"]) > 0.01:
		_add_res(out, float(row["res_hz"]), float(row["res_s"]), float(row["res_g"]))
	if float(row["echo_g"]) > 0.01:
		_add_echo(out, float(row["echo_g"]))
	_limit(out, float(row["peak"]))
	return out


## Числа удара по материалу.
func _hit_recipe(material: StringName) -> Dictionary:
	match material:
		&"head":
			return {
				"seconds": 0.07, "init_s": 0.016, "init_hp": 1800.0, "init_g": 0.28,
				"thump_hz": 420.0, "thump_s": 0.05, "thump_g": 0.34,
				"res_hz": 2100.0, "res_s": 0.03, "res_g": 0.08, "echo_g": 0.0, "peak": 0.58,
			}
		&"armor":
			return {
				"seconds": 0.09, "init_s": 0.012, "init_hp": 2800.0, "init_g": 0.40,
				"thump_hz": 240.0, "thump_s": 0.04, "thump_g": 0.22,
				"res_hz": 2650.0, "res_s": 0.07, "res_g": 0.46, "echo_g": 0.10, "peak": 0.70,
			}
		&"shield", &"block":
			return {
				"seconds": 0.08, "init_s": 0.02, "init_hp": 600.0, "init_g": 0.35,
				"thump_hz": 160.0, "thump_s": 0.06, "thump_g": 0.48,
				"res_hz": 700.0, "res_s": 0.03, "res_g": 0.04, "echo_g": 0.0, "peak": 0.60,
			}
		&"wood":
			return {
				"seconds": 0.08, "init_s": 0.018, "init_hp": 800.0, "init_g": 0.42,
				"thump_hz": 280.0, "thump_s": 0.06, "thump_g": 0.40,
				"res_hz": 640.0, "res_s": 0.04, "res_g": 0.10, "echo_g": 0.0, "peak": 0.58,
			}
		&"metal":
			return {
				"seconds": 0.11, "init_s": 0.01, "init_hp": 3400.0, "init_g": 0.38,
				"thump_hz": 190.0, "thump_s": 0.04, "thump_g": 0.18,
				"res_hz": 3100.0, "res_s": 0.09, "res_g": 0.55, "echo_g": 0.16, "peak": 0.74,
			}
		&"gas":
			return {
				"seconds": 0.06, "init_s": 0.016, "init_hp": 900.0, "init_g": 0.22,
				"thump_hz": 150.0, "thump_s": 0.04, "thump_g": 0.22,
				"res_hz": 1100.0, "res_s": 0.03, "res_g": 0.08, "echo_g": 0.0, "peak": 0.40,
			}
		&"concrete":
			return {
				"seconds": 0.09, "init_s": 0.024, "init_hp": 500.0, "init_g": 0.50,
				"thump_hz": 120.0, "thump_s": 0.07, "thump_g": 0.44,
				"res_hz": 480.0, "res_s": 0.04, "res_g": 0.08, "echo_g": 0.04, "peak": 0.62,
			}
		_:
			return {
				"seconds": 0.07, "init_s": 0.02, "init_hp": 700.0, "init_g": 0.32,
				"thump_hz": 200.0, "thump_s": 0.05, "thump_g": 0.42,
				"res_hz": 900.0, "res_s": 0.03, "res_g": 0.04, "echo_g": 0.0, "peak": 0.55,
			}


## Короткий металлический «пинг» рикошета AP.
func _ricochet(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := _blank(0.09)
	_add_init(out, rng, 0.01, 3600.0, 0.35)
	_add_res(out, 3400.0, 0.08, 0.62)
	_add_echo(out, 0.12)
	_limit(out, 0.72)
	return out


## Взрыв: низкий толчок, спад, у шрапнели ещё звонкие осколки.
func _blast(rng: RandomNumberGenerator, source: StringName) -> PackedFloat32Array:
	var row := _blast_recipe(source)
	var out := _blank(float(row["seconds"]))
	_add_attack(out, rng, float(row["attack_g"]))
	_add_init(out, rng, float(row["init_s"]), float(row["init_hp"]), float(row["init_g"]))
	_add_thump(out, float(row["thump_hz"]), float(row["thump_s"]), float(row["thump_g"]))
	_add_res(out, float(row["res_hz"]), float(row["res_s"]), float(row["res_g"]))
	_add_echo(out, float(row["echo_g"]))
	if source == &"shrap":
		_shards(out)
	_limit(out, float(row["peak"]))
	return out


## Характер взрыва по источнику.
func _blast_recipe(source: StringName) -> Dictionary:
	match source:
		&"he":
			return {
				"seconds": 0.48, "attack_g": 0.70, "init_s": 0.08, "init_hp": 280.0, "init_g": 0.55,
				"thump_hz": 42.0, "thump_s": 0.28, "thump_g": 0.95,
				"res_hz": 180.0, "res_s": 0.22, "res_g": 0.22, "echo_g": 0.28, "peak": 0.90,
			}
		&"shrap":
			return {
				"seconds": 0.36, "attack_g": 0.62, "init_s": 0.05, "init_hp": 900.0, "init_g": 0.40,
				"thump_hz": 58.0, "thump_s": 0.16, "thump_g": 0.70,
				"res_hz": 1400.0, "res_s": 0.12, "res_g": 0.28, "echo_g": 0.18, "peak": 0.86,
			}
		&"barrel":
			return {
				"seconds": 0.22, "attack_g": 0.95, "init_s": 0.04, "init_hp": 700.0, "init_g": 0.62,
				"thump_hz": 88.0, "thump_s": 0.12, "thump_g": 0.88,
				"res_hz": 420.0, "res_s": 0.08, "res_g": 0.24, "echo_g": 0.12, "peak": 0.88,
			}
		&"gas":
			return {
				"seconds": 0.56, "attack_g": 0.55, "init_s": 0.10, "init_hp": 220.0, "init_g": 0.48,
				"thump_hz": 36.0, "thump_s": 0.34, "thump_g": 0.90,
				"res_hz": 140.0, "res_s": 0.28, "res_g": 0.18, "echo_g": 0.32, "peak": 0.88,
			}
		_:
			return {
				"seconds": 0.34, "attack_g": 0.78, "init_s": 0.06, "init_hp": 400.0, "init_g": 0.52,
				"thump_hz": 54.0, "thump_s": 0.20, "thump_g": 0.86,
				"res_hz": 260.0, "res_s": 0.14, "res_g": 0.20, "echo_g": 0.22, "peak": 0.88,
			}


## Выстрел врага или короткий гул луча. Не тот же буфер, что у ствола игрока.
func _foe(rng: RandomNumberGenerator, source: StringName) -> PackedFloat32Array:
	if source == &"beam":
		var hum := _blank(Config.SOUND_FX_BEAM_S)
		_add_thump(hum, 118.0, Config.SOUND_FX_BEAM_S, 0.42)
		_add_res(hum, 240.0, Config.SOUND_FX_BEAM_S, 0.18)
		_limit(hum, 0.50)
		return hum
	var row := _foe_recipe(source)
	var out := _blank(float(row["seconds"]))
	_add_attack(out, rng, float(row["attack_g"]))
	_add_init(out, rng, float(row["init_s"]), float(row["init_hp"]), 0.62)
	_add_thump(out, float(row["thump_hz"]), float(row["thump_s"]), float(row["thump_g"]))
	_add_res(out, float(row["res_hz"]), float(row["res_s"]), float(row["res_g"]))
	_add_echo(out, float(row["echo_g"]))
	_limit(out, float(row["peak"]))
	return out


## Тембр выстрела роли. Темп стрельбы не меняет.
func _foe_recipe(source: StringName) -> Dictionary:
	match source:
		&"sniper":
			return {
				"seconds": 0.36, "attack_g": 0.92, "init_s": 0.04, "init_hp": 700.0,
				"thump_hz": 62.0, "thump_s": 0.12, "thump_g": 0.92,
				"res_hz": 1500.0, "res_s": 0.14, "res_g": 0.38, "echo_g": 0.34, "peak": 0.90,
			}
		&"grenadier":
			return {
				"seconds": 0.16, "attack_g": 0.40, "init_s": 0.04, "init_hp": 380.0,
				"thump_hz": 78.0, "thump_s": 0.10, "thump_g": 0.70,
				"res_hz": 420.0, "res_s": 0.08, "res_g": 0.16, "echo_g": 0.10, "peak": 0.70,
			}
		&"heavy":
			return {
				"seconds": 0.18, "attack_g": 0.70, "init_s": 0.03, "init_hp": 600.0,
				"thump_hz": 70.0, "thump_s": 0.09, "thump_g": 0.78,
				"res_hz": 980.0, "res_s": 0.08, "res_g": 0.22, "echo_g": 0.10, "peak": 0.78,
			}
		&"elite":
			return {
				"seconds": 0.13, "attack_g": 0.72, "init_s": 0.022, "init_hp": 1200.0,
				"thump_hz": 96.0, "thump_s": 0.05, "thump_g": 0.48,
				"res_hz": 1750.0, "res_s": 0.07, "res_g": 0.36, "echo_g": 0.10, "peak": 0.70,
			}
		&"officer":
			return {
				"seconds": 0.11, "attack_g": 0.64, "init_s": 0.02, "init_hp": 1600.0,
				"thump_hz": 120.0, "thump_s": 0.04, "thump_g": 0.32,
				"res_hz": 2300.0, "res_s": 0.06, "res_g": 0.40, "echo_g": 0.08, "peak": 0.64,
			}
		&"medic":
			return {
				"seconds": 0.10, "attack_g": 0.58, "init_s": 0.018, "init_hp": 1900.0,
				"thump_hz": 140.0, "thump_s": 0.04, "thump_g": 0.28,
				"res_hz": 2500.0, "res_s": 0.05, "res_g": 0.34, "echo_g": 0.06, "peak": 0.58,
			}
		_:
			return {
				"seconds": 0.12, "attack_g": 0.68, "init_s": 0.02, "init_hp": 1400.0,
				"thump_hz": 108.0, "thump_s": 0.05, "thump_g": 0.40,
				"res_hz": 2000.0, "res_s": 0.06, "res_g": 0.38, "echo_g": 0.08, "peak": 0.66,
			}


## Пустой буфер нужной длины.
func _blank(seconds: float) -> PackedFloat32Array:
	var n := maxi(8, int(seconds * float(Config.SOUND_RATE)))
	var out := PackedFloat32Array()
	out.resize(n)
	return out


## Короткий пик атаки.
func _add_attack(out: PackedFloat32Array, rng: RandomNumberGenerator, gain: float) -> void:
	var n := mini(out.size(), int(Config.SOUND_ATTACK_S * float(Config.SOUND_RATE)))
	for i: int in n:
		var env := 1.0 - float(i) / float(maxi(n, 1))
		out[i] += (rng.randf() * 2.0 - 1.0) * env * gain


## Белый шум с коротким окном.
func _add_init(
	out: PackedFloat32Array,
	rng: RandomNumberGenerator,
	seconds: float,
	hp: float,
	gain: float,
) -> void:
	var n := mini(out.size(), maxi(4, int(seconds * float(Config.SOUND_RATE))))
	var prev := 0.0
	var cut := clampf(hp / 8000.0, 0.05, 0.85)
	for i: int in n:
		var env := 1.0 - float(i) / float(n)
		var noise := rng.randf() * 2.0 - 1.0
		var filtered := noise - prev * (1.0 - cut)
		prev = noise
		out[i] += filtered * env * env * gain


## Низкий толчок.
func _add_thump(out: PackedFloat32Array, hz: float, seconds: float, gain: float) -> void:
	var n := mini(out.size(), maxi(4, int(seconds * float(Config.SOUND_RATE))))
	var step := TAU * hz / float(Config.SOUND_RATE)
	var phase := 0.0
	for i: int in n:
		var env := 1.0 - float(i) / float(n)
		out[i] += sin(phase) * env * env * gain
		phase += step


## Металлический резонанс.
func _add_res(out: PackedFloat32Array, hz: float, seconds: float, gain: float) -> void:
	var n := mini(out.size(), maxi(4, int(seconds * float(Config.SOUND_RATE))))
	var step := TAU * hz / float(Config.SOUND_RATE)
	var phase := 0.0
	for i: int in n:
		var env := exp(-3.2 * float(i) / float(n))
		out[i] += sin(phase) * env * gain
		phase += step


## Эхо стен: повтор с задержкой.
func _add_echo(out: PackedFloat32Array, gain: float) -> void:
	var delay := int(Config.SOUND_ECHO_S * float(Config.SOUND_RATE))
	if delay <= 0 or delay >= out.size():
		return
	for i: int in range(delay, out.size()):
		var fade := 1.0 - float(i - delay) / float(out.size() - delay)
		out[i] += out[i - delay] * gain * fade


## Второй щелчок внутри долгой перезарядки.
func _add_gap_click(
	out: PackedFloat32Array,
	rng: RandomNumberGenerator,
	at_s: float,
	hz: float,
	gain: float,
) -> void:
	var start := int(at_s * float(Config.SOUND_RATE))
	var n := int(0.03 * float(Config.SOUND_RATE))
	var phase := 0.0
	for i: int in n:
		var at := start + i
		if at >= out.size():
			break
		var env := 1.0 - float(i) / float(n)
		out[at] += sin(phase) * env * gain
		out[at] += (rng.randf() * 2.0 - 1.0) * env * 0.12
		phase += TAU * hz / float(Config.SOUND_RATE)


## Вращение барабана револьвера.
func _add_spin(out: PackedFloat32Array, rng: RandomNumberGenerator, at_s: float, gain: float) -> void:
	var start := int(at_s * float(Config.SOUND_RATE))
	var n := int(0.12 * float(Config.SOUND_RATE))
	for i: int in n:
		var at := start + i
		if at >= out.size():
			break
		var env := 1.0 - float(i) / float(n)
		var tick := 1.0 if i % 90 < 8 else 0.0
		out[at] += tick * env * gain
		out[at] += (rng.randf() * 2.0 - 1.0) * env * 0.06


## Подача ленты пулемёта.
func _add_rattle(out: PackedFloat32Array, rng: RandomNumberGenerator, at_s: float, gain: float) -> void:
	var start := int(at_s * float(Config.SOUND_RATE))
	var n := int(0.14 * float(Config.SOUND_RATE))
	for i: int in n:
		var at := start + i
		if at >= out.size():
			break
		var env := 1.0 - float(i) / float(n)
		var tick := 1.0 if i % 70 < 6 else 0.0
		out[at] += tick * env * gain * 0.7
		out[at] += (rng.randf() * 2.0 - 1.0) * env * 0.08


## Звонкие осколки шрапнели.
func _shards(out: PackedFloat32Array) -> void:
	for k: int in 4:
		var start := int((0.05 + 0.04 * float(k)) * float(Config.SOUND_RATE))
		var hz := 2200.0 + 380.0 * float(k)
		var n := int(0.045 * float(Config.SOUND_RATE))
		var phase := 0.0
		for i: int in n:
			var at := start + i
			if at >= out.size():
				break
			var env := 1.0 - float(i) / float(n)
			out[at] += sin(phase) * env * Config.SOUND_SHARD_G
			phase += TAU * hz / float(Config.SOUND_RATE)


## Громкость ~1/d, ближе опорной дистанции не громче единицы.
func _distance_gain(distance: float) -> float:
	var d := maxf(distance, 0.35)
	return clampf(Config.SOUND_DIST_REF / d, 0.08, 1.0)


## Стена: простой НЧ-фильтр, верх пропадает.
func _lowpass(out: PackedFloat32Array, alpha: float) -> void:
	var y := 0.0
	for i: int in out.size():
		y += alpha * (out[i] - y)
		out[i] = y


## Общая громкость копии буфера.
func _apply_gain(out: PackedFloat32Array, gain: float) -> void:
	for i: int in out.size():
		out[i] *= gain


## Держит пик не выше потолка, без клиппинга.
func _limit(out: PackedFloat32Array, peak: float) -> void:
	var hi := peak_of(out)
	if hi <= peak or hi <= 0.0001:
		return
	var scale := peak / hi
	for i: int in out.size():
		out[i] *= scale


## Энергия около частоты, без полного разложения спектра.
func _band(buf: PackedFloat32Array, hz: float) -> float:
	var step := TAU * hz / float(Config.SOUND_RATE)
	var re := 0.0
	var im := 0.0
	var n := mini(buf.size(), 2048)
	for i: int in n:
		re += buf[i] * cos(step * float(i))
		im += buf[i] * sin(step * float(i))
	return sqrt(re * re + im * im) / float(maxi(n, 1))
