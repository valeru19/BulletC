## Процедурный звук без файлов. Выстрелы, удары и фон — короткие волны в памяти.
## В headless молчит. Игроки — STREAM: SAMPLE на части драйверов Windows не играет.
## Док: docs/IMPLEMENTED.md › Эффекты
extends Node

const Config := preload("res://scripts/data/config.gd")

const TONES: Dictionary = {
	&"rifle": {"freq": 180.0, "noise": 0.62, "seconds": 0.08, "gain": 0.55},
	&"shotgun": {"freq": 90.0, "noise": 0.9, "seconds": 0.14, "gain": 0.7},
	&"smg": {"freq": 460.0, "noise": 0.35, "seconds": 0.03, "gain": 0.35},
	&"revolver": {"freq": 140.0, "noise": 0.5, "seconds": 0.1, "gain": 0.6},
	&"sniper": {"freq": 720.0, "noise": 0.25, "seconds": 0.11, "gain": 0.5},
	&"launcher": {"freq": 70.0, "noise": 0.85, "seconds": 0.2, "gain": 0.65},
	&"fan": {"freq": 880.0, "noise": 0.75, "seconds": 0.07, "gain": 0.42},
}

var master: float = 0.8
var sfx: float = 0.7
var ui_gain: float = 0.6

var _sfx: AudioStreamPlayer
var _ui: AudioStreamPlayer
var _bed: AudioStreamPlayer
var _sfx_queue: PackedVector2Array = PackedVector2Array()
var _ui_queue: PackedVector2Array = PackedVector2Array()
var _sfx_at: int = 0
var _ui_at: int = 0
var _step_left: float = 0.0
var _bed_fighting: bool = false
var _bed_started: bool = false
const RATE: int = 22050


## Готовит игроки выстрела, удара и интерфейса.
func _ready() -> void:
	add_to_group(&"sound")
	tree_exiting.connect(_silence)
	_sfx = _make_player()
	_ui = _make_player()
	_bed = _make_player()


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


## Звук выстрела этого ствола.
func shot(gun: StringName) -> void:
	var row: Dictionary = TONES.get(gun, TONES[&"rifle"])
	var wobble := 1.0 + randf_range(-Config.PITCH_WOBBLE, Config.PITCH_WOBBLE)
	var freq := float(row["freq"]) * wobble
	var gain := float(row["gain"]) * master * sfx
	var seconds := float(row["seconds"])
	var noise := float(row["noise"])
	_mix(_wave(freq * 2.4, 0.012, 0.05, gain * 0.45))
	_mix(_wave(freq, seconds, noise, gain))
	_mix(_wave(freq * 0.45, seconds * 1.4, 0.35, gain * 0.28))


## Звук начала перезарядки.
func reload() -> void:
	reload_staged(false)


## Звук шага перезарядки.
func reload_staged(long_mode: bool) -> void:
	var gain := 0.24 * master * sfx
	var clip := PackedVector2Array()
	if long_mode:
		clip.append_array(_wave(180.0, 0.045, 0.2, gain))
		clip.append_array(_gap(0.05))
		clip.append_array(_wave(260.0, 0.04, 0.12, gain))
		clip.append_array(_gap(0.06))
		clip.append_array(_wave(420.0, 0.03, 0.08, gain * 0.8))
	else:
		clip.append_array(_wave(720.0, 0.016, 0.08, gain))
		clip.append_array(_gap(0.03))
		clip.append_array(_wave(980.0, 0.014, 0.05, gain * 0.85))
	_mix(clip)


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
	_mix(_wave(1460.0, 0.014, 0.0, 0.18 * master * sfx))


## Сигнал, что обойма почти пуст.
func low_mag() -> void:
	_ui_queue = _wave(980.0, 0.045, 0.0, 0.2 * master * ui_gain)
	_ui_at = 0


## Звук удара о материал укрытия.
func material(kind: StringName) -> void:
	var gain := 0.28 * master * sfx
	match kind:
		&"metal", &"block":
			_mix(_wave(1680.0, 0.05, 0.08, gain))
		&"wood":
			_mix(_wave(320.0, 0.04, 0.55, gain))
		&"barrel":
			_mix(_wave(110.0, 0.06, 0.7, gain * 1.1))
		&"enemy":
			_mix(_wave(240.0, 0.04, 0.8, gain))
		_:
			_mix(_wave(210.0, 0.05, 0.45, gain * 0.9))


## Звук попадания в тело.
func hit() -> void:
	material(&"enemy")


## Звук рикошета.
func ricochet() -> void:
	_mix(_wave(1480.0, 0.06, 0.15, 0.32 * master * sfx))


## Звук взрыва.
func explode() -> void:
	_mix(_wave(64.0, 0.26, 0.82, 0.6 * master * sfx))


## Шаг игрока.
func step() -> void:
	if _step_left > 0.0:
		return
	_step_left = 0.03
	_mix(_wave(120.0, 0.03, 0.95, 0.12 * master * sfx))


## Звук ломающегося укрытия.
func cover() -> void:
	material(&"concrete")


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
	_drone()


## Сбрасывает очередь звуков.
func _flush(player: AudioStreamPlayer, data: PackedVector2Array) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if player == null or not is_instance_valid(player) or data.is_empty():
		return
	player.stream = _wav(data, false)
	player.play()


## Низкий гул помещения.
func _drone() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _bed == null or not is_instance_valid(_bed):
		return
	var flow := get_tree().get_first_node_in_group(&"flow")
	var fighting := flow != null and bool(flow.call(&"fighting"))
	if _bed_started and _bed.playing and _bed_fighting == fighting:
		return
	_bed_started = true
	_bed_fighting = fighting
	var freq := 74.0 if fighting else 52.0
	var gain := master * sfx * (0.07 if fighting else 0.035)
	var count := maxi(8, int(round(float(RATE) / freq)))
	var data := PackedVector2Array()
	data.resize(count)
	var phase := 0.0
	var step := TAU * freq / float(RATE)
	for index: int in count:
		phase += step
		var sample := sin(phase) * gain
		if fighting:
			sample += sin(phase * 2.0) * gain * 0.35
		data[index] = Vector2(sample, sample)
	_bed.stream = _wav(data, true)
	_bed.play()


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
	# ВАЖНО: SAMPLE даёт warning «driver doesn't support sample playback» на AMD/WASAPI.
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
