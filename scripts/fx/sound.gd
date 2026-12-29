## Процедурный звук без файлов волн: выстрел, попадание, щелчок оболочки. Без окна молчит.
## Выстрел берёт буфер shot_synth.gd. Перезарядка, удар, взрыв и выстрел врага — sound_fx.gd. Узел создаёт main.gd.
## Док: docs/IMPLEMENTED.md › Эффекты
extends Node

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает shot_synth.gd.
const ShotSynth := preload("res://scripts/fx/shot_synth.gd")
## Подключает sound_fx.gd.
const SoundFx := preload("res://scripts/fx/sound_fx.gd")

## Общая громкость из настроек.
var master: float = 0.8
## Громкость боевых звуков.
var sfx: float = 0.7
## Громкость щелчков оболочки.
var ui_gain: float = 0.6

## Проигрыватель боевых звуков.
var _sfx: AudioStreamPlayer
## Проигрыватель щелчков оболочки.
var _ui: AudioStreamPlayer
## Проигрыватель фонового гула. Сейчас гул не запускают.
var _bed: AudioStreamPlayer
## Очередь боевых семплов текущего кадра.
var _sfx_queue: PackedVector2Array = PackedVector2Array()
## Очередь щелчков оболочки текущего кадра.
var _ui_queue: PackedVector2Array = PackedVector2Array()
## Смещение записи в очереди боевых звуков.
var _sfx_at: int = 0
## Смещение записи в очереди щелчков.
var _ui_at: int = 0
## Пауза между шагами героя.
var _step_left: float = 0.0
## Фон боя когда-то включали. Сейчас не читается при запуске гула.
var _bed_fighting: bool = false
## Фоновый гул уже запускали.
var _bed_started: bool = false
## Синтез выстрела героя (shot_synth.gd).
var _synth: RefCounted
## Синтез прочих боевых звуков (sound_fx.gd).
var _fx: RefCounted
## Номер выстрела в текущей серии штурмовой.
var _rifle_i: int = 0
## Время последнего выстрела штурмовой.
var _rifle_at: float = -10.0
## Ствол текущей перезарядки.
var _reload_gun: StringName = &"rifle"
## Долгая перезарядка: полный цикл.
var _reload_long: bool = false
## Перезарядка ещё звучит.
var _reload_live: bool = false
## Середина долгой перезарядки уже сыграла.
var _reload_mid: bool = false
## Частота дискретизации процедурных семплов.
const RATE: int = 22050


## Готовит проигрыватели выстрела, удара и оболочки. Буферы стволов собирает один раз.
func _ready() -> void:
	add_to_group(&"sound")
	tree_exiting.connect(_silence)
	_sfx = _make_player()
	_ui = _make_player()
	_bed = _make_player()
	_synth = ShotSynth.new()
	_synth.call(&"warm")
	_fx = SoundFx.new()
	_fx.call(&"warm")


## Глушит все звуки перед уходом со сцены.
func _exit_tree() -> void:
	_silence()


## Глушит звук перед выходом из игры.
func shutdown() -> void:
	_silence()
	_release(_sfx)
	_release(_ui)
	_release(_bed)
	_sfx = null
	_ui = null
	_bed = null


## Останавливает бой и фон. Щелчки меню не трогает.
func hush_game() -> void:
	_sfx_queue = PackedVector2Array()
	_sfx_at = 0
	_reload_live = false
	_reload_mid = false
	_drop_playback(_sfx)
	_drop_playback(_bed)
	_bed_started = false


## Останавливает все игроки.
func _silence() -> void:
	set_process(false)
	_bed_started = false
	_drop_playback(_sfx)
	_drop_playback(_ui)
	_drop_playback(_bed)


## Отпускает один проигрыватель.
func _drop_playback(player: AudioStreamPlayer) -> void:
	if player == null or not is_instance_valid(player):
		return
	player.stop()
	player.stream = null


## Возвращает проигрыватель в запас.
func _release(player: AudioStreamPlayer) -> void:
	if player == null or not is_instance_valid(player):
		return
	_drop_playback(player)
	if player.get_parent() != null:
		player.free()


## Применяет громкость из настроек.
func apply(data: Dictionary) -> void:
	master = clampf(float(data.get("master", 0.8)), 0.0, 1.0)
	sfx = clampf(float(data.get("sfx", 0.7)), 0.0, 1.0)
	ui_gain = clampf(float(data.get("ui", 0.6)), 0.0, 1.0)


## Короткий сигнал: появление, сухой щелчок, интерфейс.
func cue(hz: float) -> void:
	_mix(_wave(hz, 0.07, 0.2, 0.28 * master * sfx))


## Звук выстрела этого ствола. Патрон, режим и глушитель читает у оружия в руках.
func shot(gun: StringName) -> void:
	var ammo := _ammo_of(gun)
	var place := _shot_place()
	shot_at(gun, ammo, place, _wall_to(place))


## Тот же выстрел с явной точкой, патроном и стеной. Проверки зовут напрямую.
func shot_at(
	gun: StringName,
	ammo: StringName,
	place: Vector3,
	wall: bool = false,
) -> void:
	if _synth == null:
		_synth = ShotSynth.new()
		_synth.call(&"warm")
	var mode := _rifle_mode(gun)
	var index := _rifle_index(gun)
	var dist := _play_distance(place)
	var muffled := wall or _wall_to(place)
	var buf: PackedFloat32Array = _synth.call(
		&"render",
		gun,
		ammo,
		mode,
		index,
		_suppressed(),
		muffled,
		dist,
	)
	var wobble := 1.0 + randf_range(-Config.PITCH_WOBBLE, Config.PITCH_WOBBLE)
	_mix(_stereo(_pitch(buf, wobble), master * sfx))


## Буфер выстрела без проигрывания. Для sound_check.gd.
func preview_shot(
	gun: StringName,
	ammo: StringName,
	mode: StringName = &"auto",
	index: int = 0,
	suppressed: bool = false,
	wall: bool = false,
	distance: float = 1.0,
) -> PackedFloat32Array:
	if _synth == null:
		_synth = ShotSynth.new()
		_synth.call(&"warm")
	return _synth.call(&"render", gun, ammo, mode, index, suppressed, wall, distance)


## Буква патрона в патроннике. У гранатомёта обычный фугас звучит как he.
func _ammo_of(gun: StringName) -> StringName:
	var weapon := get_tree().get_first_node_in_group(&"weapon") if get_tree() != null else null
	var letter := "r"
	if weapon != null and weapon.has_method(&"chamber"):
		var text := String(weapon.call(&"chamber"))
		if not text.is_empty():
			letter = text.substr(text.length() - 1, 1)
	if letter == "a":
		return &"ap"
	if letter == "f":
		return &"fire"
	if letter == "s":
		return &"shrap"
	if gun == &"launcher":
		return &"he"
	return &"fmj"


## Режим штурмовой. Остальные стволы идут как авто без нарастания.
func _rifle_mode(gun: StringName) -> StringName:
	if gun != &"rifle":
		return &"auto"
	var weapon := get_tree().get_first_node_in_group(&"weapon") if get_tree() != null else null
	if weapon == null:
		return &"auto"
	var mode: StringName = StringName(str(weapon.get("fire_mode")))
	if mode == &"single" or mode == &"burst":
		return mode
	return &"auto"


## Номер выстрела в серии штурмовой. Пауза длиннее SOUND_RIFLE_RESET_S начинает серию заново.
func _rifle_index(gun: StringName) -> int:
	if gun != &"rifle":
		return 0
	var now := Time.get_ticks_msec() * 0.001
	if now - _rifle_at > Config.SOUND_RIFLE_RESET_S:
		_rifle_i = 0
	else:
		_rifle_i += 1
	_rifle_at = now
	return _rifle_i


## Глушитель на стволе в руках.
func _suppressed() -> bool:
	var weapon := get_tree().get_first_node_in_group(&"weapon") if get_tree() != null else null
	if weapon == null or not weapon.has_method(&"hear_scale"):
		return false
	return float(weapon.call(&"hear_scale")) < 0.99


## Точка выстрела: дуло игрока, иначе слушатель.
func _shot_place() -> Vector3:
	var weapon := get_tree().get_first_node_in_group(&"weapon") if get_tree() != null else null
	if weapon != null:
		var body := weapon.get_parent() as Node3D
		if body != null:
			var forward := -body.global_transform.basis.z
			forward.y = 0.0
			if forward.length_squared() > 0.0001:
				forward = forward.normalized()
			var place := body.global_position + forward * Config.SOUND_NEAR_M
			place.y = body.global_position.y + 0.8
			return place
	return _listener()


## Свой выстрел у дула — ближний микрофон. Чужой — дистанция до уха.
func _play_distance(place: Vector3) -> float:
	if get_tree() != null:
		var player := get_tree().get_first_node_in_group(&"player") as Node3D
		if player != null and player.global_position.distance_to(place) <= 2.5:
			return Config.SOUND_NEAR_M
	return maxf(_listener().distance_to(place), Config.SOUND_NEAR_M)


## Ухо: камера, иначе игрок.
func _listener() -> Vector3:
	if get_tree() == null:
		return Vector3.ZERO
	var cam := get_viewport().get_camera_3d() if get_viewport() != null else null
	if cam != null:
		return cam.global_position
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player != null:
		return player.global_position
	return Vector3.ZERO


## Луч от уха к дулу: стена или ящик глушат выстрел.
func _wall_to(place: Vector3) -> bool:
	if get_viewport() == null or get_viewport().world_3d == null:
		return false
	var space := get_viewport().world_3d.direct_space_state
	if space == null:
		return false
	var from := _listener()
	if from.distance_to(place) < 0.2:
		return false
	var query := PhysicsRayQueryParameters3D.create(from, place)
	query.collision_mask = Config.MASK_SOLID
	var hit := space.intersect_ray(query)
	return not hit.is_empty()


## Меняет высоту копии буфера, базу в кэше не трогает.
func _pitch(buf: PackedFloat32Array, scale: float) -> PackedFloat32Array:
	if buf.is_empty() or absf(scale - 1.0) < 0.001:
		return buf
	var n := maxi(1, int(float(buf.size()) / scale))
	var out := PackedFloat32Array()
	out.resize(n)
	var last := buf.size() - 1
	for i: int in n:
		var src := float(i) * scale
		var a := clampi(int(src), 0, last)
		var b := mini(a + 1, last)
		var t := src - float(a)
		out[i] = buf[a] * (1.0 - t) + buf[b] * t
	return out


## Моно в стерео очередь.
func _stereo(buf: PackedFloat32Array, gain: float) -> PackedVector2Array:
	var data := PackedVector2Array()
	data.resize(buf.size())
	for i: int in buf.size():
		var sample := buf[i] * gain
		data[i] = Vector2(sample, sample)
	return data


## Звук начала перезарядки.
func reload() -> void:
	reload_staged(false)


## Старт перезарядки ствола в руках. Короткая — один шаг, долгая — полный цикл.
func reload_staged(long_mode: bool) -> void:
	var gun := _held_gun()
	reload_begin(gun, long_mode)


## Начинает звук перезарядки этого ствола. Шаги механики не добавляет.
func reload_begin(gun: StringName, long_mode: bool) -> void:
	_reload_gun = gun
	_reload_long = long_mode
	_reload_live = true
	_reload_mid = false
	if gun == &"shotgun":
		return
	var stage := &"long" if long_mode else &"short"
	_play_fx(&"reload", gun, stage, _listener(), true, Config.SOUND_FX_RELOAD_GAIN)


## Середина долгой перезарядки по доле уже прошедшего шага. Свой таймер не заводит.
func reload_tick(ratio: float) -> void:
	if not _reload_live or not _reload_long or _reload_mid:
		return
	if _reload_gun == &"shotgun":
		return
	if ratio < 0.45:
		return
	_reload_mid = true
	_play_fx(&"reload", _reload_gun, &"step", _listener(), true, Config.SOUND_FX_RELOAD_GAIN * 0.9)


## Гильза дробовика на существующем шаге подачи.
func reload_shell() -> void:
	if not _reload_live:
		return
	_play_fx(&"reload", &"shotgun", &"step", _listener(), true, Config.SOUND_FX_RELOAD_GAIN)


## Конец цикла: защёлка или закрытие.
func reload_end() -> void:
	if not _reload_live:
		return
	_play_fx(&"reload", _reload_gun, &"end", _listener(), true, Config.SOUND_FX_RELOAD_GAIN)
	_reload_live = false
	_reload_mid = false


## Срыв перезарядки: короткий механический стоп, не полный цикл.
func reload_cancel() -> void:
	if not _reload_live:
		return
	_play_fx(&"reload", _reload_gun, &"cancel", _listener(), true, Config.SOUND_FX_RELOAD_GAIN)
	_reload_live = false
	_reload_mid = false


## Пауза, чтобы два звука не наложились.
func _gap(seconds: float) -> PackedVector2Array:
	var data := PackedVector2Array()
	data.resize(maxi(1, int(float(RATE) * seconds)))
	data.fill(Vector2.ZERO)
	return data


## Звук смерти.
func kill() -> void:
	_mix(_wave(96.0, 0.09, 0.45, 0.34 * master * sfx))


## Сухой щелчок пустого обоймы.
func dry() -> void:
	_play_fx(&"dry", &"", &"", _listener(), true, Config.SOUND_FX_DRY_GAIN)


## Сигнал, что обойма почти пуст.
func low_mag() -> void:
	_ui_queue = _wave(980.0, 0.045, 0.0, 0.2 * master * ui_gain)
	_ui_at = 0


## Звук удара о материал укрытия.
func material(kind: StringName) -> void:
	material_at(kind, _listener())


## Тот же удар с точкой: громкость падает с дистанцией, стена глушит.
func material_at(kind: StringName, place: Vector3) -> void:
	var tone := _hit_tone(kind)
	_play_fx(&"hit", tone, &"", place, false, Config.SOUND_FX_HIT_GAIN)


## Звук попадания в тело.
func hit() -> void:
	material(&"flesh")


## Попадание в голову: выше тембр, урон не трогает.
func hit_head_at(place: Vector3) -> void:
	_play_fx(&"hit", &"head", &"", place, false, Config.SOUND_FX_HIT_GAIN)


## Звук рикошета.
func ricochet() -> void:
	ricochet_at(_listener())


## Рикошет AP в точке удара.
func ricochet_at(place: Vector3) -> void:
	_play_fx(&"ricochet", &"metal", &"ap", place, false, Config.SOUND_FX_HIT_GAIN)


## Звук взрыва. Без источника — ручная граната у слушателя.
func explode() -> void:
	explode_at(_listener(), &"grenade")


## Взрыв в точке. explode и explode_tuned дают один и тот же вид, если источник один.
func explode_at(place: Vector3, source: StringName) -> void:
	var kind := source
	if kind != &"he" and kind != &"shrap" and kind != &"barrel" and kind != &"gas":
		kind = &"grenade"
	_play_fx(&"blast", kind, &"", place, false, Config.SOUND_FX_BLAST_GAIN)


## Выстрел врага в точке дула. Позицию игрока не раскрывает.
func enemy_shot(kind: StringName, place: Vector3) -> void:
	var role := kind
	if role == &"veteran":
		role = &"elite"
	_play_fx(&"shot", role, &"", place, false, Config.SOUND_FX_ENEMY_GAIN)


## Короткий гул луча командира, без выстрела.
func beam_at(place: Vector3) -> void:
	_play_fx(&"shot", &"beam", &"", place, false, Config.SOUND_FX_ENEMY_GAIN * 0.85)


## Буфер боевого звука без проигрывания. Для sound_fx_check.gd.
func preview_fx(
	kind: StringName,
	material: StringName = &"",
	source: StringName = &"",
	wall: bool = false,
	distance: float = 1.0,
) -> PackedFloat32Array:
	_ensure_fx()
	return _fx.call(&"render", kind, material, source, wall, distance)


## Сколько раз sound_fx.gd собирал шум. Повтор события число не растит.
func fx_builds() -> int:
	_ensure_fx()
	return int(_fx.call(&"builds"))


## Шаг игрока.
func step() -> void:
	if _step_left > 0.0:
		return
	_step_left = 0.03
	_mix(_wave(120.0, 0.03, 0.95, 0.12 * master * sfx))


## Звук ломающегося укрытия.
func cover() -> void:
	material(&"concrete")


## Готовит кэш боевых звуков, если узел ещё не встал.
func _ensure_fx() -> void:
	if _fx == null:
		_fx = SoundFx.new()
		_fx.call(&"warm")


## Ствол в руках, иначе штурмовая.
func _held_gun() -> StringName:
	var weapon := get_tree().get_first_node_in_group(&"weapon") if get_tree() != null else null
	if weapon != null and weapon.has_method(&"active_gun"):
		return StringName(weapon.call(&"active_gun"))
	return &"rifle"


## Старое имя материала к тембру удара.
func _hit_tone(kind: StringName) -> StringName:
	match kind:
		&"enemy", &"flesh":
			return &"flesh"
		&"head":
			return &"head"
		&"armor", &"plate":
			return &"armor"
		&"shield", &"block":
			return &"shield"
		&"wood":
			return &"wood"
		&"metal":
			return &"metal"
		&"gas":
			return &"gas"
		&"barrel":
			return &"metal"
		&"concrete":
			return &"concrete"
		_:
			return &"concrete"


## Берёт кэш, ставит дистанцию и стену, кладёт в очередь. Шум заново не собирает.
func _play_fx(
	kind: StringName,
	material: StringName,
	source: StringName,
	place: Vector3,
	near: bool,
	gain: float,
) -> void:
	_ensure_fx()
	var dist := Config.SOUND_NEAR_M if near else _play_distance(place)
	var muffled := false if near else _wall_to(place)
	var buf: PackedFloat32Array = _fx.call(&"render", kind, material, source, muffled, dist)
	_mix(_stereo(buf, gain * master * sfx))


## Смешивает тон под событие.
func _mix(extra: PackedVector2Array) -> void:
	if extra.is_empty():
		return
	var start := _sfx_at
	var need := start + extra.size()
	if _sfx_queue.size() < need:
		_sfx_queue.resize(need)
	for index: int in extra.size():
		var sample: Vector2 = _sfx_queue[start + index] + extra[index]
		sample.x = clampf(sample.x, -1.0, 1.0)
		sample.y = clampf(sample.y, -1.0, 1.0)
		_sfx_queue[start + index] = sample
	if _sfx_queue.size() <= RATE:
		return
	var drop := mini(_sfx_at, _sfx_queue.size() - RATE)
	if drop <= 0:
		return
	_sfx_queue = _sfx_queue.slice(drop)
	_sfx_at -= drop


## Короткий сигнал двери сзади.
func ping() -> void:
	_mix(_wave(660.0, 0.07, 0.2, 0.3 * master * sfx))


## Щелчок кнопки меню.
func ui() -> void:
	_ui_queue = _wave(880.0, 0.04, 0.05, 0.22 * master * ui_gain)
	_ui_at = 0


## Доигрывает короткие сигналы.
func _process(delta: float) -> void:
	_step_left = maxf(0.0, _step_left - delta)
	_flush(_sfx, _sfx_queue)
	_sfx_queue = PackedVector2Array()
	_sfx_at = 0
	_flush(_ui, _ui_queue)
	_ui_queue = PackedVector2Array()
	_ui_at = 0
	_stop_bed()


## Сбрасывает очередь звуков.
func _flush(player: AudioStreamPlayer, data: PackedVector2Array) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if player == null or not is_instance_valid(player) or data.is_empty():
		return
	player.stream = _wav(data, false)
	player.play()


## Глушит фоновый гул помещения. Петлю синуса не запускают: она звучит как дрель, пока нет отдельного ресурса.
func _stop_bed() -> void:
	if _bed == null or not is_instance_valid(_bed):
		return
	if _bed.playing or _bed.stream != null:
		_drop_playback(_bed)
	_bed_started = false


## Собирает короткий семпл.
func _wav(data: PackedVector2Array, looped: bool) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = true
	if looped:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = data.size()
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 4)
	for index: int in data.size():
		var sample: Vector2 = data[index]
		bytes.encode_s16(index * 4, int(clampf(sample.x, -1.0, 1.0) * 32767.0))
		bytes.encode_s16(index * 4 + 2, int(clampf(sample.y, -1.0, 1.0) * 32767.0))
	wav.data = bytes
	return wav


## Создаёт проигрыватель.
func _make_player() -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	# Режим SAMPLE даёт предупреждение, что драйвер не поддерживает воспроизведение семпла, на AMD и WASAPI (имена драйверов).
	player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	player.max_polyphony = 12
	player.volume_db = 0.0
	add_child(player)
	return player


## Форма волны семпла.
func _wave(freq: float, seconds: float, noise: float, gain: float) -> PackedVector2Array:
	var count := maxi(1, int(float(RATE) * seconds))
	var data := PackedVector2Array()
	data.resize(count)
	var phase := 0.0
	var step := TAU * freq / float(RATE)
	for index: int in count:
		var env := 1.0 - float(index) / float(count)
		var tone := sin(phase)
		phase += step
		var mixed := tone * (1.0 - noise) + randf_range(-1.0, 1.0) * noise
		var sample := mixed * env * env * gain
		data[index] = Vector2(sample, sample)
	return data


## Щелчки интерфейса.
func _clicks(times: int, freq: float, gain: float) -> PackedVector2Array:
	var data := PackedVector2Array()
	for _time: int in times:
		var click := _wave(freq, 0.02, 0.2, gain)
		data.append_array(click)
		var gap := PackedVector2Array()
		gap.resize(int(float(RATE) * 0.05))
		gap.fill(Vector2.ZERO)
		data.append_array(gap)
	return data
