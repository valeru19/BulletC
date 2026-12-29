## Счёт: таблица вход, ожидание, факт. Файлы игрока не пишет.
## Проверка, в игру не входит. Читает config.gd, flow_store.gd, streams.gd.
## Док: docs/GLOSSARY.md; docs/IMPLEMENTED.md › Решения по верификации
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает flow_store.gd.
const FlowStore := preload("res://scripts/runtime/flow_store.gd")
## Подключает streams.gd.
const Streams := preload("res://scripts/runtime/streams.gd")

## Прогон уже запущен.
var _ran := false


## Один раз гоняет таблицу счёта и выходит.
func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	var bad := 0
	bad += _data()
	bad += _time()
	bad += _round_rule()
	bad += _table()
	bad += _siege_waves()
	bad += _seed()
	print("SCORE bad=%d" % bad)
	if bad != 0:
		quit(1)
		return true
	print("SCORE_EXIT 0")
	quit(0)
	return true


## Сверяет константы убийств, помещений, волн, победы и бонуса времени.
func _data() -> int:
	print(
		"TIME_BONUS max=%d full=%d span=%d"
		% [Config.TIME_BONUS_MAX, Config.TIME_BONUS_FULL, Config.TIME_BONUS_SPAN]
	)
	if Config.SCORE_KILL != 10 or Config.SCORE_ROOM != 50 or Config.SCORE_OBJECT != 300:
		return _bad("поля убийств, помещений или объектов")
	if Config.SCORE_WAVE != 50 or Config.SCORE_WIN != 1000:
		return _bad("поля волн или победы")
	if (
		Config.TIME_BONUS_MAX != 500 or Config.TIME_BONUS_FULL != 1200
		or Config.TIME_BONUS_SPAN != 3600
	):
		return _bad("поля бонуса времени")
	if Config.START_REVOLVER_SCORE_MULT != 1.25:
		return _bad("множитель старта")
	return 0


## Бонус времени: полный до 20 мин, ноль к 60 мин.
func _time() -> int:
	if Config.time_bonus(0) != 500 or Config.time_bonus(1200) != 500:
		return _bad("бонус до 20 мин")
	if Config.time_bonus(3600) != 0 or Config.time_bonus(4000) != 0:
		return _bad("бонус после 60 мин")
	if Config.time_bonus(2400) != 250:
		return _bad("бонус на 40 мин")
	return 0


## ×1,25 в конце: округление int(round(float)). 0.5 от нуля вверх для положительных.
func _round_rule() -> int:
	var half := int(round(2.5))
	print("ROUND rule=int(round) half_2.5=%d sample_3162.5=%d" % [half, int(round(3162.5))])
	if half != 3:
		return _bad("округление 2.5 не 3")
	if int(round(3162.5)) != 3163:
		return _bad("округление 3162.5 не 3163")
	return 0


## Гоняет строки таблицы вход → ожидание → факт.
func _table() -> int:
	var bad := 0
	var rows: Array = [
		{
			"name": "op_kills",
			"mode": &"operation",
			"kills": 3,
			"rooms": [],
			"floor": 0,
			"elapsed": Config.TIME_BONUS_SPAN,
			"waves": 0,
			"win": false,
			"solo": false,
			"want": 30,
		},
		{
			"name": "op_rooms",
			"mode": &"operation",
			"kills": 3,
			"rooms": [[0, 0], [0, 1]],
			"floor": 0,
			"elapsed": Config.TIME_BONUS_SPAN,
			"waves": 0,
			"win": false,
			"solo": false,
			"want": 130,
		},
		{
			"name": "op_object",
			"mode": &"operation",
			"kills": 3,
			"rooms": [[0, 0], [0, 1]],
			"floor": 1,
			"elapsed": Config.TIME_BONUS_SPAN,
			"waves": 0,
			"win": false,
			"solo": false,
			"want": 430,
		},
		{
			"name": "op_win",
			"mode": &"operation",
			"kills": 3,
			"rooms": [[0, 0], [0, 1]],
			"floor": 1,
			"elapsed": Config.TIME_BONUS_SPAN,
			"waves": 0,
			"win": true,
			"solo": false,
			"want": 2030,
		},
		{
			"name": "op_time",
			"mode": &"operation",
			"kills": 3,
			"rooms": [[0, 0], [0, 1]],
			"floor": 1,
			"elapsed": 0,
			"waves": 0,
			"win": true,
			"solo": false,
			"want": 2530,
		},
		{
			"name": "op_solo",
			"mode": &"operation",
			"kills": 3,
			"rooms": [[0, 0], [0, 1]],
			"floor": 1,
			"elapsed": 0,
			"waves": 0,
			"win": true,
			"solo": true,
			"want": 3163,
		},
		{
			"name": "night_mid",
			"mode": &"night",
			"kills": 2,
			"rooms": [[0, 0]],
			"floor": 0,
			"elapsed": 1200,
			"waves": 0,
			"win": false,
			"solo": false,
			"want": 570,
		},
		{
			"name": "night_win",
			"mode": &"night",
			"kills": 2,
			"rooms": [[0, 0]],
			"floor": 0,
			"elapsed": 1200,
			"waves": 0,
			"win": true,
			"solo": false,
			"want": 2470,
		},
		{
			"name": "night_win_no_time",
			"mode": &"night",
			"kills": 2,
			"rooms": [[0, 0]],
			"floor": 0,
			"elapsed": Config.TIME_BONUS_SPAN,
			"waves": 0,
			"win": true,
			"solo": false,
			"want": 1970,
		},
		{
			"name": "siege_mid",
			"mode": &"siege",
			"kills": 4,
			"rooms": [[0, 0]],
			"floor": 2,
			"elapsed": 0,
			"waves": 8,
			"win": false,
			"solo": false,
			"want": 440,
		},
		{
			"name": "siege_win",
			"mode": &"siege",
			"kills": 4,
			"rooms": [[0, 0]],
			"floor": 2,
			"elapsed": 0,
			"waves": 8,
			"win": true,
			"solo": false,
			"want": 1440,
		},
		{
			"name": "siege_solo",
			"mode": &"siege",
			"kills": 4,
			"rooms": [[0, 0]],
			"floor": 2,
			"elapsed": 0,
			"waves": 8,
			"win": true,
			"solo": true,
			"want": 1800,
		},
		{
			"name": "siege_ignores_time",
			"mode": &"siege",
			"kills": 0,
			"rooms": [],
			"floor": 0,
			"elapsed": 0,
			"waves": 0,
			"win": false,
			"solo": false,
			"want": 0,
		},
	]
	print("SCORE_TABLE name mode want got parts")
	for row: Dictionary in rows:
		var flow := _apply(row)
		var got := int(flow.call(&"compute_score"))
		var want := int(row["want"])
		var parts := _parts(flow)
		print(
			"SCORE_ROW %s mode=%s want=%d got=%d %s"
			% [String(row["name"]), String(row["mode"]), want, got, parts]
		)
		if got != want:
			bad += _bad("%s want %d got %d" % [String(row["name"]), want, got])
		flow.free()
	return bad


## Собирает слагаемые счёта в строку.
func _parts(flow: Node) -> String:
	var kills := int(flow.get(&"kills")) * Config.SCORE_KILL
	var rooms := int(flow.call(&"_rooms_cleared")) * Config.SCORE_ROOM
	var objects := int(flow.call(&"_objects_cleared")) * Config.SCORE_OBJECT
	var waves := int(flow.call(&"_waves_cleared")) * Config.SCORE_WAVE
	var time_n := Config.time_bonus(int(flow.call(&"_elapsed_sec")))
	if StringName(flow.get(&"mode")) == &"siege":
		time_n = 0
		rooms = 0
		objects = 0
	else:
		waves = 0
	var win_n := Config.SCORE_WIN if bool(flow.get(&"victory")) else 0
	return "kills=%d rooms=%d objects=%d waves=%d time=%d win=%d solo=%s" % [
		kills,
		rooms,
		objects,
		waves,
		time_n,
		win_n,
		str(bool(flow.get(&"start_solo"))),
	]


## Кладёт строку таблицы в flow_store.gd.
func _apply(row: Dictionary) -> Node:
	var flow := _flow(StringName(row["mode"]))
	flow.set(&"kills", int(row["kills"]))
	flow.set(&"floor_index", int(row["floor"]))
	flow.set(&"score_elapsed", int(row["elapsed"]))
	flow.set(&"score_waves", int(row["waves"]))
	flow.set(&"victory", bool(row["win"]))
	flow.set(&"start_solo", bool(row["solo"]))
	for pair: Variant in row["rooms"]:
		var cell: Array = pair
		flow.call(&"_put", flow.get(&"_done"), int(cell[0]), int(cell[1]))
	return flow


## Считает засчитанные волны осады при гибели и победе.
func _siege_waves() -> int:
	if Config.siege_scored_waves(5, true, false, 12) != 4:
		return _bad("гибель на текущей волне")
	if Config.siege_scored_waves(5, false, false, 12) != 5:
		return _bad("уход после прихода волны")
	if Config.siege_scored_waves(0, true, false, 12) != 0:
		return _bad("волны не меньше нуля")
	if Config.siege_scored_waves(7, true, true, 12) != 12:
		return _bad("победа стандартная не 12")
	if Config.siege_scored_waves(3, false, true, 16) != 16:
		return _bad("победа повышенная не 16")
	return 0


## Пустой код допустим, буквы и выход за предел — нет.
func _seed() -> int:
	if not Config.seed_text_ok(""):
		return _bad("пустой код")
	if Config.seed_text_ok("abc"):
		return _bad("буквы кода")
	if Config.seed_text_ok("0"):
		return _bad("ноль кода")
	if Config.seed_text_ok("99999999999"):
		return _bad("длинный код")
	if not Config.seed_text_ok("42"):
		return _bad("код 42")
	if not Config.seed_text_ok("2147483646"):
		return _bad("верх кода")
	if Config.seed_text_ok("2147483647"):
		return _bad("выше максимума")
	var rolled := Streams.resolve(0)
	if rolled < 1 or rolled > Config.SEED_MAX:
		return _bad("случайный код вне диапазона")
	if Streams.resolve(42) != 42:
		return _bad("код 42 не сохранился")
	return 0


## Создаёт flow_store.gd выбранного сценария.
func _flow(mode: StringName) -> Node:
	var flow := Node.new()
	flow.set_script(FlowStore)
	root.add_child(flow)
	flow.set(&"mode", mode)
	flow.set(&"kills", 0)
	flow.set(&"floor_index", 0)
	flow.set(&"victory", false)
	flow.set(&"start_solo", false)
	flow.set(&"score_elapsed", Config.TIME_BONUS_SPAN)
	flow.set(&"score_waves", 0)
	return flow


## Пишет ошибку проверки и увеличивает счётчик сбоев.
func _bad(text: String) -> int:
	push_error(text)
	return 1
