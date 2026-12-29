## Выстрел, перезарядка и буквы обоймы выбранного ствола в руках.
## extends Node. Родитель weapon.gd (слоты); работу делит с weapon_shot.gd, weapon_reload.gd, weapon_burst.gd, weapon_save.gd.
## Док: docs/DESIGN_BIBLE.md › 5. Оружие; docs/DESIGN_BIBLE.md › 4. Патроны
extends Node

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает run_state.gd (состояние операции).
const RunState := preload("res://scripts/runtime/run_state.gd")
## Подключает relics.gd (карточки стволов).
const Relics := preload("res://scripts/data/relics.gd")
## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")
## Подключает weapon_reload.gd.
const WeaponReload := preload("res://scripts/combat/weapons/weapon_reload.gd")
## Подключает weapon_burst.gd.
const WeaponBurst := preload("res://scripts/combat/weapons/weapon_burst.gd")
## Подключает weapon_save.gd.
const WeaponSave := preload("res://scripts/combat/weapons/weapon_save.gd")
## Подключает weapon_shot.gd.
const WeaponShot := preload("res://scripts/combat/weapons/weapon_shot.gd")
## Подключает weapon_attachments.gd.
const WeaponAttachments := preload("res://scripts/combat/weapons/weapon_attachments.gd")

## Автомат ствола: готов, перезарядка, пауза между выстрелами.
enum State {
	READY,
	RELOADING,
	COOLDOWN,
}

## Патронов в обойме штурмовой. Зеркало для сейва.
var mag: int = 0
## Запас штурмовой. Зеркало для сейва.
var reserve: int = 0
## Средства. Тратятся в пункте снабжения и у снабженца.
var scrap: int = 0
## Ёмкость обоймы штурмовой без обвесов. Задаётся из config.gd.
var mag_size: int = 0
## Базовое время перезарядки. Задаётся из config.gd.
var reload_time: float = 0.0
## Задел на будущую прокачку. Сейчас пустой словарь, только пишется и читается.
var upgrades: Dictionary = { }

## Текущее состояние автомата ствола.
var _state: State = State.READY
## Сколько секунд уже идёт текущий шаг перезарядки.
var _reload_elapsed: float = 0.0
## Сколько секунд осталось до следующего выстрела.
var _cooldown: float = 0.0
## Сколько патронов снято из запаса и ещё не положено в обойму.
var _pending: int = 0
## Склад пуль. Его задаёт set_pool (подключить склад).
var _pool: Node = null
## Дробовик лежит в поясе.
var has_shotgun: bool = false
## Запас дробовика. Зеркало для сейва.
var shotgun_reserve: int = 0
## Патронов в трубке дробовика. Зеркало для сейва.
var tube: int = 0
## Текущий разброс ствола в руках.
var spread: float = 0.0
## Прибавка к пробитию. Сейв обнуляет.
var pierce_bonus: int = 0
## Прибавка к рикошету. Сейв обнуляет.
var ricochet_bonus: int = 0
## Слот 1.
var slot_a: StringName = &""
## Слот 2.
var slot_b: StringName = &""
## Слот 3.
var slot_c: StringName = &""
## Слот 4.
var slot_d: StringName = &""
## Какой слот в руках: 0..3.
var active_slot: int = 0
## Ствол, который ждут у ног, пока игрок не выберет слот.
var _offer_id: StringName = &""
## Буквы обоймы ствола у ног.
var _offer_rounds: String = ""
## Запас ствола у ног.
var _offer_stock: int = 0
## Бронебойные ствола у ног.
var _offer_ap: int = 0
## Зажигательные ствола у ног.
var _offer_fire: int = 0
## Шрапнель ствола у ног.
var _offer_shrap: int = 0
## Обвесы ствола у ног.
var _offer_atts: Variant = []
## Цена ствола у ног. Ноль — подбор с пола.
var _offer_price: int = 0
## На экране вопрос замены слота.
var _offer_open: bool = false
## Игрок отказался от ствола у ног.
var _offer_declined: bool = false
## Игрок забрал ствол у ног.
var _offer_took: bool = false
## Окно вопроса замены слота.
var _prompt: CanvasLayer
## Колонка кнопок в окне замены.
var _prompt_box: VBoxContainer
## Заголовок окна замены.
var _prompt_title: Label
## Записи стволов: буквы обоймы, запас, спецпатроны, колесо, обвесы.
var _guns: Dictionary = { }
## Игрок держит R, перезарядка ещё не началась.
var _arming: bool = false
## Сколько секунд уже держат R.
var _arm_time: float = 0.0
## Насколько опасна текущая перезарядка для тактики врагов.
var reload_danger: float = 0.0
## Множитель шага на текущей перезарядке.
var _move_mult: float = 1.0
## Буква, которую кладут в обойму на этой перезарядке.
var _frozen_letter: String = "r"
## Запас, из которого кормят эту перезарядку.
var _frozen_pool: StringName = &"fmj"
## Выбранный вид патрона: обычные, бронебойные, огонь или шрапнель.
var wheel: StringName = &"fmj"
## Сколько секунд ещё показывать подсказку колеса.
var wheel_hint: float = 0.0
## Режим штурмовой: auto, burst, single. fire_single — совместимость панели и проверок.
var fire_mode: StringName = &"auto"
## Штурмовая в одиночном режиме. Совместимость панели и проверок.
var fire_single: bool = false
## Сколько выстрелов очереди штурмовой ещё осталось.
var _burst_left: int = 0
## После очереди сбросить разброс при возврате в готовность.
var _burst_reset: bool = false
## Сколько секунд пулемёт уже стреляет в этой очереди.
var _spool: float = 0.0
## Длительность текущего шага перезарядки.
var _frozen_step: float = 0.0
## Сколько секунд ещё горит вспышка отказа спуска.
var _reject: float = 0.0
## Клавиша R была зажата в прошлом кадре.
var _reload_was: bool = false
## Спуск был зажат в прошлом кадре.
var _fire_was: bool = false
## Спуск нажат в этом кадре, а не удерживается.
var _fire_edge: bool = false
## Сколько секунд ещё достают ствол после смены слота.
var _draw_left: float = 0.0
## Сколько секунд ещё ждать готовности к выстрелу после доставания.
var _ready_left: float = 0.0
## После доставания нужна пауза готовности.
var _need_ready: bool = false
## Спуск нажат, выстрел ждёт конца доставания или готовности.
var _queued_shot: bool = false
## Насколько отдачу ещё не выбрали в сторону.
var _recoil_yaw: float = 0.0
## Уже сообщили, что обойма почти пуста.
var _low_sent: bool = false
## Модуль перезарядки.
var _reload_mod := WeaponReload.new()
## Модуль очереди, дроби и гранатомёта.
var _burst_mod := WeaponBurst.new()
## Модуль сейва слотов.
var _save_mod := WeaponSave.new()
## Модуль одного выстрела и обоймы.
var _shot_mod := WeaponShot.new()


## Сообщает интерфейсу, что запас патронов изменился. Обёртка для модулей.
func announce_reserve(delta: int, reason: StringName) -> void:
	_announce_reserve(delta, reason)
## Отдача и тряска камеры под этот ствол. Обёртка для модулей.
func apply_feel(id: StringName) -> void:
	_apply_feel(id)
## Ставит паузу между выстрелами. Обёртка для модулей.
func arm_cooldown(interval: float) -> void:
	_arm_cooldown(interval)
## Сколько секунд уже держат R. Модули читают это имя, хранение в _arm_time.
var arm_time: float:
	get:
		return _arm_time
	set(value):
		_arm_time = value
## Игрок держит R, перезарядка ещё не началась. Модули читают это имя, хранение в _arming.
var arming: bool:
	get:
		return _arming
	set(value):
		_arming = value
## Сколько выстрелов очереди штурмовой ещё осталось. Модули читают это имя, хранение в _burst_left.
var burst_left: int:
	get:
		return _burst_left
	set(value):
		_burst_left = value
## После очереди сбросить разброс. Модули читают это имя, хранение в _burst_reset.
var burst_reset: bool:
	get:
		return _burst_reset
	set(value):
		_burst_reset = value
## Ёмкость обоймы названного ствола. Обёртка для модулей.
func cap(id: StringName) -> int:
	return _cap(id)
## Отказ спуска с короткой вспышкой. Обёртка для модулей.
func deny() -> void:
	_deny()
## Сколько секунд ещё достают ствол. Модули читают это имя, хранение в _draw_left.
var draw_left: float:
	get:
		return _draw_left
	set(value):
		_draw_left = value
## Убирает веер и чинит пустой пояс. Обёртка для модулей.
func drop_special_slots() -> void:
	_drop_special_slots()
## Спуск нажат в этом кадре. Модули читают это имя, хранение в _fire_edge.
var fire_edge: bool:
	get:
		return _fire_edge
	set(value):
		_fire_edge = value
## Спуск был зажат в прошлом кадре. Модули читают это имя, хранение в _fire_was.
var fire_was: bool:
	get:
		return _fire_was
	set(value):
		_fire_was = value
## Буква текущей перезарядки. Модули читают это имя, хранение в _frozen_letter.
var frozen_letter: String:
	get:
		return _frozen_letter
	set(value):
		_frozen_letter = value
## Запас текущей перезарядки. Модули читают это имя, хранение в _frozen_pool.
var frozen_pool: StringName:
	get:
		return _frozen_pool
	set(value):
		_frozen_pool = value
## Длительность текущего шага перезарядки. Модули читают это имя, хранение в _frozen_step.
var frozen_step: float:
	get:
		return _frozen_step
	set(value):
		_frozen_step = value
## Словарь записей стволов. Модули читают это имя, хранение в _guns.
var guns: Dictionary:
	get:
		return _guns
	set(value):
		_guns = value
## Собирает одну пулю и отдаёт её в полёт. Обёртка для модулей.
func launch(
	damage: int,
	armor_piercing: bool,
	yaw_bias: float,
	bullet_speed: float,
	announce: bool,
) -> bool:
	return _launch(damage, armor_piercing, yaw_bias, bullet_speed, announce)
## Уже сообщили, что обойма почти пуста. Модули читают это имя, хранение в _low_sent.
var low_sent: bool:
	get:
		return _low_sent
	set(value):
		_low_sent = value
## Буква вида патрона. Обёртка для модулей.
func mark(pool: StringName) -> String:
	return _mark(pool)
## Копирует активные стволы в старые поля сейва. Обёртка для модулей.
func mirror() -> void:
	_mirror()
## Множитель шага на перезарядке. Модули читают это имя, хранение в _move_mult.
var move_mult: float:
	get:
		return _move_mult
	set(value):
		_move_mult = value
## После доставания нужна пауза готовности. Модули читают это имя, хранение в _need_ready.
var need_ready: bool:
	get:
		return _need_ready
	set(value):
		_need_ready = value
## Длительность шага перезарядки со стимулятором. Обёртка для модулей.
func paced(duration: float) -> float:
	return _paced(duration)
## Сколько патронов снято и ещё не положено в обойму. Модули читают это имя, хранение в _pending.
var pending: int:
	get:
		return _pending
	set(value):
		_pending = value
## Толчок ствола назад в момент выстрела. Обёртка для модулей.
func punch(id: StringName, direction: Vector3) -> void:
	_punch(id, direction)
## Выстрел ждёт конца доставания. Модули читают это имя, хранение в _queued_shot.
var queued_shot: bool:
	get:
		return _queued_shot
	set(value):
		_queued_shot = value
## Сколько секунд ещё ждать готовности. Модули читают это имя, хранение в _ready_left.
var ready_left: float:
	get:
		return _ready_left
	set(value):
		_ready_left = value
## Сколько секунд уже идёт шаг перезарядки. Модули читают это имя, хранение в _reload_elapsed.
var reload_elapsed: float:
	get:
		return _reload_elapsed
	set(value):
		_reload_elapsed = value
## Клавиша R была зажата в прошлом кадре. Модули читают это имя, хранение в _reload_was.
var reload_was: bool:
	get:
		return _reload_was
	set(value):
		_reload_was = value
## Буквы обоймы названного ствола. Обёртка для модулей.
func rounds(id: StringName) -> String:
	return _rounds(id)
## Переписывает буквы обоймы. Обёртка для модулей.
func set_rounds(id: StringName, text: String) -> void:
	_set_rounds(id, text)
## Пишет число спецпатронов. Обёртка для модулей.
func set_side(id: StringName, pool: StringName, amount: int) -> void:
	_set_side(id, pool, amount)
## Переписывает запас ствола. Обёртка для модулей.
func set_stock(id: StringName, amount: int) -> void:
	_set_stock(id, amount)
## Урон одной пули ствола и буквы. Обёртка для модулей.
func shot_damage(id: StringName, letter: String, prof: Dictionary) -> int:
	return _shot_damage(id, letter, prof)
## Сколько спецпатронов этого вида у ствола. Обёртка для модулей.
func side(id: StringName, pool: StringName) -> int:
	return _side(id, pool)
## Берёт пулю из склада и пускает её. Обёртка для модулей.
func spawn_bullet(
	is_ap: bool,
	damage: int,
	yaw_bias: float = 0.0,
	announce: bool = true,
	pellet: bool = false,
) -> bool:
	return _spawn_bullet(is_ap, damage, yaw_bias, announce, pellet)
## Сколько секунд пулемёт уже стреляет. Модули читают это имя, хранение в _spool.
var spool: float:
	get:
		return _spool
	set(value):
		_spool = value
## Текущее состояние автомата. Модули читают это имя, хранение в _state.
var state: State:
	get:
		return _state
	set(value):
		_state = value
## Запас названного ствола. Обёртка для модулей.
func stock(id: StringName) -> int:
	return _stock(id)
## Останавливает очередь штурмовой. Обёртка для модулей.
func stop_burst() -> void:
	_stop_burst()
## Берёт выбранный тип патрона из записи ствола. Обёртка для модулей.
func sync_wheel() -> void:
	_sync_wheel()
## Меняет состояние автомата. Обёртка для модулей.
func transition(next: State) -> void:
	_transition(next)
## Один раз сообщает, что обойма почти пуста. Обёртка для модулей.
func warn_low() -> void:
	_warn_low()

## Идёт перезарядка, не пауза между выстрелами.
func is_reloading() -> bool:
	return _reload_mod.is_reloading(self)


## Насколько долго уже держат R. От этого зависит короткая или полная зарядка.
func hold_ratio() -> float:
	return _reload_mod.hold_ratio(self)


## Спуск отвергнут: ещё горит вспышка отказа.
func reject_active() -> bool:
	return _shot_mod.reject_active(self)


## Ствол ещё достают после смены.
func drawing() -> bool:
	return _shot_mod.drawing(self)


## Насколько разброс раздут относительно своего потолка.
func spread_ratio() -> float:
	return _shot_mod.spread_ratio(self)


## Как быстро корпус доворачивается за прицелом у этого ствола.
func turn_rate() -> float:
	return _shot_mod.turn_rate(self)


## Множитель шага от веса ствола.
func walk_scale() -> float:
	return _shot_mod.walk_scale(self)


## Насколько отдачу ещё не выбрали в сторону.
func recoil_yaw() -> float:
	return _shot_mod.recoil_yaw(self)


## Множитель шага на перезарядке.
func move_scale() -> float:
	return _reload_mod.move_scale(self)


## Строка букв обоймы ствола в руках. Правый край — следующий выстрел.
func chamber() -> String:
	return _shot_mod.chamber(self)


## Строка обоймы для клеток на панели.
func mag_markup() -> String:
	return _shot_mod.mag_markup(self)


## Доля уже прошедшей перезарядки.
func reload_ratio() -> float:
	return _reload_mod.reload_ratio(self)


## Магазин не полон и запас есть: панель может просить R.
func wants_reload_hint() -> bool:
	return _reload_mod.wants_reload_hint(self)


## Бросает начатое удержание R.
func abort_arm() -> void:
	_reload_mod.abort_arm(self)


## Срывает перезарядку и возвращает снятые патроны. Звук отмены, если перезарядка шла.
func abort_reload() -> void:
	var was_reload := _state == State.RELOADING
	_reload_mod.abort_arm(self)
	_reload_mod.refund_pending(self)
	if was_reload:
		var sound := get_tree().get_first_node_in_group(&"sound")
		if sound != null and sound.has_method(&"reload_cancel"):
			sound.call(&"reload_cancel")
	_transition(State.READY)


## Останавливает очередь штурмовой. Невыпущенные патроны не списываются.
func _stop_burst() -> void:
	_burst_mod.stop_burst(self)


## Куда сдавать выпущенные пули.
func set_pool(pool: Node) -> void:
	_pool = pool


## Тратит Средства. Не хватает — покупка не проходит.
func spend_reserve(amount: int) -> bool:
	return _shot_mod.spend_reserve(self, amount)


## Кладёт Средства и показывает прибавку.
func add_scrap(amount: int) -> void:
	_shot_mod.add_scrap(self, amount)


## Кладёт обычные патроны в запас штурмовой.
func add_reserve(amount: int, ignore_cap: bool = false) -> void:
	_shot_mod.add_reserve(self, amount, ignore_cap)


## Кладёт патроны в запас дробовика.
func add_shells(amount: int, ignore_cap: bool = false) -> void:
	_shot_mod.add_shells(self, amount, ignore_cap)


## Читает сейв операции в поля ствола.
func apply_run(data: Dictionary) -> void:
	_save_mod.apply_run(self, data)


## Старый сейв: веер вычёркивается. Ключ sniper читается как снайперская игрока.
func _migrate_blob(text: String) -> String:
	return _save_mod.migrate_blob(text)


## Старый id ствола: веер вычёркивается. Дальше id приводит Relics.live_id (живой id ствола).
func _migrate_id(id: StringName) -> StringName:
	return _save_mod.migrate_id(id)


## Режим штурмовой из сейва. Старая запись без поля — автоматический.
func _read_fire_mode(data: Dictionary) -> void:
	_save_mod.read_fire_mode(self, data)


## Класс ствола больше не назначает слот. Оставлено для старых вызовов.
func _class_index(_id: StringName) -> int:
	return 0


## Меняет состояние автомата: готов, перезарядка, пауза. Сбрасывает таймеры и включает звук шага.
func _transition(next: State) -> void:
	var previous := _state
	_state = next
	match _state:
		State.READY:
			_reload_elapsed = 0.0
			_cooldown = 0.0
			_pending = 0
			reload_danger = 0.0
			_move_mult = 1.0
			if previous == State.RELOADING:
				var hush := get_tree().get_first_node_in_group(&"sound")
				if hush != null and hush.has_method(&"reload_end"):
					hush.call(&"reload_end")
			if _burst_reset:
				spread = 0.0
				_burst_reset = false
			var keep_arm := (
				_arming and previous == State.COOLDOWN and Input.is_action_pressed(&"reload")
			)
			if not keep_arm:
				_arming = false
				_arm_time = 0.0
		State.RELOADING:
			_reload_elapsed = 0.0
			var sound := get_tree().get_first_node_in_group(&"sound")
			if sound != null:
				if sound.has_method(&"reload_begin"):
					sound.call(&"reload_begin", active_gun(), reload_danger >= 0.9)
				else:
					sound.call(&"reload_staged", reload_danger >= 0.9)
		State.COOLDOWN:
			_reload_elapsed = 0.0


## Следит за удержанием R и решает, короткая это зарядка или полная.
func _tick_arm(delta: float, allow_press: bool = true) -> void:
	_reload_mod.tick_arm(self, delta, allow_press)


## Начинает перезарядку выбранным видом. Пустой спецзапас берёт обычные.
func _commit(held_long: bool) -> void:
	_reload_mod.commit(self, held_long)


## Кладёт в обойму одну порцию патронов текущего шага перезарядки.
func _feed_step() -> void:
	_reload_mod.feed_step(self)


## Курсор над панелью, спуск не стреляет.
func _pointer_on_hud() -> bool:
	return _shot_mod.pointer_on_hud(self)


## Спуск зажат и это не клик по интерфейсу.
func _trigger_down() -> bool:
	return _shot_mod.trigger_down(self)


## Выстрел из ствола в руках: одна пуля, очередь, дробь или граната.
func _fire_active() -> void:
	_burst_mod.fire_active(self)


## Берёт пулю из склада и пускает её с этим уроном и смещением.
func _spawn_bullet(
	is_ap: bool,
	damage: int,
	yaw_bias: float = 0.0,
	announce: bool = true,
	pellet: bool = false,
) -> bool:
	return _shot_mod.spawn_bullet(self, is_ap, damage, yaw_bias, announce, pellet)

## Выстрел гранатомёта через общий спуск.
func _fire_grenade() -> bool:
	return _burst_mod.fire_grenade(self)


## Пауза до следующего выстрела этого ствола.
func shot_gap() -> float:
	return _burst_mod.shot_gap(self)


## У штурмовой крутит три режима. Не сбрасывает паузу следующего выстрела.
func toggle_fire_mode() -> void:
	_burst_mod.toggle_fire_mode(self)


## Веер дроби одним спуском.
func _fire_pellets(letter: String) -> bool:
	return _burst_mod.fire_pellets(self, letter)


## Сводит разброс, пока не стреляют, и растит его на ходу.
func _recover_spread(delta: float) -> void:
	_shot_mod.recover_spread(self, delta)


## Потолок разброса этого ствола.
func _spread_cap() -> float:
	return _shot_mod.spread_cap(self)


## Начинает доставание ствола после смены слота.
func _begin_draw() -> void:
	_shot_mod.begin_draw(self)


## Один раз сообщает, что обойма почти пуста.
func _warn_low() -> void:
	_shot_mod.warn_low(self)


## Сухой щелчок: стрелять нечем.
func _dry() -> void:
	_shot_mod.dry(self)


## Отказ спуска с короткой вспышкой.
func _deny() -> void:
	_shot_mod.deny(self)


## Отдача и тряска камеры под этот ствол.
func _apply_feel(id: StringName) -> void:
	_shot_mod.apply_feel(self, id)


## Толчок ствола назад в момент выстрела.
func _punch(id: StringName, direction: Vector3) -> void:
	_shot_mod.punch(self, id, direction)


## Сообщает шине, что выстрел ушёл.
func _emit_shot(is_ap: bool, place: Vector3, direction: Vector3) -> void:
	_shot_mod.emit_shot(self, is_ap, place, direction)


## Сообщает интерфейсу, что запас патронов изменился.
func _announce_reserve(delta: int, reason: StringName) -> void:
	_shot_mod.announce_reserve(self, delta, reason)


## Просит панель показать прибавку патронов.
func _popup(amount: int) -> void:
	_shot_mod.popup(self, amount)


## Id ствола в слоте. Пустой слот — пустое имя.
func _slot_id(index: int) -> StringName:
	match index:
		0:
			return slot_a
		1:
			return slot_b
		2:
			return slot_c
		3:
			return slot_d
	return &""


## Id ствола, который сейчас в руках. Пустой слот читается как револьвер.
func active_gun() -> StringName:
	var id := _slot_id(active_slot)
	if id == &"":
		return &"revolver"
	return id


## Убирает веер. Пустой пояс получает револьвер в слоте 1. Активный слот указывает на занятый.
func _drop_special_slots() -> void:
	for index: int in 4:
		if _slot_id(index) == &"fan":
			_write_slot(index, &"")
	if slot_a == &"" and slot_b == &"" and slot_c == &"" and slot_d == &"":
		slot_a = &"revolver"
		if not _guns.has(&"revolver"):
			_guns[&"revolver"] = _blank(&"revolver")
	if active_slot < 0 or active_slot > 3 or _slot_id(active_slot) == &"":
		active_slot = 0
		for index: int in 4:
			if _slot_id(index) != &"":
				active_slot = index
				break


## Пишет id в слот по номеру.
func _write_slot(index: int, id: StringName) -> void:
	match index:
		0:
			slot_a = id
		1:
			slot_b = id
		2:
			slot_c = id
		3:
			slot_d = id


## Сколько патронов влезает в обойму ствола в руках.
func active_cap() -> int:
	var id := active_gun()
	if id == &"":
		return maxi(1, mag_size)
	return maxi(1, _cap(id))


## Ёмкость обоймы штурмовой с обвесами этого ствола.
func mag_cap() -> int:
	return WeaponAttachments.mag_of(self, &"rifle", mag_size)


## Длительность шага перезарядки со стимулятором из loadout.
func _paced(duration: float) -> float:
	var tree := get_tree()
	if tree == null:
		return duration
	var board := tree.get_first_node_in_group(&"loadout")
	if board == null or not board.has_method(&"stim_reload"):
		return duration
	return duration * float(board.call(&"stim_reload"))


## Запись ствола в словаре: буквы обоймы и запас.
func _row(id: StringName) -> Dictionary:
	return _shot_mod.row(self, id)


## Пустая запись нового ствола по его карточке.
func _blank(id: StringName) -> Dictionary:
	return _shot_mod.blank(self, id)


## Берёт выбранный тип из записи активного ствола.
func _sync_wheel() -> void:
	_shot_mod.sync_wheel(self)


## Сколько патронов новый ствол получает в обойму.
func _fresh_count(id: StringName) -> int:
	return _shot_mod.fresh_count(self, id)


## Сколько патронов новый ствол получает в запас.
func _fresh_stock(id: StringName) -> int:
	return _shot_mod.fresh_stock(self, id)


## Буквы обоймы этого ствола. Левый край — дно, правый — следующий выстрел.
func _rounds(id: StringName) -> String:
	return _shot_mod.rounds(self, id)


## Запас этого ствола вне обоймы.
func _stock(id: StringName) -> int:
	return _shot_mod.stock(self, id)


## Переписывает буквы обоймы.
func _set_rounds(id: StringName, text: String) -> void:
	_shot_mod.set_rounds(self, id, text)


## Переписывает запас ствола.
func _set_stock(id: StringName, amount: int) -> void:
	_shot_mod.set_stock(self, id, amount)


## Копирует штурмовую и дробовик в старые поля mag и reserve, их ещё читает сейв.
func _mirror() -> void:
	_shot_mod.mirror(self)


## Ёмкость обоймы конкретного ствола, не обязательно того, что в руках.
func _cap(id: StringName) -> int:
	return _shot_mod.cap(self, id)


## Сколько патронов забрать из запаса: порция короткого R или всё место на длинном.
func _take_count(id: StringName, long_mode: bool) -> int:
	return _reload_mod.take_count(self, id, long_mode)


## Из какого запаса кормить обойму. Пустой спецзапас падает на обычные.
func _feed_pool(id: StringName, long_mode: bool) -> StringName:
	return _reload_mod.feed_pool(self, id, long_mode)


## Буква вида патрона: r обычный, a бронебойный, f огонь, s шрапнель.
func _mark(pool: StringName) -> String:
	return _reload_mod.mark(pool)


## Какую букву класть в обойму на этом шаге перезарядки.
func _letter(id: StringName, long_mode: bool) -> String:
	return _reload_mod.letter(self, id, long_mode)


## Сколько спецпатронов этого вида у ствола.
func _side(id: StringName, pool: StringName) -> int:
	return _shot_mod.side(self, id, pool)


## Пишет число спецпатронов этого вида.
func _set_side(id: StringName, pool: StringName, amount: int) -> void:
	_shot_mod.set_side(self, id, pool, amount)


## Длительность одного шага перезарядки.
func _step_time(id: StringName, long_mode: bool) -> float:
	return _reload_mod.step_time(self, id, long_mode)


## Урон одной пули этого ствола и этой буквы с множителем обвесов.
func _shot_damage(id: StringName, letter: String, prof: Dictionary) -> int:
	return WeaponAttachments.scaled_damage(self, id, _shot_mod.shot_damage(id, letter, prof))


## Сколько дробин и какой урон у одной для этой буквы.
func _pellet_pack(letter: String) -> Vector2i:
	return _burst_mod.pellet_pack(letter)


## Читает строку сейва стволов в словарь.
func _read_blob(blob: String) -> void:
	_save_mod.read_blob(self, blob)


## Идентификатор типа из сейва. Номер позиции колеса не хранится.
func _wheel_id(value: StringName) -> StringName:
	return _save_mod.wheel_id(value)


## В куске сейва только цифры.
func _digits(text: String) -> bool:
	return _save_mod.digits(text)


## Оставляет в обойме только буквы r, a, f и s.
func _letters(text: String) -> String:
	return _save_mod.letters_only(text)


## Ставит паузу между выстрелами.
func _arm_cooldown(interval: float) -> void:
	_state = State.COOLDOWN
	_cooldown = interval
	_reload_elapsed = 0.0
	_pending = 0


## Собирает одну пулю и отдаёт её в полёт.
func _launch(
	damage: int,
	armor_piercing: bool,
	yaw_bias: float,
	bullet_speed: float,
	announce: bool,
) -> bool:
	return _shot_mod.launch(self, damage, armor_piercing, yaw_bias, bullet_speed, announce)


## Выстрел гранатомёта: дуга до точки, не прямая пуля.
func _lob(at_feet: bool, tuned: bool = false) -> void:
	_burst_mod.lob(self, at_feet, tuned)


## Куда гранатомёт кладёт снаряд.
func _lob_aim(shooter: Node3D, from: Vector3, reach: float) -> Vector3:
	return _burst_mod.lob_aim(shooter, from, reach)


## Обрезает запас каждого ствола заданным потолком.
func clamp_reserve(limit: int) -> void:
	_shot_mod.clamp_reserve(self, limit)


## Камера сцены для тряски при выстреле. Нет сцены — пусто.
func _rig() -> Variant:
	if SceneContext.current == null:
		return null
	return SceneContext.current.rig
