## Счёт B1 и правила кода операции. Не пишет user://.
## Док: docs/GLOSSARY.md. Проверка, в игру не входит
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const FlowStore := preload("res://scripts/runtime/flow_store.gd")
const Streams := preload("res://scripts/runtime/streams.gd")

var _ran := false


func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	var bad := 0
	bad += _data()
	bad += _time()
	bad += _operation()
	bad += _night()
	bad += _siege()
	bad += _siege_waves()
	bad += _seed()
	print("SCORE bad=%d" % bad)
	if bad != 0:
		quit(1)
		return true
	print("SCORE_EXIT 0")
	quit(0)
	return true


func _data() -> int:
	if Config.SCORE_KILL != 10 or Config.SCORE_ROOM != 50 or Config.SCORE_OBJECT != 300:
		return _bad("поля убийств, помещений или объектов")
	if Config.SCORE_WAVE != 50 or Config.SCORE_WIN != 1000:
		return _bad("поля волн или победы")
	if Config.TIME_BONUS_MAX != 500 or Config.TIME_BONUS_FULL != 1200 or Config.TIME_BONUS_SPAN != 3600:
		return _bad("поля бонуса времени")
	if Config.START_REVOLVER_SCORE_MULT != 1.25:
		return _bad("множитель старта")
	return 0


func _time() -> int:
	if Config.time_bonus(0) != 500 or Config.time_bonus(1200) != 500:
		return _bad("бонус до 20 мин")
	if Config.time_bonus(3600) != 0 or Config.time_bonus(4000) != 0:
		return _bad("бонус после 60 мин")
	if Config.time_bonus(2400) != 250:
		return _bad("бонус на 40 мин")
	return 0


func _operation() -> int:
	var flow := _flow(&"operation")
	flow.set(&"kills", 3)
	flow.set(&"score_elapsed", Config.TIME_BONUS_SPAN)
	var n := int(flow.call(&"compute_score"))
	if n != 30:
		flow.free()
		return _bad("убийства операции %d" % n)
	flow.call(&"_put", flow.get(&"_done"), 0, 0)
	flow.call(&"_put", flow.get(&"_done"), 0, 1)
	n = int(flow.call(&"compute_score"))
	if n != 130:
		flow.free()
		return _bad("помещения операции %d" % n)
	flow.set(&"floor_index", 1)
	n = int(flow.call(&"compute_score"))
	if n != 430:
		flow.free()
		return _bad("объекты операции %d" % n)
	flow.set(&"victory", true)
	n = int(flow.call(&"compute_score"))
	if n != 2030:
		flow.free()
		return _bad("победа операции %d" % n)
	flow.set(&"score_elapsed", 0)
	n = int(flow.call(&"compute_score"))
	if n != 2530:
		flow.free()
		return _bad("время операции %d" % n)
	flow.set(&"start_solo", true)
	n = int(flow.call(&"compute_score"))
	var want := int(round(2530.0 * Config.START_REVOLVER_SCORE_MULT))
	flow.free()
	if n != want or n != 3163:
		return _bad("множитель операции %d" % n)
	return 0


func _night() -> int:
	var flow := _flow(&"night")
	flow.set(&"kills", 2)
	flow.set(&"score_elapsed", 1200)
	flow.call(&"_put", flow.get(&"_done"), 0, 0)
	var n := int(flow.call(&"compute_score"))
	if n != 570:
		flow.free()
		return _bad("ночь убийства и помещение %d" % n)
	flow.set(&"victory", true)
	n = int(flow.call(&"compute_score"))
	flow.free()
	if n != 2470:
		return _bad("ночь победа %d" % n)
	return 0


func _siege() -> int:
	var flow := _flow(&"siege")
	flow.set(&"kills", 4)
	flow.set(&"score_waves", 8)
	flow.set(&"score_elapsed", 0)
	flow.set(&"floor_index", 2)
	flow.call(&"_put", flow.get(&"_done"), 0, 0)
	var n := int(flow.call(&"compute_score"))
	if n != 440:
		flow.free()
		return _bad("осада без времени и помещений %d" % n)
	flow.set(&"victory", true)
	n = int(flow.call(&"compute_score"))
	flow.set(&"start_solo", true)
	var solo := int(flow.call(&"compute_score"))
	flow.free()
	if n != 1440:
		return _bad("осада победа %d" % n)
	if solo != 1800:
		return _bad("осада множитель %d" % solo)
	return 0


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


func _bad(text: String) -> int:
	push_error(text)
	return 1
