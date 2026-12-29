## Процедурный выстрел ближнего микрофона: щелчок, толчок корпуса, резонанс ствола, эхо стен.
## Не играет сам и не трогает пули. Буферы стволов и патронов собирает один раз в кэш.
## Док: docs/WEAPONS.md › Звук выстрела
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")

## Стволы, для которых собирают буфер выстрела.
const GUNS: Array[StringName] = [
	&"revolver", &"smg", &"rifle", &"shotgun", &"dmr", &"sniper_rifle", &"machine_gun", &"launcher",
]
## Виды патрона, для которых собирают буфер выстрела.
const AMMO: Array[StringName] = [&"fmj", &"ap", &"fire", &"he", &"shrap"]

## Готовые буферы по ключу ствол|патрон.
var _cache: Dictionary = { }
## Кэш уже собран: повторный warm ничего не считает.
var _ready: bool = false


## Собирает все базы на старте. Повторный вызов ничего не считает.
func warm() -> void:
	if _ready:
		return
	for gun: StringName in GUNS:
		for ammo: StringName in AMMO:
			_cache[_key(gun, ammo)] = _build(gun, ammo)
	_ready = true


## Базовый буфер ствола и патрона. Нет в таблице — штурмовая с обычным патроном.
func base(gun: StringName, ammo: StringName) -> PackedFloat32Array:
	warm()
	var id := gun
	if id == &"sniper":
		id = &"sniper_rifle"
	if not Config.SOUND_GUN.has(id):
		id = &"rifle"
	var pool := ammo
	if not Config.SOUND_AMMO.has(pool):
		pool = &"fmj"
	return _cache[_key(id, pool)]


## Копия базы с режимом штурмовой, глушителем, стеной и дистанцией.
func render(
	gun: StringName,
	ammo: StringName,
	mode: StringName = &"auto",
	index: int = 0,
	suppressed: bool = false,
	wall: bool = false,
	distance: float = 1.0,
) -> PackedFloat32Array:
	var src := base(gun, ammo)
	var out := src.duplicate()
	_shape_rifle(out, gun, mode, index)
	if gun == &"launcher":
		_whistle(out)
	if gun == &"shotgun":
		_pellet_echo(out)
	if ammo == &"shrap":
		_shards(out)
	var gain := _distance_gain(distance)
	if suppressed:
		gain *= db_to_linear(Config.SOUND_SUPPRESS_DB)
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


## Грубая полоса: низ, середина, верх. Для отличия стволов и патронов.
func spectrum_of(buf: PackedFloat32Array) -> Vector3:
	var low := _band(buf, 90.0)
	var mid := _band(buf, 1800.0)
	var high := _band(buf, 3200.0)
	return Vector3(low, mid, high)


## Ключ кэша ствол|патрон.
func _key(gun: StringName, ammo: StringName) -> String:
	return "%s|%s" % [String(gun), String(ammo)]


## Сумма щелчка, шума, толчка, резонанса и эха.
func _build(gun: StringName, ammo: StringName) -> PackedFloat32Array:
	var grow: Dictionary = Config.SOUND_GUN[gun]
	var arow: Dictionary = Config.SOUND_AMMO[ammo]
	var seconds := float(grow["seconds"]) * float(arow.get("dur_mul", 1.0)) + float(arow.get("tail_s", 0.0))
	var n := maxi(8, int(seconds * float(Config.SOUND_RATE)))
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(_key(gun, ammo))
	_add_attack(out, rng)
	_add_init(out, rng, float(grow["init_s"]) * float(arow["init_mul"]), float(grow["init_hp"]))
	_add_thump(
		out,
		float(grow["thump_hz"]),
		float(grow["thump_s"]),
		float(grow["thump_g"]) * float(arow["thump_mul"]),
	)
	_add_res(
		out,
		float(grow["res_hz"]) * float(arow["res_hz"]),
		float(grow["res_s"]),
		float(grow["res_g"]) * float(arow["res_mul"]),
	)
	_add_echo(out, float(grow["echo_g"]))
	if float(arow.get("tail_s", 0.0)) > 0.0:
		_add_tail(out, rng, float(arow["tail_s"]), float(arow["tail_g"]), ammo)
	_limit(out, float(grow["peak"]))
	return out


## Короткий пик атаки в начале буфера.
func _add_attack(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var n := mini(out.size(), int(Config.SOUND_ATTACK_S * float(Config.SOUND_RATE)))
	for i: int in n:
		var env := 1.0 - float(i) / float(maxi(n, 1))
		out[i] += (rng.randf() * 2.0 - 1.0) * env * 0.95


## Белый шум с коротким окном, грубый фильтр по типу патрона.
func _add_init(out: PackedFloat32Array, rng: RandomNumberGenerator, seconds: float, hp: float) -> void:
	var n := mini(out.size(), maxi(4, int(seconds * float(Config.SOUND_RATE))))
	var prev := 0.0
	var cut := clampf(hp / 8000.0, 0.05, 0.85)
	for i: int in n:
		var env := 1.0 - float(i) / float(n)
		var noise := rng.randf() * 2.0 - 1.0
		var filtered := noise - prev * (1.0 - cut)
		prev = noise
		out[i] += filtered * env * env * 0.70


## Низкий толчок корпуса.
func _add_thump(out: PackedFloat32Array, hz: float, seconds: float, gain: float) -> void:
	var n := mini(out.size(), maxi(4, int(seconds * float(Config.SOUND_RATE))))
	var step := TAU * hz / float(Config.SOUND_RATE)
	var phase := 0.0
	for i: int in n:
		var env := 1.0 - float(i) / float(n)
		out[i] += sin(phase) * env * env * gain
		phase += step


## Металлический резонанс ствола.
func _add_res(out: PackedFloat32Array, hz: float, seconds: float, gain: float) -> void:
	var n := mini(out.size(), maxi(4, int(seconds * float(Config.SOUND_RATE))))
	var step := TAU * hz / float(Config.SOUND_RATE)
	var phase := 0.0
	for i: int in n:
		var env := exp(-3.2 * float(i) / float(n))
		out[i] += sin(phase) * env * gain
		phase += step


## Эхо стен: повтор с задержкой SOUND_ECHO_S.
func _add_echo(out: PackedFloat32Array, gain: float) -> void:
	var delay := int(Config.SOUND_ECHO_S * float(Config.SOUND_RATE))
	if delay <= 0 or delay >= out.size():
		return
	for i: int in range(delay, out.size()):
		var fade := 1.0 - float(i - delay) / float(out.size() - delay)
		out[i] += out[i - delay] * gain * fade


## Хвост зажигательного, фугаса или шрапнели.
func _add_tail(
	out: PackedFloat32Array,
	rng: RandomNumberGenerator,
	seconds: float,
	gain: float,
	ammo: StringName,
) -> void:
	var start := maxi(0, out.size() - int(seconds * float(Config.SOUND_RATE)))
	for i: int in range(start, out.size()):
		var t := float(i - start) / float(maxi(out.size() - start, 1))
		var env := (1.0 - t) * (1.0 - t)
		var noise := rng.randf() * 2.0 - 1.0
		if ammo == &"fire":
			noise *= 0.55 + 0.45 * sin(float(i) * 0.07)
		out[i] += noise * env * gain


## Одиночный / очередь / авто штурмовой: длина и вес по номеру в серии.
func _shape_rifle(out: PackedFloat32Array, gun: StringName, mode: StringName, index: int) -> void:
	if gun != &"rifle":
		return
	if mode == &"single":
		return
	if mode == &"burst":
		var slot := index % 4
		if slot < 2:
			_trim(out, Config.SOUND_RIFLE_BURST_TRIM)
			_apply_gain(out, Config.SOUND_RIFLE_BURST_GAIN)
		return
	var grow := clampf(float(index) / 8.0, 0.0, 1.0)
	if index < 2:
		_trim(out, Config.SOUND_RIFLE_AUTO_TRIM)
	_apply_gain(out, Config.SOUND_RIFLE_AUTO_GAIN0 + Config.SOUND_RIFLE_AUTO_GAIN1 * grow)
	_add_thump(out, 78.0, 0.06, Config.SOUND_RIFLE_AUTO_THUMP * grow)


## Свист снаряда гранатомёта.
func _whistle(out: PackedFloat32Array) -> void:
	var n := mini(out.size(), int(Config.SOUND_WHISTLE_S * float(Config.SOUND_RATE)))
	var phase := 0.0
	for i: int in n:
		var t := float(i) / float(n)
		var hz := Config.SOUND_WHISTLE_HZ0 - Config.SOUND_WHISTLE_HZ1 * t
		phase += TAU * hz / float(Config.SOUND_RATE)
		out[i] += sin(phase) * (1.0 - t) * Config.SOUND_WHISTLE_G


## Отголоски дроби.
func _pellet_echo(out: PackedFloat32Array) -> void:
	var delay := int(Config.SOUND_PELLET_DELAY_S * float(Config.SOUND_RATE))
	for k: int in 3:
		var off := delay * (k + 1)
		if off >= out.size():
			break
		for i: int in range(off, out.size()):
			out[i] += out[i - off] * (0.12 - 0.03 * float(k))


## Звонкие осколки шрапнели.
func _shards(out: PackedFloat32Array) -> void:
	for k: int in 4:
		var start := int((0.04 + 0.03 * float(k)) * float(Config.SOUND_RATE))
		var hz := 2400.0 + 350.0 * float(k)
		var n := int(0.04 * float(Config.SOUND_RATE))
		var phase := 0.0
		for i: int in n:
			var at := start + i
			if at >= out.size():
				break
			var env := 1.0 - float(i) / float(n)
			out[at] += sin(phase) * env * Config.SOUND_SHARD_G
			phase += TAU * hz / float(Config.SOUND_RATE)


## Укорачивает хвост: первые пули очереди звучат короче.
func _trim(out: PackedFloat32Array, keep: float) -> void:
	var last := int(float(out.size()) * keep)
	for i: int in range(last, out.size()):
		out[i] *= 0.08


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
