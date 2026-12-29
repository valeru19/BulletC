## Кириллические литералы в .gd: запрещённые стебли и слова, восклицательный знак, длина предложения.
## Проверка, в игру не входит. Зовётся без окна. Читает scripts/**/*.gd и text_ru.gd.
## Док: docs/GLOSSARY.md.
extends SceneTree

## Подключает text_ru.gd (строки экрана).
const Text := preload("res://scripts/data/text_ru.gd")

## Прогон уже запущен.
var _ran := false


## Один раз сканирует scripts/ и выходит с кодом по числу запрещённых строк.
func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	var pack := _scan("res://scripts")
	var bad: int = pack[0]
	var warn: int = pack[1]
	print("TEXT bad=%d warn=%d" % [bad, warn])
	if bad > 0:
		push_error("запрещённые строки")
		quit(1)
		return true
	print("TEXT_EXIT 0")
	quit(0)
	return true


## Рекурсивно обходит папку и проверяет .gd, кроме путей из SCAN_SKIP.
func _scan(root: String) -> Array:
	var dir := DirAccess.open(root)
	if dir == null:
		push_error("нет папки %s" % root)
		return [1, 0]
	var bad := 0
	var warn := 0
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if name == "." or name == "..":
			name = dir.get_next()
			continue
		var child := root.path_join(name)
		if dir.current_is_dir():
			var nested: Array = _scan(child)
			bad += int(nested[0])
			warn += int(nested[1])
		elif child.ends_with(".gd") and not _skip(child):
			var hit: Array = _file(child)
			bad += int(hit[0])
			warn += int(hit[1])
		name = dir.get_next()
	dir.list_dir_end()
	return [bad, warn]


## Путь содержит кусок из Text.SCAN_SKIP — файл не проверяется.
func _skip(path: String) -> bool:
	var norm := path.replace("\\", "/")
	for piece: String in Text.SCAN_SKIP:
		if norm.contains(piece):
			return true
	return false


## В литералах с кириллицей ищет запрещённые стебли, слова, «!» и предложения длиннее 12 слов.
func _file(path: String) -> Array:
	var src := FileAccess.get_file_as_string(path)
	if src == "":
		return [0, 0]
	var bad := 0
	var warn := 0
	var stems := Text.forbidden_stems()
	var words := Text.forbidden_words()
	for line: String in src.split("\n"):
		var trimmed := line.strip_edges()
		if trimmed.begins_with("#"):
			continue
		for chunk: String in _literals(line):
			if not _has_cyr(chunk):
				continue
			if _except(chunk):
				continue
			var low := chunk.to_lower()
			for stem: String in stems:
				if low.contains(stem):
					push_error("%s: запрещённый термин %s в «%s»" % [path, stem, chunk])
					bad += 1
			for word: String in words:
				if _has_word(low, word):
					push_error("%s: запрещённое слово %s в «%s»" % [path, word, chunk])
					bad += 1
			if chunk.contains("!"):
				push_error("%s: восклицательный знак в «%s»" % [path, chunk])
				bad += 1
			for sentence: String in chunk.replace("?", ".").split(".", false):
				if _word_count(sentence) > 12:
					print("TEXT warn >12 слов: %s «%s»" % [path, sentence.strip_edges()])
					warn += 1
	return [bad, warn]


## Достаёт строковые литералы в кавычках из одной строки исходника.
func _literals(line: String) -> PackedStringArray:
	var out := PackedStringArray()
	var i := 0
	while i < line.length():
		if line[i] != "\"":
			i += 1
			continue
		i += 1
		var built := ""
		while i < line.length() and line[i] != "\"":
			if line[i] == "\\" and i + 1 < line.length():
				i += 1
			built += line[i]
			i += 1
		out.append(built)
		i += 1
	return out


## В тексте есть символ кириллицы.
func _has_cyr(text: String) -> bool:
	for ch: String in text:
		var code := ch.unicode_at(0)
		if (code >= 0x0400 and code <= 0x04FF) or code == 0x0451 or code == 0x0401:
			return true
	return false


## Литерал целиком совпадает со строкой из TEXT_EXCEPTIONS.
func _except(text: String) -> bool:
	for row: String in Text.TEXT_EXCEPTIONS:
		if text == row:
			return true
	return false


## Слово стоит отдельно: слева и справа нет буквы.
func _has_word(low: String, word: String) -> bool:
	var start := 0
	while true:
		var at := low.find(word, start)
		if at < 0:
			return false
		var before := at == 0 or not _is_letter(low.unicode_at(at - 1))
		var after_i := at + word.length()
		var after := after_i >= low.length() or not _is_letter(low.unicode_at(after_i))
		if before and after:
			return true
		start = at + 1
	return false


## Код символа — латинская или кириллическая буква.
func _is_letter(code: int) -> bool:
	if code >= 65 and code <= 90:
		return true
	if code >= 97 and code <= 122:
		return true
	if code >= 0x0400 and code <= 0x04FF:
		return true
	return false


## Число непустых кусков, разделённых пробелом.
func _word_count(text: String) -> int:
	var n := 0
	for piece: String in text.split(" ", false):
		if piece.strip_edges() != "":
			n += 1
	return n
