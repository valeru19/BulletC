## Интервалы групп осады из потока event: первая пауза и диапазон остальных, без ожидания секунд.
## Проверка, в игру не входит. Зовётся без окна. Читает scripts/data/config.gd, scripts/runtime/streams.gd, scripts/world/tactics/director.gd.
## Док: docs/IMPLEMENTED.md
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает streams.gd.
const Streams := preload("res://scripts/runtime/streams.gd")
## Подключает director.gd.
const Director := preload("res://scripts/world/tactics/director.gd")

## Прогон уже запущен.
var _ran := false


## Один раз сверяет константы паузы и гоняет 1000 кодов на стандартной и повышенной сложности.
func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	var bad := 0
	if Config.SIEGE_FIRST_DELAY != 20.0:
		bad += _bad("первая пауза не 20")
	if Config.SIEGE_WAVE_MIN != 40.0 or Config.SIEGE_WAVE_MAX != 60.0:
		bad += _bad("интервал не 40–60")
	bad += _scan(&"normal", Config.SIEGE_WAVES)
	bad += _scan(&"hard", Config.SIEGE_WAVES_HARD)
	print("SIEGE_INTERVAL bad=%d" % bad)
	if bad != 0:
		quit(1)
		return true
	print("SIEGE_INTERVAL_EXIT 0")
	quit(0)
	return true


## На 1000 кодах собирает паузы волн: первая равна SIEGE_FIRST_DELAY, остальные в [SIEGE_WAVE_MIN, SIEGE_WAVE_MAX].
func _scan(diff: StringName, cap: int) -> int:
	var min_gap := 9999.0
	var max_gap := 0.0
	var sum_gap := 0.0
	var gap_n := 0
	var first_bad := 0
	var range_bad := 0
	var seeds := 1000
	for seed_n: int in seeds:
		var streams: RefCounted = Streams.new()
		streams.open(seed_n + 1)
		var rng: RandomNumberGenerator = streams.event
		var gaps: Array[float] = [Config.SIEGE_FIRST_DELAY]
		for wave: int in range(1, cap + 1):
			var gap := rng.randf_range(Config.SIEGE_WAVE_MIN, Config.SIEGE_WAVE_MAX)
			Director.plan_siege(wave, cap, rng)
			if wave < cap:
				gaps.append(gap)
		if gaps.size() != cap:
			range_bad += 1
			continue
		if absf(float(gaps[0]) - Config.SIEGE_FIRST_DELAY) > 0.0001:
			first_bad += 1
		for index: int in range(1, gaps.size()):
			var value := float(gaps[index])
			sum_gap += value
			gap_n += 1
			if value < min_gap:
				min_gap = value
			if value > max_gap:
				max_gap = value
			if value < Config.SIEGE_WAVE_MIN or value > Config.SIEGE_WAVE_MAX:
				range_bad += 1
	var mean := 0.0
	if gap_n > 0:
		mean = sum_gap / float(gap_n)
	print(
		(
			"SIEGE_INTERVAL diff=%s seeds=%d cap=%d first_bad=%d "
			+ "range_bad=%d min=%.4f max=%.4f mean=%.4f"
		)
		% [String(diff), seeds, cap, first_bad, range_bad, min_gap, max_gap, mean]
	)
	if first_bad != 0 or range_bad != 0:
		return _bad("%s нарушения first=%d range=%d" % [String(diff), first_bad, range_bad])
	return 0


## Пишет причину в журнал ошибок и возвращает 1.
func _bad(text: String) -> int:
	push_error(text)
	return 1
