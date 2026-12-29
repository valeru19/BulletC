## Шесть потоков одного кода не совпадают между собой и совпадают при повторе.
## Проверка, в игру не входит. Читает streams.gd и flow.gd.
## Док: docs/IMPLEMENTED.md › Мир и состояния; docs/CODE_GUIDE.md
extends SceneTree

## Проверка без окна потоков: одно зерно даёт одну последовательность, потоки не толкают друг друга.


## Шесть потоков одного кода повторяются, чтение карты не сдвигает поток противников, меню пускает только на карту.
func _init() -> void:
	var script: Script = load("res://scripts/runtime/streams.gd")
	var flow: Script = load("res://scripts/runtime/flow.gd")
	var first: RefCounted = script.new()
	var second: RefCounted = script.new()
	first.open(42)
	second.open(42)
	var streams: Array[String] = ["map", "arena", "enemy", "loot", "event", "cosmetic"]
	for stream_name: String in streams:
		var left: RandomNumberGenerator = first.get(stream_name)
		var right: RandomNumberGenerator = second.get(stream_name)
		for _step: int in 5:
			if left.randi() != right.randi():
				push_error("поток %s разошёлся на сиде 42" % stream_name)
				quit(1)
				return
	var map_only: RefCounted = script.new()
	var enemy_only: RefCounted = script.new()
	map_only.open(42)
	enemy_only.open(42)
	map_only.map.randi()
	if map_only.enemy.randi() != enemy_only.enemy.randi():
		push_error("чтение карты сдвинуло поток врагов")
		quit(1)
		return
	if int(script.call("resolve", 42)) != 42:
		push_error("resolve(42) не вернул 42")
		quit(1)
		return
	if int(script.call("resolve", 0)) <= 0:
		push_error("resolve(0) не заменил ноль")
		quit(1)
		return
	if not bool(flow.call("accepts", 0, 1)):
		push_error("меню не пускает на карту")
		quit(1)
		return
	if bool(flow.call("accepts", 0, 2)):
		push_error("меню пускает в комнату мимо карты")
		quit(1)
		return
	print("STREAMS_EXIT 0")
	quit(0)
