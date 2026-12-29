## Счётчик обращений к глобальному генератору. Сам ряд не меняет: только считает.
## Нужен стенду fsm_trace_check.gd. Порядок чисел тот же, что у randf и randf_range.
## Док: docs/IMPLEMENTED.md › Враги и помещения
extends Object

## Сколько раз стенд вызвал rf или rr с прошлого reset.
static var global_n: int = 0


## Обнуляет счётчик обращений.
static func reset() -> void:
	global_n = 0


## Считает вызов и возвращает randf.
static func rf() -> float:
	global_n += 1
	return randf()


## Считает вызов и возвращает randf_range.
static func rr(a: float, b: float) -> float:
	global_n += 1
	return randf_range(a, b)
