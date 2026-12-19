## Экраны меню: родитель, цель Esc, фокус. Бой сюда не входит.
## Док: docs/IMPLEMENTED.md › Навигация
extends RefCounted

## Состояния flow.gd, чтобы маршрутизатор не тянул сам поток.
const MENU := 0
const MAP := 1
const ROOM := 2
const CLEARED := 3
const PAUSED := 5
const END := 6

const PAGES: Array[StringName] = [
	&"menu", &"new_run", &"settings", &"codex", &"records",
	&"map", &"kit", &"pause", &"confirm", &"end",
]


## Куда возвращает Esc с этой страницы.
static func parent_of(page: StringName) -> StringName:
	if page == &"new_run" or page == &"settings" or page == &"codex" or page == &"records":
		return &"menu"
	if page == &"confirm":
		return &"pause"
	if page == &"kit":
		return &"map"
	return &""


## Какую кнопку выделить, когда страница открылась.
static func focus_id(page: StringName) -> StringName:
	if page == &"menu":
		return &"primary"
	if page == &"new_run":
		return &"next"
	if page == &"pause":
		return &"continue"
	if page == &"confirm":
		return &"cancel"
	if page == &"end":
		return &"again"
	if page == &"map" or page == &"kit":
		return &"room"
	return &"back"


## Крошка над экраном.
static func crumbs(page: StringName, step: int) -> String:
	if page == &"new_run":
		var steps: PackedStringArray = ["Сценарий", "Код и сложность"]
		var name := "Код и сложность"
		if step >= 0 and step < steps.size():
			name = steps[step]
		return "Меню  ›  Новая операция  ›  %s" % name
	if page == &"settings":
		return "Меню  ›  Настройки"
	if page == &"codex":
		return "Меню  ›  Досье"
	if page == &"records":
		return "Меню  ›  Результаты"
	if page == &"confirm":
		return "Пауза  ›  Прервать операцию?"
	if page == &"pause":
		return "Пауза"
	if page == &"map" or page == &"kit":
		return "Операция  ›  Карта"
	if page == &"end":
		return "Операция  ›  Итог"
	return "Меню"


## Строка подсказок внизу оболочки.
static func hints(page: StringName) -> String:
	if page == &"pause":
		return "Esc — продолжить    Enter — кнопка в фокусе"
	if page == &"confirm":
		return "Esc — назад к паузе    Enter — кнопка в фокусе"
	if page == &"map" or page == &"kit":
		return "Стрелки и Enter — помещение    Esc — пауза    M — карта"
	if page == &"new_run":
		return "Esc — в меню    Enter — далее"
	if page == &"end":
		return "Enter — кнопка в фокусе"
	return "Esc — назад    Enter — кнопка в фокусе    Tab — следующий"


## Та же развилка, что была у Esc в оболочке.
static func esc_target(page: StringName, state: int) -> StringName:
	if page == &"confirm":
		return &"pause"
	if state == ROOM or state == CLEARED or state == MAP:
		return &"pause"
	if state == PAUSED:
		return &"resume"
	if state == MENU and page != &"menu":
		return &"menu"
	return page
