## Счётчик обращений к глобальному генератору. Не бросает сам: только считает.
## Нужен стенду fsm_trace_check. Порядок чисел тот же, что у randf / randf_range.
## Док: docs/IMPLEMENTED.md › Враги и помещения
extends Object

static var global_n: int = 0


static func reset() -> void:
	global_n = 0


static func rf() -> float:
	global_n += 1
	return randf()


static func rr(a: float, b: float) -> float:
	global_n += 1
	return randf_range(a, b)
