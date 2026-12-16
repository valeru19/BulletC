## Процедурный звук без файлов. Выстрелы, удары и фон пишутся в генератор.
extends Node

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
var _sfx_pb: AudioStreamGeneratorPlayback
var _ui_pb: AudioStreamGeneratorPlayback
var _bed_pb: AudioStreamGeneratorPlayback
var _sfx_queue: PackedVector2Array = PackedVector2Array()
var _ui_queue: PackedVector2Array = PackedVector2Array()
var _sfx_at: int = 0
var _ui_at: int = 0
var _phase: float = 0.0
const RATE: int = 22050


func _exit_tree() -> void:
	_sfx_pb = null
	_ui_pb = null
	_bed_pb = null
	if _sfx != null:
		_sfx.stop()
	if _ui != null:
		_ui.stop()
	if _bed != null:
		_bed.stop()


func _ready() -> void:
	add_to_group(&"sound")
	_sfx = _make_player()
	_ui = _make_player()
	_bed = _make_player()
	_sfx.play()
	_ui.play()
	_bed.play()
	_sfx_pb = _sfx.get_stream_playback() as AudioStreamGeneratorPlayback
	_ui_pb = _ui.get_stream_playback() as AudioStreamGeneratorPlayback
	_bed_pb = _bed.get_stream_playback() as AudioStreamGeneratorPlayback


func apply(data: Dictionary) -> void:
	master = clampf(float(data.get("master", 0.8)), 0.0, 1.0)
	sfx = clampf(float(data.get("sfx", 0.7)), 0.0, 1.0)
	ui_gain = clampf(float(data.get("ui", 0.6)), 0.0, 1.0)


func shot(gun: StringName) -> void:
	var row: Dictionary = TONES.get(gun, TONES[&"rifle"])
	_sfx_queue = _wave(float(row["freq"]), float(row["seconds"]), float(row["noise"]), float(row["gain"]) * master * sfx)
	_sfx_at = 0


func reload() -> void:
	_sfx_queue = _clicks(2, 980.0, 0.22 * master * sfx)
	_sfx_at = 0


func hit() -> void:
	_sfx_queue = _wave(240.0, 0.04, 0.8, 0.28 * master * sfx)
	_sfx_at = 0


func ricochet() -> void:
	_sfx_queue = _wave(1480.0, 0.06, 0.15, 0.32 * master * sfx)
	_sfx_at = 0


func explode() -> void:
	_sfx_queue = _wave(64.0, 0.26, 0.82, 0.6 * master * sfx)
	_sfx_at = 0


func step() -> void:
	if _sfx_at < _sfx_queue.size():
		return
	_sfx_queue = _wave(120.0, 0.03, 0.95, 0.12 * master * sfx)
	_sfx_at = 0


func cover() -> void:
	_sfx_queue = _wave(210.0, 0.05, 0.4, 0.3 * master * sfx)
	_sfx_at = 0


func ui() -> void:
	_ui_queue = _wave(880.0, 0.04, 0.05, 0.22 * master * ui_gain)
	_ui_at = 0


func _process(_delta: float) -> void:
	_feed(_sfx_pb, _sfx_queue, _sfx_at, true)
	_feed(_ui_pb, _ui_queue, _ui_at, false)
	_drone()


func _feed(playback: AudioStreamGeneratorPlayback, queue: PackedVector2Array, at: int, sfx_bus: bool) -> void:
	if playback == null:
		return
	var room := mini(playback.get_frames_available(), 512)
	var cursor := at
	while room > 0 and cursor < queue.size():
		playback.push_frame(queue[cursor])
		cursor += 1
		room -= 1
	if sfx_bus:
		_sfx_at = cursor
	else:
		_ui_at = cursor


func _drone() -> void:
	if _bed_pb == null:
		return
	var flow := get_tree().get_first_node_in_group(&"flow")
	var fighting := flow != null and bool(flow.call(&"fighting"))
	var freq := 74.0 if fighting else 52.0
	var gain := master * sfx * (0.07 if fighting else 0.035)
	var room := mini(_bed_pb.get_frames_available(), 512)
	var step := TAU * freq / float(RATE)
	while room > 0:
		_phase += step
		var sample := sin(_phase) * gain
		if fighting:
			sample += sin(_phase * 2.0) * gain * 0.35
		_bed_pb.push_frame(Vector2(sample, sample))
		room -= 1


func _make_player() -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = RATE
	stream.buffer_length = 0.25
	player.stream = stream
	player.volume_db = 0.0
	add_child(player)
	return player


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
