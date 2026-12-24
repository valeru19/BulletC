## Все видимые строки меню, паузы, итога и HUD. Запрещённые термины и длина.
## Док: docs/GLOSSARY.md. Проверка, в игру не входит
## Путеводитель: docs/CODE_GUIDE.md.
extends SceneTree

const Text := preload("res://scripts/data/text_ru.gd")
const Catalog := preload("res://scripts/data/catalog.gd")
const Binds := preload("res://scripts/runtime/binds.gd")

var _scene: Node
var _phase := 0
var _wait := 0
var _bad := 0
var _hits: PackedStringArray = PackedStringArray()


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait > 200:
		push_error("ui_text_dump hang")
		quit(1)
		return true
	if _scene == null:
		Binds.register()
		var packed: PackedScene = load("res://scenes/main.tscn")
		_scene = packed.instantiate()
		root.add_child(_scene)
		current_scene = _scene
		return false
	var shell := get_first_node_in_group(&"shell")
	var flow := get_first_node_in_group(&"flow")
	if shell == null or flow == null:
		return false
	if _phase == 0:
		flow.call(&"boot")
		_phase = 1
		return false
	if _phase == 1:
		_phase = 2
		return false
	_dump(shell, flow)
	print("UI_TEXT hits=%d" % _hits.size())
	for line: String in _hits:
		print("HIT %s" % line)
	print("UI_TEXT bad=%d" % _bad)
	if _bad != 0:
		quit(1)
		return true
	print("UI_TEXT_EXIT 0")
	quit(0)
	return true


func _dump(shell: Node, flow: Node) -> void:
	for kind: StringName in Catalog.enemies().keys():
		_scan_text("name", Text.enemy_name(kind))
	shell.call(&"open_page", &"menu")
	_walk(shell, "menu")
	shell.set(&"step", 0)
	shell.call(&"open_page", &"new_run")
	_walk(shell, "new1")
	shell.set(&"step", 1)
	shell.set(&"seed_text", "42")
	shell.call(&"open_page", &"new_run")
	_walk(shell, "new2")
	shell.call(&"open_page", &"records")
	_walk(shell, "records")
	shell.call(&"open_page", &"codex")
	_walk(shell, "codex")
	shell.call(&"open_page", &"settings")
	_walk(shell, "settings")
	flow.set(&"mode", &"operation")
	flow.set(&"seed_value", 42)
	flow.set(&"state", 4)
	shell.call(&"open_page", &"pause")
	_walk(shell, "pause_op")
	flow.set(&"mode", &"siege")
	shell.call(&"open_page", &"pause")
	_walk(shell, "pause_siege")
	flow.set(&"mode", &"night")
	shell.call(&"open_page", &"pause")
	_walk(shell, "pause_night")
	flow.set(&"state", 5)
	flow.set(&"victory", false)
	flow.set(&"reason", "Причина: потеря боеспособности. Объект 1, помещение 1.")
	flow.set(&"mode", &"operation")
	shell.call(&"open_page", &"end")
	_walk(shell, "end")
	var hud := get_first_node_in_group(&"hud")
	if hud != null:
		_walk(hud, "hud")
	for node in get_nodes_in_group(&"player"):
		_walk(node, "world")


func _walk(node: Node, tag: String) -> void:
	if node is Label:
		_scan_text(tag, (node as Label).text)
	elif node is Button:
		_scan_text(tag, (node as Button).text)
	elif node is RichTextLabel:
		_scan_text(tag, (node as RichTextLabel).text)
	elif node is Label3D:
		_scan_text(tag, (node as Label3D).text)
	elif node is LineEdit:
		var edit := node as LineEdit
		_scan_text(tag, edit.text)
		_scan_text(tag, edit.placeholder_text)
	for child in node.get_children():
		_walk(child, tag)


func _scan_text(tag: String, raw: String) -> void:
	var text := raw.strip_edges()
	if text == "":
		return
	if Text.TEXT_EXCEPTIONS.has(text):
		return
	var low := text.to_lower()
	for stem: String in Text.forbidden_stems():
		if low.contains(stem):
			_hit(tag, text, "stem %s" % stem)
	for word: String in Text.forbidden_words():
		if _has_word(low, word):
			_hit(tag, text, "word %s" % word)
	if text.contains("!") and not text.begins_with("["):
		_hit(tag, text, "bang")
	for piece: String in text.split(".", false):
		var sent := piece.strip_edges()
		if sent == "":
			continue
		var words := sent.split(" ", false)
		if words.size() > 12:
			_hit(tag, sent, "len %d" % words.size())


func _has_word(low: String, word: String) -> bool:
	var padded := " %s " % low.replace(",", " ").replace(".", " ").replace(":", " ")
	return padded.contains(" %s " % word)


func _hit(tag: String, text: String, why: String) -> void:
	_bad += 1
	_hits.append("%s [%s] %s" % [tag, why, text])
