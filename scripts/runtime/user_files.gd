## Куда писать сейв, настройки и результаты. В игре — user://. В проверках — временная папка процесса.
## Профиль игрока проверки не трогают. Пути читают flow_store.gd, binds.gd и экраны оболочки.
## Док: docs/IMPLEMENTED.md › Мир и состояния
extends Object

## Временная папка проверки. Пусто — писать в user://.
static var _root: String = ""
## Каталог уже выбран: повторно _boot не считает.
static var _done: bool = false


## Файл в профиле игрока или во временной папке проверки.
static func file(name: String) -> String:
	_boot()
	if _root != "":
		return _root.path_join(name)
	return "user://" + name


## Каталог сохранений.
static func folder() -> String:
	_boot()
	if _root != "":
		return _root
	return "user://"


## Результаты игрока, не временная папка проверки.
static func real_records() -> String:
	return OS.get_user_data_dir().path_join("records.cfg")


## Стирает файл сохранения.
static func erase(name: String) -> void:
	var path := file(name)
	if not FileAccess.file_exists(path):
		return
	if path.begins_with("user://"):
		var dir := DirAccess.open("user://")
		if dir != null:
			dir.remove(name)
		return
	DirAccess.remove_absolute(path)


## Хэш реальных результатов. Пустой файл — пустая строка.
static func real_records_hash() -> String:
	var path := real_records()
	if not FileAccess.file_exists(path):
		return ""
	return FileAccess.get_md5(path)


## Один раз выбирает user:// или временную папку проверки.
static func _boot() -> void:
	if _done:
		return
	_done = true
	if not _is_check():
		return
	_root = OS.get_cache_dir().path_join("bullet_check_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(_root)


## Запуск из scripts/checks/: писать во временную папку, не в профиль.
static func _is_check() -> bool:
	for arg: String in OS.get_cmdline_args():
		if arg.replace("\\", "/").contains("scripts/checks/"):
			return true
	return false
