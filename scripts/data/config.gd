## Здесь лежат все числа игры.
## Скрипты подключают файл заранее. На холодном запуске имя Config ещё не в кэше.
## Док: docs/BALANCE.md › Баланс по коду; docs/DESIGN_BIBLE.md › 1. Шкала, объекты, сложность
class_name Config
extends Object

## --- Игрок ---
## Максимальное здоровье игрока.
const PLAYER_MAX_HP: int = 100
## Пул бронежилета героя. Входящий урон сначала снимает пул, остаток — здоровье.
const PLAYER_ARMOR_MAX: int = 100
## Усиленный бронежилет. Только пункт снабжения.
const PLAYER_ARMOR_HEAVY: int = 150
## --- Броня ---
## Броня с осколка бронежилета. Урон от осколка.
const ARMOR_SHARD: int = 5
## Броня с жилета. Урон от жилета.
const ARMOR_VEST: int = 25
## Броня тела. Урон от тела.
const ARMOR_BODY: int = 50
## Скорость передвижения игрока.
const PLAYER_SPEED: float = 6.0
## --- Перезарядка ---
## Порог удержания клавиши перезарядки (сек).
const RELOAD_HOLD_THRESHOLD: float = 0.22
## Доля обоймы при короткой перезарядке.
const RELOAD_FAST_FRACTION: float = 1.0 / 3.0
## Скорость при короткой перезарядке.
const RELOAD_FAST_MOVE_MULT: float = 0.8
## Скорость при долгой перезарядке.
const RELOAD_LONG_MOVE_MULT: float = 0.55
## Опасность короткой перезарядки для охоты врагов.
const RELOAD_FAST_DANGER: float = 0.3


## Сколько патронов кладёт короткое R: треть обоймы, не меньше одного.
static func fast_rounds(cap: int) -> int:
	return maxi(1, (cap + 2) / 3)


## Делит удар по герою: сначала пул бронежилета, остаток в здоровье.
## x — урон здоровью, y — броня после удара.
static func split_player_hit(amount: int, armor_now: int) -> Vector2i:
	var hit := maxi(0, amount)
	var pool := maxi(0, armor_now)
	var take := mini(pool, hit)
	return Vector2i(hit - take, pool - take)


## Опасность долгой перезарядки для охоты врагов.
const RELOAD_LONG_DANGER: float = 1.0
## Длительность вспышки отказа, если действие сейчас нельзя.
const REJECT_FLASH_TIME: float = 0.15
## --- Штурмовая ---
## Этап 33: ключ "rifle" — штурмовая винтовка. Одиночный режим — поле single у профиля.
const RIFLE_FAST_TIME: float = 1.0
## Пауза между выстрелами штурмовой в одиночном режиме.
const RIFLE_SINGLE_INTERVAL: float = 0.30
## Число выстрелов в очереди штурмовой.
const RIFLE_BURST_COUNT: int = 4
## Пауза между выстрелами внутри очереди штурмовой.
const RIFLE_BURST_INTERVAL: float = 0.08
## Пауза после очереди штурмовой до следующего огня.
const RIFLE_BURST_TAIL: float = 0.35
## Случайный поворот ствола пистолета-пулемёта в стороны при выстреле.
const SMG_YAW: float = 0.05

## --- Оружие ---
## Ёмкость обоймы штурмовой винтовки.
const MAG_SIZE: int = 30
## Стартовый запас обычных патронов штурмовой.
const START_RESERVE: int = 120
## Длительность долгой перезарядки штурмовой.
const RELOAD_TIME: float = 2.2
## Пауза между выстрелами штурмовой в автоматическом режиме.
const FIRE_INTERVAL: float = 0.12
## Урон обычного патрона штурмовой. Бронебойный (9) лежит в профиле и включится на этапе 34.
const AP_DAMAGE: int = 11
## Урон обычного патрона, если карточка ствола не задала своё.
const RAW_DAMAGE: int = 6
## Стартовые Средства операции.
const SCRAP_START: int = 0
## Стартовое число ручных гранат.
const START_GRENADES: int = 2
## Множитель счёта за старт без второго оружия.
const START_REVOLVER_SCORE_MULT: float = 1.25
## Шрапнель гранатомёта. Числа уточняются в разделе E.
const SHRAPNEL_DAMAGE_MULT: float = 0.85
## Множитель радиуса шрапнели гранатомёта.
const SHRAPNEL_RADIUS_MULT: float = 1.25
## Множитель урона шрапнели по укрытию.
const SHRAPNEL_COVER_MULT: float = 0.5
## Калибруется. Обычный труп в операции.
const SCRAP_PER_KILL: int = 2
## Калибруется. Элита и офицер в операции.
const SCRAP_ELITE_MIN: int = 8
## Верх вилки Средств с ветерана и офицера.
const SCRAP_ELITE_MAX: int = 12
## Калибруется. Командир группы.
const SCRAP_MINI_MIN: int = 15
## Верх вилки Средств с командира группы.
const SCRAP_MINI_MAX: int = 25
## Калибруется. Командир объекта.
const SCRAP_BOSS_MIN: int = 25
## Верх вилки Средств с командира объекта.
const SCRAP_BOSS_MAX: int = 40
## Калибруется. Дроп патронов и Средств по объектам склад / цех / двор.
const FLOOR_LOOT: Array[float] = [1.0, 1.5, 2.2]
## Сколько обычных патронов даёт одно Средство в пункте снабжения.
const AMMO_PER_SCRAP: int = 8
## Сколько спецпатронов даёт одно Средство в пункте снабжения.
const SPECIAL_PER_SCRAP: int = 4
## Сколько рикошетов делает бронебойная пуля.
const AP_MAX_RICOCHETS: int = 2
## Скорость пули игрока по умолчанию.
const BULLET_SPEED: float = 30.0

## --- Враги ---
## Здоровье боевика.
const RUNNER_HP: int = 30
## Скорость хода боевика.
const RUNNER_SPEED: float = 3.5
## Урон рукопашного удара боевика.
const RUNNER_MELEE_DAMAGE: int = 12
## Пауза между рукопашными ударами боевика.
const RUNNER_MELEE_COOLDOWN: float = 1.0
## Здоровье стрелка.
const SHOOTER_HP: int = 30
## Скорость хода стрелка.
const SHOOTER_SPEED: float = 2.0
## Дальность огня стрелка.
const SHOOTER_RANGE: float = 12.0
## Пауза между выстрелами стрелка.
const SHOOTER_FIRE_INTERVAL: float = 0.75
## Урон одного выстрела стрелка.
const SHOOTER_DAMAGE: int = 6
## Скорость пули противника.
const ENEMY_BULLET_SPEED: float = 14.0
## База обычных патронов с трупа, если каталог не дал вилку.
const AMMO_PER_KILL: int = 2
## Сколько обычных патронов (или гильз) падает с трупа. Диапазон включительный.
## J-fix1: база каталога +15% к вилкам H, скрытый множитель дропа снят.
const AMMO_DROP: Dictionary = {
	## Вилка патронов со служебных собак.
	&"swarm": Vector2i(5, 8),
	## Вилка патронов с боевика.
	&"runner": Vector2i(9, 14),
	## Вилка патронов со стрелка.
	&"shooter": Vector2i(16, 25),
	## Вилка патронов с таранщика.
	&"charger": Vector2i(10, 17),
	## Вилка патронов с гранатомётчика.
	&"grenadier": Vector2i(13, 20),
	## Вилка патронов с санинструктора.
	&"medic": Vector2i(7, 12),
	## Вилка патронов с сапёра-диверсанта.
	&"saboteur": Vector2i(8, 13),
	## Вилка патронов с подрывника.
	&"sapper": Vector2i(12, 18),
	## Вилка патронов со снайпера.
	&"sniper": Vector2i(6, 9),
	## Вилка патронов с радиста.
	&"summoner": Vector2i(9, 15),
	## Вилка патронов с тяжёлого штурмовика.
	&"heavy": Vector2i(26, 37),
	## Вилка патронов с бойца со щитом.
	&"shield": Vector2i(14, 21),
	## Вилка патронов с ветерана.
	&"elite": Vector2i(28, 41),
	## Вилка патронов с командира группы склада.
	&"mini_0": Vector2i(35, 51),
	## Вилка патронов с командира группы цеха.
	&"mini_1": Vector2i(37, 53),
	## Вилка патронов с командира группы двора.
	&"mini_2": Vector2i(39, 55),
	## Вилка патронов с командира склада.
	&"boss_0": Vector2i(46, 64),
	## Вилка патронов с командира цеха.
	&"boss_1": Vector2i(55, 74),
	## Вилка патронов с командира двора.
	&"boss_2": Vector2i(64, 87),
	## Вилка патронов с курьера группы.
	&"courier": Vector2i(21, 32),
}
## Скорость боевика, пока игрок перезаряжается.
const RELOAD_HUNT_SPEED: float = 5.5
## Пауза выстрелов стрелка, пока игрок перезаряжается.
const SHOOTER_HUNT_INTERVAL: float = 0.75
## Сила отбрасывания обычным патроном.
const RAW_KNOCKBACK: float = 9.0
## Как быстро гаснет отбрасывание обычным патроном.
const RAW_KNOCK_DECAY: float = 18.0
## Длительность оглушения после обычного патрона.
const RAW_STAGGER_TIME: float = 0.65
## Цвет тела игрока во время перезарядки.
const PLAYER_RELOAD_COLOR: Color = Color(1.0, 0.55, 0.12)
## Цвет тела противника в охоте на перезарядке.
const HUNT_COLOR: Color = Color(1.0, 0.72, 0.55)
## Сила свечения тела в охоте на перезарядке.
const HUNT_EMISSION: float = 3.4
## Цвет тела противника в оглушении.
const STAGGER_COLOR: Color = Color(0.45, 0.45, 0.52)
## Сила свечения тела в оглушении.
const STAGGER_EMISSION: float = 0.35

## --- Укрытия ---
## Прочность бетонной опоры.
const COVER_HP: int = 360
## Урон одной пули по укрытию, если карточка не задала своё.
const COVER_BULLET_DAMAGE: int = 1
## Радиус бетонной опоры.
const COVER_COLUMN_RADIUS: float = 0.7
## Высота бетонной опоры.
const COVER_COLUMN_HEIGHT: float = 2.4
## Размер металлического контейнера.
const COVER_BOX_SIZE: Vector3 = Vector3(1.6, 1.4, 1.6)
## Высота низкого укрытия, через которое можно перепрыгнуть.
const LOW_COVER_HEIGHT: float = 0.9
## Дальность, с которой герой начинает прыжок через низкое укрытие.
const LOW_COVER_REACH: float = 1.2
## Насколько низкое укрытие закрывает тело от пуль.
const LOW_COVER_PROTECT: float = 1.5
## Высота лафета сборного укрытия.
const CARRIAGE_HEIGHT: float = 0.9
## Высота топливной бочки.
const BARREL_HEIGHT: float = 0.9
## Цвет целого укрытия.
const COVER_COLOR: Color = Color(0.45, 0.52, 0.62)
## Цвет разрушенного укрытия.
const COVER_COLOR_BROKEN: Color = Color(0.22, 0.16, 0.14)
## Минимальный масштаб модели укрытия. Масштаб при уроне не меняется.
const COVER_MIN_SCALE: float = 1.0
## Расстановка G-fix2. Бочки в счёт не входят.
const COVER_LARGE_N: Vector2i = Vector2i(5, 7)
## Вилка числа укрытий в малой комнате.
const COVER_SMALL_N: Vector2i = Vector2i(2, 4)
## Вилка числа укрытий в коридоре. Ноль: в коридоре укрытий нет.
const COVER_HALL_N: Vector2i = Vector2i(0, 0)
## Зазор между укрытиями и стеной: вплотную или не меньше этого.
const COVER_GAP_M: float = 2.6
## Укрытий, бочек и опасностей нет ближе этого к дверям и устьям коридоров.
const COVER_DOOR_CLEAR_M: float = 3.0
## Диаметр свободного круга в центре арены командира.
const ARENA_CENTER_M: float = 16.0
## Прочность крупного объекта: стеллаж, станок, машина.
const COVER_PROP_HP: int = 600
## Доля прочности, ниже которой укрытие показывает трещину.
const COVER_CRACK_RATIO: float = 0.66
## Доля прочности, ниже которой укрытие почти разрушено.
const COVER_WRECK_RATIO: float = 0.33
## Высота плоских обломков после разрушения укрытия.
const COVER_DEBRIS_H: float = 0.08
## Шанс награды в тупиковой комнате.
const STUB_REWARD_CHANCE: float = 0.5
## Ширина вертикальной плиты сборного укрытия.
const PLATE_WIDTH: float = 2.0
## Высота вертикальной плиты сборного укрытия.
const PLATE_HEIGHT: float = 1.3
## Толщина плиты сборного укрытия.
const PLATE_THICK: float = 0.2
## Размер крыши сборного укрытия.
const PLATE_ROOF_SIZE: Vector3 = Vector3(2.0, 0.2, 2.0)
## Высота крыши сборного укрытия над полом.
const PLATE_ROOF_Y: float = 2.1
## Нижняя доля позиций, которые становятся сборным укрытием.
const ASSEMBLED_SHARE_MIN: float = 0.20
## Верхняя доля позиций, которые становятся сборным укрытием.
const ASSEMBLED_SHARE_MAX: float = 0.30
## Доля закрытия телом, после которой укрытие становится прозрачным.
const FADE_COVER_SHARE: float = 0.70
## Доля закрытия телом, после которой стена становится прозрачной.
const FADE_WALL_SHARE: float = 0.85
## Прозрачность укрытия или стены, которые закрывают героя.
const FADE_ALPHA: float = 0.1
## Длительность перехода укрытия в прозрачность.
const FADE_TIME: float = 0.20
## Сколько укрытий сразу могут стать прозрачными.
const FADE_MAX: int = 8
## Как часто пересчитывают прозрачность укрытий.
const FADE_HZ: float = 10.0
## Сколько лучей проверяют, закрывает ли укрытие героя.
const FADE_RAYS: int = 8
## Дистанция, на которой противник считает, что игрок спрятался за укрытием.
const COVER_HIDE_DISTANCE: float = 2.6
## Допуск линии огня мимо укрытия.
const COVER_LINE_TOLERANCE: float = 1.5
## Как часто стрелок выбирает цель заново.
const SHOOTER_TARGET_INTERVAL: float = 0.5
## Старые точки бетонных опор на квадратной арене.
const COVER_COLUMN_POSITIONS: Array[Vector3] = [
	Vector3(7, 0, 7),
	Vector3(7, 0, -7),
	Vector3(-7, 0, 7),
	Vector3(-7, 0, -7),
]
## Старые точки контейнеров на квадратной арене.
const COVER_BOX_POSITIONS: Array[Vector3] = [
	Vector3(12, 0, 0),
	Vector3(-12, 0, 0),
	Vector3(0, 0, 12),
	Vector3(0, 0, -12),
]

## --- Появление групп ---
## Пауза между появлением тел внутри одной группы.
const SPAWN_INTERVAL: float = 0.5
## Стартовые, калибруются. Дверь ближе этого не берёт группу (решение заказчика).
const SPAWN_DOOR_MIN_M: float = 8.0
## Стартовые, калибруются. Нет доступных дверей — ждать, затем самая дальняя.
const SPAWN_DOOR_WAIT: float = 5.0
## Стартовые, калибруются. Мигание лампы у двери сзади / вне экрана.
const SPAWN_WARN_TIME: float = 1.5
## Стартовые, калибруются. Игрок в проёме — дверь этой группе не дают.
const SPAWN_MOUTH_PLAYER: float = 1.0
## Стартовые, калибруются. Тело у проёма — следующий ждёт.
const SPAWN_MOUTH_BODY: float = 1.2

## --- Слои столкновений ---
# Слои столкновений. Бит 1 — мир, поэтому тело без своего слоя всё равно встречает пол.
## Слой столкновений мира: пол и стены.
const LAYER_WORLD: int = 1
## Слой столкновений тела игрока.
const LAYER_PLAYER: int = 2
## Слой столкновений тел противника.
const LAYER_ENEMY: int = 4
## Слой столкновений укрытий.
const LAYER_COVER: int = 8
## Слой столкновений пуль игрока.
const LAYER_PLAYER_BULLET: int = 16
## Слой столкновений пуль противника.
const LAYER_ENEMY_BULLET: int = 32
## Слой столкновений окон.
const LAYER_WINDOW: int = 64

# Мир и ящики. Ходы игрока и командира, лучи взгляда, пробы застревания. Окно ход не режет взгляд.
## --- Маски столкновений ---
## Маска твёрдого: мир и укрытия.
const MASK_SOLID: int = LAYER_WORLD | LAYER_COVER
# Тела: мир, укрытия и окна. Пуля и взгляд окно не маскируют.
## Маска тела: мир, укрытия и окна.
const MASK_BODY: int = LAYER_WORLD | LAYER_COVER | LAYER_WINDOW
# Рядовые: мир, ящики, окна и другие враги. Игрок в маску не входит.
## Маска хода рядового: мир, укрытия, окна и другие тела противника.
const MASK_MOVE: int = LAYER_WORLD | LAYER_COVER | LAYER_WINDOW | LAYER_ENEMY
## Маска пули игрока: мир, противник и укрытия.
const MASK_PLAYER_BULLET: int = LAYER_WORLD | LAYER_ENEMY | LAYER_COVER
## Маска пули противника: мир, игрок и укрытия.
const MASK_ENEMY_BULLET: int = LAYER_WORLD | LAYER_PLAYER | LAYER_COVER

## --- Форма помещения ---
# Геометрия арены.
## Запас для осады, меню и систем без маски. Помещение считает границы по маске клеток.
const ARENA_HALF_EXTENT: float = 20.0
## Ширина прохода комнаты в клетках сетки.
const LANE_CELLS: int = 3
## Проход на сетке 2 м. Коридор 4 м (2 клетки, стены по сетке). HALL_CLEAR_M — порог узкого для карты пути, не ширина коридора.
const LANE_CELLS_CORRIDOR: int = 2
## Ширина коридора в метрах.
const CORRIDOR_CLEAR_M: float = 4.0
## Порог узкого прохода для карты пути, не ширина коридора.
const HALL_CLEAR_M: float = 2.4
## Комнаты G-fix2. Большая 22–28 м, малая и небоевая 14–18 м, арена командира 28–34 м.
const LAYOUT_VER: int = 3
## Допустимые стороны большой комнаты в метрах.
const ROOM_LARGE_M: Array[float] = [22.0, 24.0, 26.0, 28.0]
## Допустимые стороны малой комнаты в метрах.
const ROOM_SMALL_M: Array[float] = [14.0, 16.0, 18.0]
## Допустимые стороны служебной комнаты в метрах.
const ROOM_SERVICE_M: Array[float] = [14.0, 16.0, 18.0]
## Допустимые стороны арены командира в метрах.
const ROOM_ARENA_M: Array[float] = [28.0, 30.0, 32.0, 34.0]
## Минимум больших комнат в боевом помещении.
const ROOM_LARGE_MIN: int = 1
## Максимум больших комнат в боевом помещении.
const ROOM_LARGE_MAX: int = 2
## Вилка длины коридора в метрах.
const CORRIDOR_LEN_M: Vector2 = Vector2(4.0, 10.0)
## Вилка длины длинного коридора в метрах.
const CORRIDOR_LONG_M: Vector2 = Vector2(4.0, 10.0)
## Ширина широкого коридора в клетках.
const CORRIDOR_WIDE_CELLS: int = 2
## Ширина технического коридора в клетках.
const CORRIDOR_TECH_CELLS: int = 2
## Насколько широкий коридор сужается внутрь.
const CORRIDOR_WIDE_INSET_M: float = 0.0
## Насколько технический коридор расширяется наружу.
const CORRIDOR_TECH_OUTSET_M: float = 0.0
## Запас ширины при проверке прохода в коридоре.
const CORRIDOR_WIDE_SLACK_M: float = 0.05
## Одновременно в коридоре не больше стольких тел; остальные ждут у входа.
const CORRIDOR_CAP: int = 3
## Впереди по оси ближе этого — не обгонять.
const CORRIDOR_AHEAD_M: float = 1.4
## Сколько аптечек лежит в ящике у входа на арену командира.
const BOSS_KIT_N: int = 2
## Доля противника, которая заходит с фланга.
const FLANK_SHARE: float = 0.33
## Дистанция, дальше которой точка пути считается далёкой.
const NAV_FAR: float = 10.0
## Контактные (боевик, собаки, таран): транзит дальше 7 м / чужая комната / нет взгляда.
## Бой — та же комната, взгляд и ≤ 6 м. Дальние на пост не смотрят эти пороги.
const TRANSIT_DIST: float = 7.0
## Дистанция начала боя контактного противника.
const ENGAGE_DIST: float = 6.0
## Смена поста дальнего не чаще, кроме урона, потери взгляда и слома укрытия.
const SHOOTER_HOLD: float = 0.8
## Зазор точки пути от выпуклого угла: плюс радиус тела.
const NAV_CORNER_MARGIN: float = 0.4
## Слот и пост не ближе радиус тела + этот зазор к стене или укрытию.
const NAV_SLOT_WALL_PAD: float = 0.3
## Пост и ожидание: не ближе радиус тела + этот зазор; две стены сразу — угол.
const POST_WALL_PAD: float = 0.6
## После выхода игрока отряд ждёт столько, затем идёт в соседнюю. Состояние комнаты CONSOLIDATE.
const ROOM_ADVANCE_DELAY: float = 2.5
## Максимум тел в одном отряде натиска через коридор.
const PUSH_SQUAD_N: int = 5
## Состояние комнаты: противник держит комнату.
const ROOM_ST_HOSTILE := &"HOSTILE"
## Состояние комнаты: бой идёт, комната спорная.
const ROOM_ST_CONTESTED := &"CONTESTED"
## Состояние комнаты: игрок зачистил комнату.
const ROOM_ST_PLAYER := &"PLAYER"
## Состояние комнаты: отряд собирается идти следом.
const ROOM_ST_CONSOLIDATE := &"CONSOLIDATE"
## Уже «узко»: расталкивание только вдоль прохода, не в борт.
const HALL_SIDE_M: float = 3.0
## --- Стены и свет ---
## Высота стены комнаты.
const WALL_HEIGHT: float = 3.0
## Высота внутренней перегородки.
const PARTITION_HEIGHT: float = 1.15
## Толщина внутренней перегородки.
const PARTITION_THICK: float = 0.28
## Толщина стены комнаты.
const WALL_THICKNESS: float = 1.0
## Толщина пола.
const FLOOR_THICKNESS: float = 1.0
## Точка появления игрока в начале помещения.
const PLAYER_SPAWN: Vector3 = Vector3(0, 0, 0)
## Наклон камеры сверху в градусах.
const CAMERA_PITCH_DEGREES: float = 60.0
## Стартовая дистанция камеры до героя.
const CAMERA_DISTANCE: float = 24.0
## Ступени приближения камеры.
const CAMERA_ZOOM_STEPS: Array[float] = [16.0, 18.0, 20.0, 22.0, 24.0]
## Номер стартовой ступени приближения.
const CAMERA_ZOOM_START: int = 3
## Цвет фона за ареной.
const BACKGROUND_COLOR: Color = Color(0.02, 0.02, 0.025)
## Цвет рассеянного света.
const AMBIENT_COLOR: Color = Color(0.25, 0.25, 0.3)
## Сила рассеянного света.
const AMBIENT_ENERGY: float = 0.35
## Сила направленного света.
const LIGHT_ENERGY: float = 0.85
## Поворот направленного света вокруг вертикали.
const LIGHT_YAW_DEGREES: float = 45.0
## Высота направленного света над горизонтом.
const LIGHT_ELEVATION_DEGREES: float = 40.0
## Цвет пола по умолчанию.
const FLOOR_COLOR: Color = Color(0.08, 0.08, 0.09)
## Цвет стен по умолчанию.
const WALL_COLOR: Color = Color(0.14, 0.14, 0.16)

# Тело игрока и следование камеры.
## --- Тело игрока ---
## Радиус тела игрока.
const PLAYER_RADIUS: float = 0.4
## Высота тела игрока.
const PLAYER_HEIGHT: float = 1.6
## Зазор тела игрока над полом.
const PLAYER_FLOOR_CLEARANCE: float = 0.02
## Цвет тела игрока.
const PLAYER_COLOR: Color = Color(0.15, 0.95, 1.0)
## Сила свечения тела игрока.
const PLAYER_EMISSION_ENERGY: float = 2.0
## Размер указателя направления на теле игрока.
const PLAYER_NOSE_SIZE: Vector3 = Vector3(0.16, 0.16, 0.45)
## Вынос указателя направления от центра тела игрока.
const PLAYER_NOSE_OFFSET: float = 0.55
## Скорость догона камеры за героем.
const CAMERA_FOLLOW_SPEED: float = 8.0
## Доля ширины экрана: камера уходит к прицелу, курсор у края.
const CAMERA_LEAD_SHARE: float = 1.0 / 6.0
## Прыжок через низкое укрытие: длительность, высота дуги модели, запас за укрытием.
const VAULT_TIME: float = 0.5
## Высота дуги модели при прыжке через низкое укрытие.
const VAULT_ARC: float = 0.55
## Запас посадки за низким укрытием после прыжка.
const VAULT_LAND_PAD: float = 0.25
## Обзор неоткрытой комнаты: лучей через проём, не чаще смены клетки.
const FOG_RAYS: int = 3
## Высота глаз для лучей обзора неоткрытой комнаты.
const FOG_EYE_Y: float = 1.2
## Высота пола для лучей обзора неоткрытой комнаты.
const FOG_FLOOR_Y: float = 0.04
## Высота плоскости затемнения неоткрытой комнаты.
const FOG_PLANE_Y: float = 0.03
## Силуэт за стеной: приглушение цвета, без лучей на тело.
const SILHOUETTE_ALPHA: float = 0.42
## Сдвиг силуэта за стеной, чтобы не мерцал на поверхности.
const SILHOUETTE_BIAS: float = 0.002


## Шаг зума внутри массива, без выхода за края.
static func zoom_index(index: int) -> int:
	return clampi(index, 0, CAMERA_ZOOM_STEPS.size() - 1)


## Дистанция камеры на шаге зума.
static func zoom_distance(index: int) -> float:
	return CAMERA_ZOOM_STEPS[zoom_index(index)]


## Смещение камеры при данной дистанции.
static func camera_offset_at(distance: float) -> Vector3:
	var pitch: float = deg_to_rad(CAMERA_PITCH_DEGREES)
	return Vector3(0.0, distance * sin(pitch), distance * cos(pitch))


## --- Прицел ---
## Высота плоскости, в которую луч камеры ищет точку прицела.
const AIM_PLANE_Y: float = 0.0
## Минимальная дистанция точки прицела от героя.
const AIM_MIN_DISTANCE: float = 0.15
## Малый допуск луча прицела, чтобы не делить на ноль.
const AIM_RAY_EPSILON: float = 0.0001

# Тело пули.
## --- Пуля ---
## Вынос дула от центра тела игрока.
const MUZZLE_DISTANCE: float = 0.9
## Радиус тела пули.
const BULLET_RADIUS: float = 0.12
## Высота полёта пули над полом.
const BULLET_HEIGHT: float = 0.8
## Сколько секунд пуля живёт, если ни во что не попала.
const BULLET_LIFETIME: float = 3.0
## Цвет пули игрока.
const BULLET_COLOR: Color = Color(1.0, 0.82, 0.25)
## Цвет пули обычного патрона.
const RAW_BULLET_COLOR: Color = Color(0.78, 0.78, 0.8)
## Сила свечения пули.
const BULLET_EMISSION_ENERGY: float = 3.0
## Длина следа пули.
const TRACER_LENGTH: float = 0.7
## Толщина следа пули.
const TRACER_THICKNESS: float = 0.05
## Сдвиг пули от стены после рикошета, чтобы не застрять.
const RICOCHET_NUDGE: float = 0.08
## Сколько шагов проверки попадания пуля делает за кадр.
const BULLET_HIT_STEPS: int = 4
## Сколько пуль склад держит сразу.
const BULLET_POOL_LIMIT: int = 32
## Куда склад прячет неиспользуемую пулю.
const POOL_PARK_POSITION: Vector3 = Vector3(0.0, -100.0, 0.0)

# Враги и волны.
## --- Тело противника ---
## Радиус тела противника по умолчанию.
const ENEMY_RADIUS: float = 0.35
## Высота тела противника.
const ENEMY_HEIGHT: float = 1.4
## Высота глаз противника для луча взгляда.
const ENEMY_EYE_HEIGHT: float = 0.7
## Как часто тактика пересчитывает посты и слоты.
const TACTICS_TICK: float = 0.4
## Сколько ближних сразу могут бить игрока.
const MAX_MELEE_ATTACKERS: int = 3
## Жетоны ближнего боя по объектам склад, цех, двор.
const MELEE_TOKENS: Array = [3, 5, 8]
## Жетоны стрельбы по объектам склад, цех, двор.
const SHOT_TOKENS: Array = [3, 5, 7]
## Сколько лишних ближних получают жетон на долгой перезарядке.
const MELEE_RELOAD_EXTRA: int = 2
## Сколько стрелков сразу ведут огонь.
const MAX_SHOOTERS_ACTIVE: int = 3
## Радиус кольца окружения по умолчанию.
const RING_RADIUS: float = 4.0
# Упреждение, слоты окружения, тела. Калибруются при ручном тесте.
## Окно памяти хода игрока для упреждения.
const PREDICT_WINDOW: float = 0.25
## Разброс ошибки упреждения.
const LEAD_ERROR: float = 0.45
## Время упреждения боевика.
const LEAD_RUNNER: float = 0.6
## Время упреждения служебных собак.
const LEAD_SWARM: float = 0.4
## Время упреждения таранщика.
const LEAD_CHARGER: float = 0.93
## Время упреждения рывка командира.
const LEAD_BOSS_CHARGE: float = 1.55
## Время упреждения стрелка.
const LEAD_SHOOTER: float = 0.8
## Время упреждения гранатомётчика.
const LEAD_GRENADE: float = 1.7
## Сколько слотов окружения вокруг игрока.
const SLOT_COUNT: int = 10
## Минимальный угол между соседними слотами окружения.
const SLOT_MIN_ANGLE: float = 0.436332313
## Касательный сдвиг при занятии слота.
const SLOT_TANGENT: float = 1.15
## Радиус, внутри которого слот считается занятым вплотную.
const SLOT_CLOSE_RADIUS: float = 1.15
# 4,0 / 2,25 / 5,5, не 3,0 / 2,0 / 4,0: слоты шире тела+расталкивания, иначе пары режутся на
# CIRCLE_OVERLAP.
## Радиус слота окружения по виду противника.
## Боевик 4,0 м, служебные собаки 2,25 м, таранщик 5,5 м.
const SLOT_RADIUS: Dictionary = { &"runner": 4.0, &"swarm": 2.25, &"charger": 5.5 }
## Углы слотов окружения вокруг игрока.
const SLOT_BEARINGS: Array[float] = [
	0.0,
	0.384,
	-0.384,
	1.309,
	-1.309,
	1.833,
	-1.833,
	3.1416,
	2.618,
	-2.618,
]
## Радиус тела по виду противника.
const BODY_RADIUS: Dictionary = {
	## Радиус тела служебных собак.
	&"swarm": 0.25,
	## Радиус тела боевика.
	&"runner": 0.35,
	## Радиус тела стрелка.
	&"shooter": 0.35,
	## Радиус тела снайпера.
	&"sniper": 0.35,
	## Радиус тела гранатомётчика.
	&"grenadier": 0.35,
	## Радиус тела таранщика.
	&"charger": 0.45,
	## Радиус тела санинструктора.
	&"medic": 0.32,
}
## Сила расталкивания тел противника.
const SEPARATION_WEIGHT: float = 3.6
## Размер клетки, в которой тела считают соседей для расталкивания.
const APART_CELL: float = 2.0
## Доля боевиков, которые идут наперерез.
const RUNNER_INTERCEPT_SHARE: float = 0.6
## Дистанция, ближе которой боевик идёт прямо на игрока.
const RUNNER_DIRECT_RANGE: float = 3.0
## Угол смены захода боевика.
const RUNNER_SHIFT_ANGLE: float = 1.04719755
## Сколько боевик отходит после удара.
const RUNNER_PEEL_TIME: float = 0.85
## Шанс укуса служебной собаки при контакте.
const SWARM_BITE_CHANCE: float = 0.9
## Ближний край слота служебных собак.
const SWARM_SLOT_MIN: float = 1.5
## Дальний край слота служебных собак.
const SWARM_SLOT_MAX: float = 3.0
## Короткий отскок собаки после укуса.
const SWARM_BOUNCE_MIN: float = 1.5
## Длинный отскок собаки после укуса.
const SWARM_BOUNCE_MAX: float = 2.5
## Длительность рывка таранщика.
const CHARGER_DASH_TIME: float = 0.38
## Ближняя дистанция, с которой таранщик начинает рывок.
const CHARGER_MIN_RANGE: float = 5.0
## Дальняя дистанция, с которой таранщик начинает рывок.
const CHARGER_MAX_RANGE: float = 7.0
## Дистанция, на которой собака останавливается перед укусом.
const SWARM_STAND: float = 0.28
## Минимальный угол захода таранщика с фланга.
const CHARGER_FLANK_MIN: float = 0.785398
## Максимальный угол захода таранщика с фланга.
const CHARGER_FLANK_MAX: float = 1.570796
## Короткий отдых таранщика после рывка.
const CHARGER_REST_MIN: float = 1.0
## Длинный отдых таранщика после рывка.
const CHARGER_REST_MAX: float = 1.5
## Через сколько тел считают расталкивание, чтобы не грузить кадр.
const APART_STRIDE: int = 3
## Минимальный угол между линиями огня соседних стрелков.
const FIRE_MIN_ANGLE: float = 0.6981317
## Доля упреждения в прицеле стрелка.
const SHOOTER_LEAD_SHARE: float = 0.5
## Шанс, что стрелок сменит маршрут к посту.
const SHOOTER_ROUTE_CHANCE: float = 0.3
## Сколько стрелок идёт новым маршрутом.
const SHOOTER_ROUTE_TIME: float = 0.8
## Ближняя дистанция поста стрелка.
const SHOOTER_POST_MIN: float = 8.0
## Дальняя дистанция поста стрелка.
const SHOOTER_POST_MAX: float = 12.0
## Ближняя дистанция поста ветерана.
const ELITE_POST_MIN: float = 8.0
## Дальняя дистанция поста ветерана.
const ELITE_POST_MAX: float = 14.0
## Длительность ведения лазера снайпера.
const SNIPER_TRACK: float = 0.7
## Длительность фиксации лазера снайпера перед выстрелом.
const SNIPER_LOCK: float = 0.3
## Как часто снайпер меняет пост.
const SNIPER_REPOST: float = 6.0
## Ближняя дистанция поста снайпера.
const SNIPER_POST_MIN: float = 12.0
## Дальняя дистанция поста снайпера.
const SNIPER_POST_MAX: float = 22.0
## Скорость пули снайпера.
const SNIPER_BULLET_SPEED: float = 36.0
## Доля упреждения в броске гранатомётчика.
const GRENADE_PRED_SHARE: float = 0.6
## Длительность метки на полу перед падением гранаты.
const GRENADE_FLOOR_WARN: float = 0.6
## Ближняя дистанция поста гранатомётчика.
const GRENADE_POST_MIN: float = 10.0
## Дальняя дистанция поста гранатомётчика.
const GRENADE_POST_MAX: float = 16.0
## Ближняя дистанция поста тяжёлого штурмовика.
const HEAVY_POST_MIN: float = 10.0
## Дальняя дистанция поста тяжёлого штурмовика.
const HEAVY_POST_MAX: float = 16.0
## Длительность замаха очереди тяжёлого штурмовика.
const HEAVY_WIND: float = 0.7
## Число выстрелов в очереди тяжёлого штурмовика.
const HEAVY_BURST: int = 12
## Урон одного выстрела тяжёлого штурмовика.
const HEAVY_DAMAGE: int = 4
## Пауза между выстрелами очереди тяжёлого штурмовика.
const HEAVY_GAP: float = 0.25
## Длительность перезарядки тяжёлого штурмовика.
const HEAVY_RELOAD: float = 2.5
## Дистанция, ближе которой тяжёлый штурмовик переходит в ближний бой.
const HEAVY_CLOSE: float = 3.0
## Скорость поворота тяжёлого штурмовика.
const HEAVY_TURN: float = 1.15
## Разброс очереди тяжёлого штурмовика.
const HEAVY_SPREAD: float = 0.14
## Длительность замаха очереди бойца со щитом.
const SHIELD_WIND: float = 0.5
## Число выстрелов в очереди бойца со щитом.
const SHIELD_BURST: int = 3
## Урон одного выстрела бойца со щитом.
const SHIELD_DAMAGE: int = 6
## Пауза между выстрелами очереди бойца со щитом.
const SHIELD_GAP: float = 0.3
## Сколько боец со щитом держит щит после очереди.
const SHIELD_HANG: float = 1.0
## Длительность перезарядки бойца со щитом.
const SHIELD_RELOAD: float = 2.5
## Число выстрелов в очереди ветерана.
const ELITE_BURST: int = 3
## Урон одного выстрела ветерана.
const ELITE_DAMAGE: int = 8
## Пауза между выстрелами очереди ветерана.
const ELITE_GAP: float = 0.2
## Пауза между очередями ветерана.
const ELITE_WAIT: float = 2.0
## Короткая пауза перед сменой поста ветерана.
const ELITE_REPOST_MIN: float = 3.0
## Длинная пауза перед сменой поста ветерана.
const ELITE_REPOST_MAX: float = 5.0
## Разброс очереди ветерана.
const ELITE_SPREAD: float = 0.028
## Дистанция, ближе которой ветеран бьёт вблизи.
const ELITE_CLOSE: float = 3.0
## Шанс удара щитом у ветерана вблизи.
const ELITE_BASH_CHANCE: float = 0.25
## Радиус влияния офицера на своих.
const OFFICER_AURA: float = 7.0
## Прибавка скорости своим в радиусе офицера.
const OFFICER_SPEED_BONUS: float = 0.2
## Насколько офицер сокращает паузу своим.
const OFFICER_WAIT_CUT: float = 0.15
## Число выстрелов в очереди офицера.
const OFFICER_BURST: int = 2
## Урон одного выстрела офицера.
const OFFICER_DAMAGE: int = 5
## Пауза между очередями офицера.
const OFFICER_WAIT: float = 3.0
## Дистанция, ближе которой офицер отходит.
const OFFICER_CLOSE: float = 3.0
## Радиус взрыва заряда сапёра-диверсанта.
const SABOTEUR_BLAST_RADIUS: float = 1.4
## Длительность проверки кружения игрока.
const CIRCLE_CHECK_TIME: float = 40.0
## Радиус круга, внутри которого считают кружение.
const CIRCLE_RADIUS: float = 6.0
## Порог разброса углов при кружении.
const CIRCLE_ANGLE_STD: float = 60.0
## Доля противника сзади при кружении.
const CIRCLE_REAR_SHARE: float = 0.4
## Дистанция ближнего хвоста при кружении.
const CIRCLE_REAR_NEAR: float = 2.0
## Допустимое число наложений тел при кружении.
const CIRCLE_OVERLAP_PAIRS: int = 0
## Минимальный урон игроку за окно кружения.
const CIRCLE_DAMAGE_MIN: int = 15
## Только (б) доля сзади и (в) ближний хвост. (а)(г)(д) — приёмка.
const CIRCLE_CALIBRATE: bool = true
## Через сколько секунд кружения начинают считать наложения.
const CIRCLE_OVERLAP_AFTER: float = 10.0
## Потолок живых тел для замера кадра.
const PERF_LIVE: int = 40
## Замер кадра на потолке двора. Приёмка: худший шаг физики ≤ PERF_FRAME_MS, среднее процессора ≤
## PERF_CPU_MS.
const PERF_BODIES: int = 50
## Потолок худшего шага физики в миллисекундах.
const PERF_FRAME_MS: float = 16.67
## Потолок среднего времени кадра процессора в миллисекундах.
const PERF_CPU_MS: float = 13.0
## Навигация 20 Гц (каждый 3-й кадр физики при 60). Паузы атаки — каждый кадр. Физика 60 Гц.
const AI_STRIDE: int = 3
## Дальше этой дистанции: без враг–враг, без лучей взгляда, без расталкивания.
const LOD_FAR: float = 25.0
## Сколько секунд держится прошлый ответ проверки взгляда.
const SEE_CACHE: float = 0.15
## Без жетона дальше этого — покой как на посту.
const TOKEN_REST: float = 8.0
## Сколько раз тело противника скользит вдоль стены за шаг.
const ENEMY_MAX_SLIDES: int = 2
## Наборы числа тел для проверки нагрузки.
const STRESS_PACK: Array[int] = [20, 30, 40, 50]
## Сколько путей карта считает за один такт.
const PATHS_PER_TICK: int = 4

## --- Навигация ---
## Поле расстояний по клеткам 2 м. Пересчёт 0,3 с. Просвет меряется отдельно, шаг 0,4 м.
const NAV_FLOW_TICK: float = 0.3
## Шаг замера просвета на карте пути.
const NAV_CLEARANCE_STEP: float = 0.4
## Ширина, ниже которой проход считается узким.
const NAV_NARROW_M: float = 2.4
## Насколько тело уступает в узком проходе.
const NAV_YIELD: float = 0.7
## G-fix1: уступание в узком проходе выключено — не заканчивалось и обнуляло скорость.
const NAV_YIELD_ENABLE: bool = false
## Сколько секунд без сдвига считают застреванием.
const NAV_NO_PROGRESS: float = 1.0
## Множитель скорости широкого тела в узком проходе.
const NAV_WIDE_SQUEEZE: float = 0.6
## Насколько путь фланга может быть длиннее прямого.
const NAV_FLANK_STRETCH: float = 1.8
## Штраф клетки при обходе флангом.
const NAV_FLANK_PENALTY: float = 4.0
## G-fix1: третья карта фланга выключена. Слоты фланга не тянут в сторону от поля.
const NAV_FLANK_ENABLE: bool = false
## Менять цель слота только если новая ближе хотя бы на столько метров.
const NAV_GOAL_GAIN: float = 2.2
## Бесконечность поля расстояний на карте пути.
const NAV_INF: float = 100000.0
## Выстрел слышен во всём помещении. 80 м покрывает текущую арену; взрыв и бег не трогаем.
const NAV_HEAR_SHOT: float = 80.0
## Сколько секунд тактика ждёт, прежде чем считать тело застрявшим.
const TACTICS_STUCK: float = 1.5
## Окно наблюдения за поведением игрока.
const TACTIC_WINDOW: float = 6.0
## Дистанция, ближе которой игрок считается спрятанным за укрытием.
const HIDE_DISTANCE: float = 1.8
## Скорость, ниже которой игрок считается стоящим.
const STILL_SPEED: float = 0.4
## Роль тактики по виду противника.
const TACTIC_ROLES: Dictionary = {
	## Боевик давит сближением.
	&"runner": &"pressure",
	## Таранщик давит рывком.
	&"charger": &"pressure",
	## Служебные собаки давят стаей.
	&"swarm": &"pressure",
	## Стрелок держит огневую точку.
	&"shooter": &"fire",
	## Снайпер держит дальнюю точку.
	&"sniper": &"fire",
	## Санинструктор поддерживает своих.
	&"medic": &"support",
	## Радист поддерживает вызовом.
	&"summoner": &"support",
	## Офицер поддерживает аурой.
	&"officer": &"support",
	## Тяжёлый штурмовик держит огневую точку.
	&"heavy": &"fire",
	## Боец со щитом держит фронт.
	&"shield": &"tank",
	## Ветеран держит огневую точку.
	&"elite": &"fire",
	## Гранатомётчик бьёт по площади.
	&"grenadier": &"grenade",
	## Подрывник ломает укрытие телом.
	&"sapper": &"breaker",
	## Сапёр-диверсант ломает укрытие зарядом.
	&"saboteur": &"breaker",
}
## Ответ тактики на поведение игрока.
const TACTIC_REACT: Dictionary = {
	## Игрок прячется: ломают укрытие и заходят с фланга.
	&"hide": {
		&"when": "прячется",
		&"answer": "гранатомётчики и подрывники бьют укрытие, боевики заходят с фланга",
		&"flank": true,
		&"cover": true,
	},
	## Игрок кружит: стрелки режут путь упреждением и меняют точки.
	&"circle": {
		&"when": "кружит",
		&"answer": "стрелки перерезают путь упреждением и меняют точки",
		&"lead": 0.35,
		&"repost": true,
	},
	## Игрок стоит: кольцо сжимается, снайпер бьёт первым.
	&"still": {
		&"when": "стоит",
		&"answer": "давление сжимает кольцо, снайпер бьёт первым",
		&"sniper": true,
		&"pressure": true,
		&"ring": 0.75,
	},
	## Игрок давит: отдельного ответа нет, роли работают как обычно.
	&"press": { },
	## Игрок на долгой перезарядке: ближних больше.
	&"reload": {
		&"when": "долгая перезарядка",
		&"answer": "ближних больше, пока перезарядка идёт",
		&"melee_extra": MELEE_RELOAD_EXTRA,
	},
}
## Длина пробы вперёд при обходе препятствия.
const ENEMY_PROBE_DISTANCE: float = 2.2
## Шаг смещения при заходе с фланга.
const ENEMY_FLANK_STEP: float = 2.0
## Размер указателя направления на теле противника.
const ENEMY_NOSE_SIZE: Vector3 = Vector3(0.14, 0.14, 0.4)
## Вынос указателя направления от центра тела противника.
const ENEMY_NOSE_OFFSET: float = 0.45
## Сила свечения тела противника.
const ENEMY_EMISSION_ENERGY: float = 1.6
## Цвет тела боевика.
const RUNNER_COLOR: Color = Color(1.0, 0.16, 0.18)
## Цвет тела стрелка.
const SHOOTER_COLOR: Color = Color(1.0, 0.45, 0.08)
## Дальность рукопашного удара боевика.
const RUNNER_MELEE_RANGE: float = 1.3
## Цвет пули противника.
const ENEMY_BULLET_COLOR: Color = Color(1.0, 0.4, 0.12)
## Отступ точки появления от края арены.
const SPAWN_EDGE_INSET: float = 1.5
## Минимальная дистанция появления противника от игрока.
const SPAWN_MIN_PLAYER_DISTANCE: float = 8.0
## Сколько раз ищут свободную точку появления.
const SPAWN_ATTEMPTS: int = 4
## Сколько сторон у квадратной арены для появления групп.
const ARENA_SIDE_COUNT: int = 4
## --- Пункт снабжения ---
## Ширина панели пункта снабжения.
const SHOP_PANEL_WIDTH: float = 540.0
## Высота панели пункта снабжения.
const SHOP_PANEL_HEIGHT: float = 640.0
## Внутренний отступ панели пункта снабжения.
const SHOP_PANEL_PADDING: float = 16.0
## Зазор между строками пункта снабжения.
const SHOP_ROW_GAP: float = 8.0
## Высота кнопки пункта снабжения.
const SHOP_BUTTON_HEIGHT: float = 40.0
## Цвет панели пункта снабжения.
const SHOP_PANEL_COLOR: Color = Color(0.08, 0.09, 0.12, 0.94)
## Кегль заголовка итога операции.
const HUD_END_FONT_SIZE: int = 48

## --- Панель боя ---
# Интерфейс.
## Слой холста панели боя.
const HUD_CANVAS_LAYER: int = 20
## Ширина панели боя.
const HUD_PANEL_WIDTH: float = 320.0
## Нижний отступ панели боя.
const HUD_BOTTOM_MARGIN: float = 28.0
## Сдвиг панели боя от низа экрана.
const HUD_BOTTOM_OFFSET: float = 210.0
## Высота полоски здоровья и брони.
const HUD_BAR_HEIGHT: float = 16.0
## Кегль числа патронов.
const HUD_AMMO_FONT_SIZE: int = 42
## Кегль служебных строк панели боя.
const HUD_INFO_FONT_SIZE: int = 20
## Цвет текста панели боя.
const HUD_TEXT_COLOR: Color = Color(0.95, 0.95, 0.95)
## Цвет фона полоски здоровья.
const HUD_BAR_BG_COLOR: Color = Color(0.12, 0.12, 0.14)
## Цвет всплывающего числа при лечении.
const HUD_GAIN_COLOR: Color = Color(0.45, 0.95, 0.55)
## Цвет всплывающего числа при уроне.
const HUD_LOSS_COLOR: Color = Color(1.0, 0.45, 0.35)
## Цвет клетки бронебойного патрона.
const AP_CELL_COLOR: Color = Color(0.95, 0.78, 0.28)
## Цвет клетки обычного патрона.
const RAW_CELL_COLOR: Color = Color(0.55, 0.55, 0.58)
## Кегль всплывающего числа урона.
const HUD_POPUP_FONT_SIZE: int = 28
## Сколько живёт всплывающее число.
const HUD_POPUP_LIFETIME: float = 1.0
## Насколько всплывающее число поднимается.
const HUD_POPUP_RISE: float = 48.0
## Шаг стопки всплывающих чисел.
const HUD_POPUP_STACK: float = 32.0
## Цвет затемнения при паузе.
const HUD_DIM_COLOR: Color = Color(0.0, 0.0, 0.0, 0.55)
## Кегль заголовка паузы.
const HUD_PAUSE_FONT_SIZE: int = 48
## Ширина панели итога.
const HUD_END_PANEL_WIDTH: float = 420.0
## Высота панели итога.
const HUD_END_PANEL_HEIGHT: float = 220.0
## Доля края экрана, которую интерфейс не занимает.
const UI_SAFE_MARGIN: float = 0.025
## Минимальный отступ интерфейса от края в точках.
const UI_SAFE_MIN: float = 20.0
## Нижний предел масштаба интерфейса.
const UI_SCALE_MIN: float = 0.8
## Верхний предел масштаба интерфейса.
const UI_SCALE_MAX: float = 1.5
## Высота экрана, от которой считают масштаб интерфейса.
const UI_BASE_HEIGHT: float = 1080.0
## Кегль обычного текста интерфейса.
const UI_TEXT_PX: int = 18
## Кегль числа патронов в интерфейсе.
const UI_AMMO_PX: int = 32
## Радиус проявления подписи у края экрана.
const UI_FADE_RADIUS: float = 140.0
## Длительность появления баннера.
const UI_BANNER_IN: float = 0.25
## Сколько баннер держится на экране.
const UI_BANNER_HOLD: float = 2.5
## Непрозрачность панели интерфейса.
const UI_PANEL_ALPHA: float = 0.62
## Длительность проявления панели интерфейса.
const UI_PANEL_FADE: float = 0.35
## Минимальный кегль мировой подписи.
const LABEL_MIN_PX: int = 16
## Кегль мировой подписи.
const LABEL_FONT_PX: int = 22
## Дистанция, ближе которой мировая подпись видна.
const LABEL_SHOW_DIST: float = 7.0
## Дистанция, на которой мировая подпись начинает гаснуть.
const LABEL_FADE_DIST: float = 5.0
## Сколько мировых подписей видно сразу.
const LABEL_MAX_VISIBLE: int = 6
## Толщина обводки мировой подписи.
const LABEL_OUTLINE: int = 4
## Предел длины заголовка мировой подписи.
const LABEL_TITLE_CHARS: int = 24
## Предел длины строки действия мировой подписи.
const LABEL_ACTION_CHARS: int = 36

# Новые числа. Старые урон, скорости, время перезарядки и цены обоймы не менять.
## --- Эффекты ---
## Сколько вспышек склад эффектов держит сразу.
const FX_POOL_LIMIT: int = 48
## Сколько следов на полу склад держит сразу.
const DECAL_POOL_LIMIT: int = 24
## Сколько гильз склад держит сразу.
const CASING_POOL_LIMIT: int = 16
## Сколько обломков склад держит сразу.
const DEBRIS_POOL_LIMIT: int = 20
## Сколько живёт вспышка попадания.
const FX_LIFETIME: float = 0.45
## Сколько живёт гильза на полу.
const CASING_LIFETIME: float = 2.5
## Сколько живут обломки.
const DEBRIS_LIFETIME: float = 4.0
## Сколько живёт след на полу.
const DECAL_LIFETIME: float = 8.0
## Этап 26, 1.3: лужи и расчленение — декор без таймера, живут до конца помещения, пул с
## лимитом вытесняет самый старый след, когда лимит исчерпан (см. combat/pool.gd).
const BLOOD_POOL_LIMIT: int = 40
## Сколько следов расчленения склад держит сразу.
const GORE_POOL_LIMIT: int = 24
## Цвет лужи крови.
const BLOOD_COLOR: Color = Color(0.4, 0.02, 0.03)
## Высота следа крови над полом.
const GORE_FLOOR_Y: float = 0.08
## Сила вспышки света у дула.
const MUZZLE_LIGHT_ENERGY: float = 2.4
## Длительность вспышки света у дула.
const MUZZLE_LIGHT_TIME: float = 0.05
## Сила тряски камеры от выстрела.
const SHAKE_SHOT: float = 0.04
## Сила тряски камеры от разрушения укрытия.
const SHAKE_BREAK: float = 0.12
## Сила тряски камеры от взрыва.
const SHAKE_BLAST: float = 0.28
## Как быстро гаснет тряска камеры.
const SHAKE_DECAY: float = 1.4
## Замедление времени в момент попадания.
const HIT_STOP_SCALE: float = 0.2
## Длительность замедления при попадании.
const HIT_STOP_TIME: float = 0.045
## Потолок длительности замедления при попадании.
const HIT_STOP_CAP: float = 0.07
## Длительность вспышки тела при попадании.
const HIT_FLASH_TIME: float = 0.06
## Как быстро гаснет отдача.
const RECOIL_DECAY: float = 0.7
## Потолок накопленной отдачи.
const RECOIL_CAP: float = 0.4
## Замедление времени при ударе по командиру.
const BOSS_SLOW_SCALE: float = 0.82
## Длительность замедления при ударе по командиру.
const BOSS_SLOW_TIME: float = 0.04
## Потолок искр при среднем качестве эффектов.
const SPARK_CAP_MID: int = 12
## Потолок искр при высоком качестве эффектов.
const SPARK_CAP_HIGH: int = 24
## Случайный сдвиг высоты звука выстрела.
const PITCH_WOBBLE: float = 0.04
## --- Звук ---
## Звук выстрела. Стартовые, калибруются. Пик буфера не выше SOUND_PEAK.
const SOUND_RATE: int = 22050
## Потолок громкости звукового буфера.
const SOUND_PEAK: float = 0.9
## Длительность нарастания звука выстрела.
const SOUND_ATTACK_S: float = 0.018
## Длительность эха выстрела.
const SOUND_ECHO_S: float = 0.14
## Опорная дистанция затухания звука.
const SOUND_DIST_REF: float = 1.4
## Громкость звука, прошедшего через стену.
const SOUND_WALL_GAIN: float = 0.38
## Срез высоких частот звука за стеной.
const SOUND_WALL_LP: float = 0.12
## Насколько глушитель снижает громкость выстрела.
const SOUND_SUPPRESS_DB: float = -7.0
## Пауза, после которой очередь штурмовой считается новой.
const SOUND_RIFLE_RESET_S: float = 0.28
## Дистанция, ближе которой выстрел звучит без затухания.
const SOUND_NEAR_M: float = 1.2
## Укорочение хвоста звука очереди штурмовой.
const SOUND_RIFLE_BURST_TRIM: float = 0.72
## Громкость звука очереди штурмовой.
const SOUND_RIFLE_BURST_GAIN: float = 0.86
## Укорочение хвоста звука автоматического огня штурмовой.
const SOUND_RIFLE_AUTO_TRIM: float = 0.70
## Громкость первого выстрела автоматического огня.
const SOUND_RIFLE_AUTO_GAIN0: float = 0.82
## Громкость последующих выстрелов автоматического огня.
const SOUND_RIFLE_AUTO_GAIN1: float = 0.18
## Сила низкого толчка автоматического огня.
const SOUND_RIFLE_AUTO_THUMP: float = 0.12
## Длительность свиста пули.
const SOUND_WHISTLE_S: float = 0.18
## Начальная частота свиста пули.
const SOUND_WHISTLE_HZ0: float = 1400.0
## Конечная частота свиста пули.
const SOUND_WHISTLE_HZ1: float = 700.0
## Громкость свиста пули.
const SOUND_WHISTLE_G: float = 0.16
## Задержка звука отдельных дробин.
const SOUND_PELLET_DELAY_S: float = 0.028
## Громкость звука осколков.
const SOUND_SHARD_G: float = 0.14
## Ствол: инициал, толчок, резонанс, эхо. Поле seconds — длина базы в секундах.
const SOUND_GUN: Dictionary = {
	## Звук выстрела револьвера.
	&"revolver": {
		"init_s": 0.048, "init_hp": 700.0, "thump_hz": 68.0, "thump_s": 0.11, "thump_g": 0.88,
		"res_hz": 1350.0, "res_s": 0.13, "res_g": 0.32, "echo_g": 0.18, "peak": 0.84, "seconds": 0.30,
	},
	## Звук выстрела пистолета-пулемёта.
	&"smg": {
		"init_s": 0.022, "init_hp": 1800.0, "thump_hz": 110.0, "thump_s": 0.05, "thump_g": 0.28,
		"res_hz": 2800.0, "res_s": 0.08, "res_g": 0.42, "echo_g": 0.10, "peak": 0.62, "seconds": 0.14,
	},
	## Звук выстрела штурмовой винтовки.
	&"rifle": {
		"init_s": 0.036, "init_hp": 900.0, "thump_hz": 82.0, "thump_s": 0.08, "thump_g": 0.62,
		"res_hz": 1900.0, "res_s": 0.12, "res_g": 0.48, "echo_g": 0.16, "peak": 0.78, "seconds": 0.24,
	},
	## Звук выстрела дробовика.
	&"shotgun": {
		"init_s": 0.050, "init_hp": 500.0, "thump_hz": 62.0, "thump_s": 0.12, "thump_g": 0.92,
		"res_hz": 1200.0, "res_s": 0.16, "res_g": 0.30, "echo_g": 0.24, "peak": 0.88, "seconds": 0.34,
	},
	## Звук выстрела полуавтоматической снайперской винтовки.
	&"dmr": {
		"init_s": 0.028, "init_hp": 1600.0, "thump_hz": 90.0, "thump_s": 0.07, "thump_g": 0.55,
		"res_hz": 2600.0, "res_s": 0.11, "res_g": 0.50, "echo_g": 0.14, "peak": 0.80, "seconds": 0.22,
	},
	## Звук выстрела снайперской винтовки.
	&"sniper_rifle": {
		"init_s": 0.042, "init_hp": 750.0, "thump_hz": 64.0, "thump_s": 0.12, "thump_g": 0.90,
		"res_hz": 1750.0, "res_s": 0.15, "res_g": 0.40, "echo_g": 0.36, "peak": 0.90, "seconds": 0.40,
	},
	## Звук выстрела пулемёта.
	&"machine_gun": {
		"init_s": 0.040, "init_hp": 800.0, "thump_hz": 74.0, "thump_s": 0.10, "thump_g": 0.70,
		"res_hz": 1500.0, "res_s": 0.14, "res_g": 0.34, "echo_g": 0.12, "peak": 0.76, "seconds": 0.26,
	},
	## Звук выстрела гранатомёта.
	&"launcher": {
		"init_s": 0.055, "init_hp": 400.0, "thump_hz": 60.0, "thump_s": 0.12, "thump_g": 0.95,
		"res_hz": 1100.0, "res_s": 0.18, "res_g": 0.28, "echo_g": 0.22, "peak": 0.88, "seconds": 0.42,
	},
}
## Патрон меняет инициал, резонанс и хвост.
const SOUND_AMMO: Dictionary = {
	## Обычный патрон: звук без поправки.
	&"fmj": { "init_mul": 1.0, "res_mul": 1.0, "res_hz": 1.0, "tail_s": 0.0, "tail_g": 0.0, "thump_mul": 1.0, "dur_mul": 1.0 },
	## Бронебойный патрон: короче и выше резонанс.
	&"ap": { "init_mul": 0.72, "res_mul": 1.40, "res_hz": 1.28, "tail_s": 0.0, "tail_g": 0.0, "thump_mul": 0.92, "dur_mul": 0.86 },
	## Зажигательный патрон: хвост горения.
	&"fire": { "init_mul": 0.90, "res_mul": 0.95, "res_hz": 1.05, "tail_s": 0.22, "tail_g": 0.28, "thump_mul": 1.0, "dur_mul": 1.0 },
	## Фугасный патрон: сильнее толчок и хвост.
	&"he": { "init_mul": 1.15, "res_mul": 0.70, "res_hz": 0.75, "tail_s": 0.18, "tail_g": 0.22, "thump_mul": 1.35, "dur_mul": 1.08 },
	## Шрапнель: выше резонанс и короткий хвост.
	&"shrap": { "init_mul": 0.85, "res_mul": 1.20, "res_hz": 1.45, "tail_s": 0.16, "tail_g": 0.20, "thump_mul": 0.88, "dur_mul": 1.0 },
}
## Боевые звуки кроме выстрела игрока. Стартовые, калибруются. Пик тот же SOUND_PEAK.
const SOUND_FX_ENEMY_GAIN: float = 0.72
## Громкость звука перезарядки.
const SOUND_FX_RELOAD_GAIN: float = 0.55
## Громкость звука попадания.
const SOUND_FX_HIT_GAIN: float = 0.62
## Громкость звука взрыва.
const SOUND_FX_BLAST_GAIN: float = 0.88
## Громкость щелчка пустого ствола.
const SOUND_FX_DRY_GAIN: float = 0.42
## Длительность звука луча.
const SOUND_FX_BEAM_S: float = 0.09
## Сила толчка лёгкого тела пулей.
const JERK_LIGHT: float = 1.6
## Сила толчка тяжёлого тела пулей.
const JERK_HEAVY: float = 0.4
## Сила затемнения краёв экрана.
const VIGNETTE_ALPHA: float = 0.45
## Радиус подавления огнём пулемёта.
const SUPPRESS_RADIUS: float = 1.4
## Тряска прицела при подавлении.
const SUPPRESS_SHAKE: float = 0.08
## Прирост разброса за выстрел штурмовой.
const SPREAD_STEP: float = 0.012
## Потолок разброса штурмовой.
const SPREAD_MAX: float = 0.08
## Добавка разброса за ход.
const SPREAD_MOVE: float = 0.03
## Скорость схода разброса в покое.
const SPREAD_RECOVER: float = 0.06
## Сила свечения ярких поверхностей.
const GLOW_INTENSITY: float = 0.45
## Плотность тумана. Сейчас туман выключен, число оставлено.
const FOG_DENSITY: float = 0.018

## --- Прочность материалов ---
## Прочность металлического укрытия.
const METAL_HP: int = 180
## Прочность деревянного укрытия.
const WOOD_HP: int = 90
## Прочность топливной бочки. Одного попадания хватает.
const BARREL_HP: int = 1
## --- Взрыв ---
## Радиус взрыва.
const BLAST_RADIUS: float = 3.2
## Урон взрыва по противнику.
const BLAST_DAMAGE: int = 40
## Вражеский взрыв по игроку. Бочка и свой взрыв — BARREL_PLAYER_DAMAGE и свой урон.
const BLAST_PLAYER_DAMAGE: int = 18
## Урон взрыва бочки по игроку.
const BARREL_PLAYER_DAMAGE: int = 40
## Урон взрыва по укрытию.
const BLAST_COVER_DAMAGE: int = 90
## Урон ручной гранаты по укрытию.
const PLAYER_GRENADE_COVER: int = 90
## Сколько целей считают луч защиты за один взрыв. Лишние в радиусе не режутся.
const BLAST_RAY_CAP: int = 24
## Слоёв укрытия на линии: каждый режет урон цели вдвое.
const BLAST_COVER_LAYERS: int = 3
## Урон удара командира по крупному укрытию.
const COVER_SMASH: int = 180
## Радиус цепного подрыва соседних бочек.
const BARREL_CHAIN_RADIUS: float = 3.4

## --- Роли противника ---
## Здоровье тяжёлого штурмовика.
const HEAVY_HP: int = 96
## Скорость хода тяжёлого штурмовика.
const HEAVY_SPEED: float = 1.8
## Доля урона, которую держит броня тяжёлого штурмовика.
const HEAVY_ARMOR: float = 0.45
## Прочность передней пластины тяжёлого штурмовика.
const HEAVY_PLATE_FRONT: int = 18
## Прочность боковой пластины тяжёлого штурмовика.
const HEAVY_PLATE_SIDE: int = 10
## Здоровье бойца со щитом.
const SHIELD_HP: int = 50
## Прочность щита.
const SHIELD_POOL: int = 48
## Скорость хода бойца со щитом.
const SHIELD_SPEED: float = 2.2
## Насколько щит должен смотреть на удар, чтобы закрыть.
const SHIELD_BLOCK_DOT: float = 0.35
## Время полёта гранаты до взрыва.
const GRENADE_TIME: float = 1.1
## Длительность предупреждения перед взрывом гранаты.
const GRENADE_WARN: float = 0.45
## Пауза между бросками гранатомётчика.
const GRENADE_INTERVAL: float = 3.2
## Здоровье подрывника.
const SAPPER_HP: int = 45
## Скорость хода подрывника.
const SAPPER_SPEED: float = 4.2
## Дистанция подрыва заряда подрывника.
const SAPPER_BLAST_RANGE: float = 1.6
## --- Замах ---
## Длительность показа замаха по умолчанию.
const TELEGRAPH_TIME: float = 0.40
## Минимальная длительность замаха.
const TELEGRAPH_MIN: float = 0.4
## Цвет метки удара на полу.
const TELEGRAPH_FLOOR: Color = Color(1.0, 0.12, 0.08)
## Цвет линии направления удара.
const TELEGRAPH_LINE: Color = Color(1.0, 0.45, 0.08)
## Цвет вспышки замаха.
const TELEGRAPH_FLASH: Color = Color(1.0, 1.0, 1.0)
## Потолок пуль противника на поле.
const ENEMY_BULLET_CAP: int = 40
## Сколько стрелок края экрана показывают противника вне кадра.
const EDGE_ARROW_COUNT: int = 5
## Отступ стрелок края от границы экрана.
const EDGE_ARROW_MARGIN: float = 28.0
## Карточки замаха: длительность, вид метки, жетон, высота звука.
const TELEGRAPHS: Dictionary = {
	## Замах рывка боевика.
	&"runner_dash": { "warn": 0.45, "visual": &"flash", "token": &"melee", "hz": 180.0 },
	## Замах очереди стрелка.
	&"shooter_burst": { "warn": 0.45, "visual": &"line", "token": &"shot", "hz": 440.0 },
	## Замах очереди тяжёлого штурмовика.
	&"heavy_burst": { "warn": 0.7, "visual": &"flash", "token": &"shot", "hz": 95.0 },
	## Замах очереди бойца со щитом.
	&"shield_burst": { "warn": 0.5, "visual": &"flash", "token": &"shot", "hz": 240.0 },
	## Замах удара щитом.
	&"shield_bash": { "warn": 0.45, "visual": &"floor", "token": &"melee", "hz": 260.0 },
	## Замах очереди ветерана.
	&"elite_burst": { "warn": 0.45, "visual": &"flash", "token": &"shot", "hz": 310.0 },
	## Замах удара ветерана.
	&"elite_bash": { "warn": 0.45, "visual": &"floor", "token": &"melee", "hz": 310.0 },
	## Замах очереди офицера без жетона.
	&"officer_burst": { "warn": 0.45, "visual": &"flash", "token": &"", "hz": 280.0 },
	## Замах броска гранаты.
	&"grenade_lob": { "warn": 0.45, "visual": &"floor", "token": &"shot", "hz": 120.0 },
	## Замах броска гранаты в предсказанную точку.
	&"grenade_pred": { "warn": 0.6, "visual": &"floor", "token": &"shot", "hz": 120.0 },
	## Замах взрыва подрывника.
	&"sapper_blast": { "warn": 0.45, "visual": &"floor", "token": &"", "hz": 150.0 },
	## Укус служебных собак без предупреждения.
	&"swarm_bite": {
		"warn": 0.0,
		"visual": &"none",
		"token": &"melee",
		"hz": 700.0,
		"exempt": true,
	},
	## Замах рывка таранщика.
	&"charger_dash": { "warn": 0.55, "visual": &"flash", "token": &"melee", "hz": 230.0 },
	## Замах лазера снайпера.
	&"sniper_laser": { "warn": 1.0, "visual": &"line", "token": &"shot", "hz": 760.0 },
	## Замах портала радиста.
	&"summon_portal": { "warn": 1.5, "visual": &"floor", "token": &"", "hz": 360.0 },
	## Замах фитиля сапёра-диверсанта.
	&"saboteur_fuse": { "warn": 3.0, "visual": &"floor", "token": &"", "hz": 170.0 },
	## Замах удара командира вблизи.
	&"boss_melee": { "warn": 0.45, "visual": &"floor", "token": &"", "hz": 85.0 },
	## Замах рывка командира.
	&"boss_charge": { "warn": 0.85, "visual": &"flash", "token": &"", "hz": 90.0 },
	## Замах очереди командира.
	&"boss_burst": { "warn": 0.6, "visual": &"floor", "token": &"", "hz": 95.0 },
	## Замах удара командира по площади.
	&"boss_slam": { "warn": 0.85, "visual": &"floor", "token": &"", "hz": 80.0 },
	## Замах выстрела командира.
	&"boss_shot": { "warn": 0.50, "visual": &"line", "token": &"", "hz": 200.0 },
	## Замах навесного снаряда командира.
	&"boss_lob": { "warn": 0.45, "visual": &"floor", "token": &"", "hz": 190.0 },
	## Замах портала командира.
	&"boss_portal": { "warn": 1.0, "visual": &"floor", "token": &"", "hz": 330.0 },
	## Замах луча командира.
	&"boss_laser": { "warn": 1.0, "visual": &"line", "token": &"", "hz": 800.0 },
	## Замах рывка командира с исчезновением.
	&"boss_blink": { "warn": 0.70, "visual": &"flash", "token": &"", "hz": 540.0 },
	## Замах ломающего луча командира.
	&"boss_break": { "warn": 1.0, "visual": &"line", "token": &"", "hz": 640.0 },
}
## Какие удары есть у вида противника и стиля командира.
const ATTACKS_FOR: Dictionary = {
	## Удары боевика.
	&"runner": [&"runner_dash"],
	## Удары стрелка.
	&"shooter": [&"shooter_burst"],
	## Удары тяжёлого штурмовика.
	&"heavy": [&"heavy_burst"],
	## Удары бойца со щитом.
	&"shield": [&"shield_burst", &"shield_bash"],
	## Удары ветерана.
	&"elite": [&"elite_burst", &"elite_bash"],
	## Удары офицера.
	&"officer": [&"officer_burst"],
	## Удары гранатомётчика.
	&"grenadier": [&"grenade_lob", &"grenade_pred"],
	## Удары подрывника.
	&"sapper": [&"sapper_blast"],
	## Удары служебных собак.
	&"swarm": [&"swarm_bite"],
	## Удары таранщика.
	&"charger": [&"charger_dash"],
	## Удары снайпера.
	&"sniper": [&"sniper_laser"],
	## Санинструктор своих ударов не имеет.
	&"medic": [],
	## Удары радиста.
	&"summoner": [&"summon_portal"],
	## Удары сапёра-диверсанта.
	&"saboteur": [&"saboteur_fuse"],
	## Удары командира склада.
	&"stock": [&"boss_melee", &"boss_charge", &"boss_slam", &"boss_burst"],
	## Удары командира цеха.
	&"weld": [&"boss_shot", &"boss_lob", &"boss_portal"],
	## Удары командира двора.
	&"watch": [&"boss_laser", &"boss_blink", &"boss_break"],
}
## Высота звука появления по виду противника.
const SPAWN_HZ: Dictionary = {
	## Высота звука появления боевика.
	&"runner": 180.0,
	## Высота звука появления стрелка.
	&"shooter": 440.0,
	## Высота звука появления тяжёлого штурмовика.
	&"heavy": 95.0,
	## Высота звука появления бойца со щитом.
	&"shield": 260.0,
	## Высота звука появления ветерана.
	&"elite": 310.0,
	## Высота звука появления офицера.
	&"officer": 310.0,
	## Высота звука появления гранатомётчика.
	&"grenadier": 120.0,
	## Высота звука появления подрывника.
	&"sapper": 150.0,
	## Высота звука появления санинструктора.
	&"medic": 520.0,
	## Высота звука появления сапёра-диверсанта.
	&"saboteur": 170.0,
	## Высота звука появления служебных собак.
	&"swarm": 700.0,
	## Высота звука появления таранщика.
	&"charger": 230.0,
	## Высота звука появления снайпера.
	&"sniper": 760.0,
	## Высота звука появления радиста.
	&"summoner": 360.0,
	## Высота звука появления командира склада.
	&"stock": 85.0,
	## Высота звука появления командира цеха.
	&"weld": 190.0,
	## Высота звука появления командира двора.
	&"watch": 800.0,
}


## Четыре размера окна, на которых проверяют, что текст не обрезается.
static func ui_test_sizes() -> Array[Vector2i]:
	var sizes: Array[Vector2i] = [
		Vector2i(1024, 600),
		Vector2i(1280, 720),
		Vector2i(1366, 768),
		Vector2i(1600, 900),
		Vector2i(1920, 1080),
		Vector2i(2560, 1440),
		Vector2i(3440, 1440),
		Vector2i(2560, 1080),
	]
	return sizes


## Сколько тел сразу в помещении объекта. Осаду не трогает. Обе сложности — один массив.
static func room_live_cap(floor_index: int, difficulty: StringName = &"normal") -> int:
	var _d := difficulty
	var index := clampi(floor_index, 0, ROOM_LIVE_CAP.size() - 1)
	return int(ROOM_LIVE_CAP[index])


## Длительность замаха удара по ключу.
static func attack_warn(key: StringName) -> float:
	var row: Dictionary = TELEGRAPHS[key]
	return float(row["warn"])


## Состав свиты полной фазы. Пусто для первой фазы и для неизвестного стиля.
static func escort_pack(style: StringName, rank: int) -> PackedStringArray:
	if rank <= 1:
		return PackedStringArray()
	if style == &"stock":
		return STOCK_PHASE2 if rank < 3 else STOCK_PHASE3
	if style == &"weld":
		return WELD_PHASE2 if rank < 3 else WELD_PHASE3
	if style == &"watch":
		return WATCH_PHASE2 if rank < 3 else WATCH_PHASE3
	return PackedStringArray()


## Этот удар не требует замаха.
static func attack_exempt(key: StringName) -> bool:
	var row: Dictionary = TELEGRAPHS[key]
	return row.get("exempt", false) == true


## Диапазон патронов, которые падают с этого вида.
static func ammo_span(kind: StringName) -> Vector2i:
	var raw: Variant = AMMO_DROP.get(kind, Vector2i(9, 14))
	return raw as Vector2i


## --- Потолок запаса ---
## Калибруются. Потолок запаса одного ствола. Ящик зачистки потолок не режет.
const STOCK_FMJ_CAP: int = 400
## Потолок бронебойных патронов одного ствола.
const STOCK_AP_CAP: int = 120
## Потолок зажигательных патронов одного ствола.
const STOCK_FIRE_CAP: int = 120
## Потолок фугасных и шрапнельных зарядов одного ствола.
const STOCK_HE_CAP: int = 40


## Потолок спецпатронов этого вида у ствола.
static func special_cap(id: StringName, pool: StringName) -> int:
	if pool == &"shrap" or (id == &"launcher" and pool == &"fire"):
		return STOCK_HE_CAP
	if pool == &"fire":
		return STOCK_FIRE_CAP
	return STOCK_AP_CAP


## Множитель добычи объекта: склад 1,0, цех 1,5, двор 2,2. Сложность не трогает.
static func floor_loot_mult(floor_index: int) -> float:
	var index := clampi(floor_index, 0, FLOOR_LOOT.size() - 1)
	return float(FLOOR_LOOT[index])


## Целое после масштаба объекта. Не меньше единицы, если исходное число было больше нуля.
static func scale_loot(amount: int, floor_index: int) -> int:
	if amount <= 0:
		return 0
	return maxi(1, int(round(float(amount) * floor_loot_mult(floor_index))))


## Сколько патронов выпало с этого трупа. Номер объекта масштабирует выдачу.
static func roll_ammo(kind: StringName, floor_index: int = 0) -> int:
	var span := ammo_span(kind)
	return scale_loot(randi_range(span.x, span.y), floor_index)


## Среднее выпадение для бумажных расчётов, склад без масштаба.
static func ammo_mean(kind: StringName) -> int:
	var span := ammo_span(kind)
	return int(round(float(span.x + span.y) * 0.5))


## Вилка Средств с этого вида. Обычный труп — одно число.
static func scrap_span(kind: StringName) -> Vector2i:
	var key := str(kind)
	if key.begins_with("boss_"):
		return Vector2i(SCRAP_BOSS_MIN, SCRAP_BOSS_MAX)
	if key.begins_with("mini_"):
		return Vector2i(SCRAP_MINI_MIN, SCRAP_MINI_MAX)
	if kind == &"elite" or kind == &"officer":
		return Vector2i(SCRAP_ELITE_MIN, SCRAP_ELITE_MAX)
	return Vector2i(SCRAP_PER_KILL, SCRAP_PER_KILL)


## Сколько Средств даёт подбор патронов с этого трупа.
static func roll_scrap(kind: StringName, floor_index: int = 0) -> int:
	var span := scrap_span(kind)
	var raw := span.x if span.x == span.y else randi_range(span.x, span.y)
	return scale_loot(raw, floor_index)


## Радиус тела для коллизий и спавна.
static func body_radius(kind: StringName) -> float:
	return float(BODY_RADIUS.get(kind, ENEMY_RADIUS))


## Широкий: тяжёлый, щит, таран, командиры. Узкий проход им по карте закрыт.
static func nav_wide(kind: StringName) -> bool:
	var s := str(kind)
	if s.begins_with("boss_") or s.begins_with("mini_"):
		return true
	return kind == &"heavy" or kind == &"shield" or kind == &"charger"


## Таран и командиры протискиваются в узком (скорость × NAV_WIDE_SQUEEZE). Тяжёлый и щит — нет.
static func nav_squeeze(kind: StringName) -> bool:
	if kind == &"charger":
		return true
	var s := str(kind)
	return s.begins_with("boss_") or s.begins_with("mini_")


## Время упреждения вида. Ноль — текущая точка.
static func lead_time(kind: StringName) -> float:
	match kind:
		&"runner":
			return LEAD_RUNNER
		&"swarm":
			return LEAD_SWARM
		&"charger":
			return LEAD_CHARGER
		&"shooter":
			return LEAD_SHOOTER
		&"grenadier":
			return LEAD_GRENADE
		_:
			return 0.0


## Радиус слота окружения для вида.
static func slot_radius(kind: StringName) -> float:
	return float(SLOT_RADIUS.get(kind, RING_RADIUS))


## Сколько целей бронебойная пуля может пройти насквозь.
const AP_PIERCE_LIMIT: int = 8
## Сколько стрелок отходит после выстрела вблизи.
const SHOOTER_RETREAT_TIME: float = 0.45

# Дробовик: тестовое значение, калибруется после живой проверки.
# Трубка 10, выстрел ×2 (0,375 с). Долгая гильза 0,45 с, короткая 0,35 с.
## --- Дробовик ---
## Ёмкость трубки дробовика.
const SHOTGUN_TUBE: int = 10
## Стартовый запас гильз дробовика.
const SHOTGUN_RESERVE: int = 36
## Длительность долгой досылки одной гильзы.
const SHOTGUN_SHELL_TIME: float = 0.45
## Длительность короткой досылки одной гильзы.
const SHOTGUN_FAST_SHELL_TIME: float = 0.35
## Отношение короткой досылки к долгой.
const SHOTGUN_FAST_SHELL_SCALE: float = 0.35 / 0.45
## Пауза между выстрелами дробовика.
const SHOTGUN_FIRE_INTERVAL: float = 0.375
## Сколько гильз в трубке на старте.
const SHOTGUN_START_TUBE: int = 10
## Число дробин обычного выстрела.
const SHOTGUN_PELLETS: int = 8
## Число дробин бронебойного выстрела.
const SHOTGUN_AP_PELLETS: int = 6
## Разброс дроби.
const SHOTGUN_SPREAD: float = 0.13
## Урон одной бронебойной дробины.
const SHOTGUN_AP_DAMAGE: int = 8
## Урон одной обычной дробины.
const SHOTGUN_RAW_DAMAGE: int = 9
## Урон одной зажигательной дробины.
const SHOTGUN_FIRE_DAMAGE: int = 5
## Ёмкость обоймы стрелка.
const SHOOTER_MAG: int = 20
## Длительность перезарядки стрелка.
const SHOOTER_RELOAD: float = 2.2
## Множитель урона по стрелку во время его перезарядки.
const SHOOTER_RELOAD_VULN: float = 1.25
## Шанс ящика патронов с трупа.
const DROP_BOX_KILL: float = 0.08
## Шанс ящика патронов, если игрок перезаряжался под огнём.
const DROP_BOX_RELOAD: float = 0.20
## Шанс ящика патронов после попадания по игроку.
const DROP_BOX_HIT: float = 0.10
## Шанс ящика патронов после взрыва рядом.
const DROP_BOX_BLAST: float = 0.20
## Сколько ящиков патронов может лежать на полу.
const AMMO_BOX_CAP: int = 8
## Дистанция подбора лежащего предмета.
const PICKUP_RANGE: float = 1.4
## Цвет модели штурмовой в руках.
const RIFLE_COLOR: Color = Color(0.78, 0.86, 0.95)
## Цвет модели дробовика в руках.
const SHOTGUN_COLOR: Color = Color(0.95, 0.82, 0.28)
## Цвет гильзы на полу.
const SHELL_COLOR: Color = Color(0.92, 0.55, 0.16)

## Старое число кода операции. Ноль значит «выбрать случайно». Сейчас код берёт поток операции.
const RUN_SEED: int = 0
## Старый шанс патронов с трупа. Сейчас патроны падают по вилке каталога.
const DROP_AMMO_CHANCE: float = 0.12
## Шанс аптечки с трупа.
const DROP_HEAL_CHANCE: float = 0.08
## Старое число патронов в одном подборе. Сейчас число берёт вилка каталога.
const DROP_AMMO_AMOUNT: int = 2
## Сколько здоровья даёт аптечка с трупа.
const DROP_HEAL_AMOUNT: int = 25
## Стартовые, калибруются. Запас аптечек с ящика / тупика / пункта снабжения.
const KIT_CAP: int = 5
## Стартовые, калибруются. Лечение одной аптечкой по H.
const KIT_HEAL: int = 50
## Стартовые, калибруются. Применение аптечки, расход в конце.
const KIT_USE_TIME: float = 0.5
## Сколько патронов кладут после перехвата турели.
const SWITCH_AMMO: int = 6
## Сколько патронов кладёт курьер группы. Сейчас курьер берёт вилку каталога.
const COURIER_AMMO: int = 8

## --- Покупки ---
## Последний объект, после которого пункт снабжения ещё открыт.
const SHOP_LAST_FLOOR: int = 3
## Калибруется. Пункт снабжения: 8 обычных патронов за 1 Средство.
const MERCHANT_AMMO_COST: int = 1
## Сколько обычных патронов в одной покупке.
const MERCHANT_PACK_AMMO: int = 8
## Калибруется. Спецпатроны: 4 штуки за 1 Средство.
const MERCHANT_SPECIAL_COST: int = 1
## Сколько спецпатронов в одной покупке.
const MERCHANT_PACK_SPECIAL: int = 4
## Калибруется. Аптечка, жилет, усиленный жилет, первитин.
const MERCHANT_HEAL_COST: int = 5
## Цена пачки гильз дробовика.
const MERCHANT_SHELL_COST: int = 4
## Цена дробовика в пункте снабжения.
const MERCHANT_SHOTGUN_COST: int = 8
## Цена обычного бронежилета.
const MERCHANT_ARMOR_COST: int = 6
## Цена усиленного бронежилета.
const MERCHANT_ARMOR_HEAVY_COST: int = 20
## Цена дозы первитина.
const MERCHANT_STIM_COST: int = 8
## --- Обвесы ---
## Обвесы ствола: три слота, числа стартовые, калибруются.
const ATTACH_SLOTS: int = 3
## Цена оптики.
const ATTACH_OPTIC_PRICE: int = 10
## Насколько оптика снижает разброс.
const ATTACH_OPTIC_SPREAD: float = 0.15
## Насколько оптика отодвигает спад урона.
const ATTACH_OPTIC_FALLOFF: float = 0.10
## Цена лазера.
const ATTACH_LASER_PRICE: int = 9
## Насколько лазер снижает разброс.
const ATTACH_LASER_SPREAD: float = 0.20
## Цена коллиматора.
const ATTACH_COLLIMATOR_PRICE: int = 8
## Насколько коллиматор снижает разброс.
const ATTACH_COLLIMATOR_SPREAD: float = 0.12
## Насколько коллиматор ускоряет доворот ствола.
const ATTACH_COLLIMATOR_TURN: float = 0.10
## Цена глушителя.
const ATTACH_SUPPRESSOR_PRICE: int = 11
## Насколько глушитель сокращает радиус слуха выстрела.
const ATTACH_SUPPRESSOR_HEAR: float = 0.40
## Насколько глушитель снижает урон.
const ATTACH_SUPPRESSOR_DAMAGE: float = 0.10
## Цена расширенной обоймы.
const ATTACH_EXT_MAG_PRICE: int = 10
## Насколько расширенная обойма увеличивает ёмкость.
const ATTACH_EXT_MAG_CAP: float = 0.40
## Насколько расширенная обойма замедляет ход.
const ATTACH_EXT_MAG_WALK: float = 0.05
## Насколько расширенная обойма увеличивает разброс.
const ATTACH_EXT_MAG_SPREAD: float = 0.10
## Цена быстрой перезарядки.
const ATTACH_FAST_RELOAD_PRICE: int = 9
## Насколько обвес ускоряет перезарядку.
const ATTACH_FAST_RELOAD_TIME: float = 0.20
## Насколько быстрая перезарядка увеличивает разброс.
const ATTACH_FAST_RELOAD_SPREAD: float = 0.10
## Цена облегчённого обвеса.
const ATTACH_LIGHT_PRICE: int = 8
## Насколько облегчённый обвес ускоряет ход.
const ATTACH_LIGHT_WALK: float = 0.10
## Насколько облегчённый обвес снижает отдачу.
const ATTACH_LIGHT_RECOIL: float = 0.10
## Насколько облегчённый обвес снижает урон.
const ATTACH_LIGHT_DAMAGE: float = 0.05
## Пары обвесов. Меткий — первый выстрел после перезарядки.
const ATTACH_PAIR_MARKSMAN_SPREAD: float = 0.30
## Лёгкая точка: ход вместо +10% от облегчённой, разброс на ходу сверх коллиматора.
const ATTACH_PAIR_LIGHT_WALK: float = 0.15
## Добавка разброса на ходу у пары с облегчённым обвесом.
const ATTACH_PAIR_LIGHT_MOVE: float = 0.20
## Сколько гильз в одной покупке.
const MERCHANT_PACK_SHELLS: int = 6
## Сколько здоровья даёт пакет пункта снабжения.
const MERCHANT_PACK_HEAL: int = 30
## Обычные патроны в ящике зачистки.
const REWARD_AMMO: int = 6
## Гильзы в ящике зачистки.
const REWARD_SHELLS: int = 4
## Лечение в ящике зачистки, если аптечек меньше потолка.
const REWARD_HEAL: int = 25
## Ящик зачистки: бронебойные и зажигательные к стволу в руках. Калибруется.
const REWARD_AP: int = 50
## Зажигательные патроны в ящике зачистки.
const REWARD_FIRE: int = 40
## Тупик: коробка спецпатронов.
const REWARD_SPECIAL: int = 150
## Если аптечек уже 5, ящик кладёт столько обычных патронов.
const REWARD_KIT_AMMO: int = 8
## Множитель награды за усиленную зачистку.
const ELITE_REWARD_MULT: int = 2
## После боя на пол кладёт ещё не надетый ствол.
const GUN_OFFER_CHANCE: float = 0.85
## Первитин: +20% на объект, потом 2 мин −20% от базы.
const STIM_BUFF: float = 0.20
## Насколько первитин снижает ход и перезарядку после объекта.
const STIM_CRASH: float = 0.20
## Длительность отхода после первитина.
const STIM_CRASH_TIME: float = 120.0
## Доля максимального здоровья, которую даёт медпункт.
const REST_HEAL_FRACTION: float = 0.4
## Скорость притяжения лута.
const MAGNET_SPEED: float = 14.0
## Пауза до следующего уклонения.
const DODGE_COOLDOWN: float = 4.0
## Скорость рывка уклонения.
const DODGE_SPEED: float = 18.0
## Длительность неуязвимости во время уклонения.
const DODGE_IFRAME: float = 0.28
## Пожелание заказчика: на перезарядке рывок короче и медленнее на 20%.
const DODGE_RELOAD_SCALE: float = 0.8
## Старое лечение расходника. Сейчас лечение идёт аптечкой.
const GADGET_HEAL: int = 40
## Шанс спецпатронов в тайнике.
const CACHE_AMMO_CHANCE: float = 0.6
## Сколько спецпатронов кладёт тайник.
const CACHE_SPECIAL_STACK: int = 8
## Ширина панели выбора ствола.
const OFFER_PANEL_WIDTH: float = 280.0
## --- Группы помещения ---
## Тел на боевое помещение по объектам 1/2/3, сумма пачек. Одна пачка — около THREAT_BASE.
## Следующая пачка выходит через WAVE_PERIOD с, даже если прошлая жива.
const ROOM_BODIES: Array[int] = [25, 50, 90]
## Живых сразу: склад 30, цех 40, двор 50. Обе сложности. Сумма ROOM_BODIES не меняется.
## «Осада» — свой SIEGE_ALIVE_CAP 90.
const ROOM_LIVE_CAP: Array[int] = [30, 40, 50]
## Нижний потолок живых на дворе.
const ROOM_LIVE_CAP_YARD_MIN: int = 50
## Базовая угроза одной группы.
const THREAT_BASE: int = 6
## Добавка угрозы за ветерана.
const THREAT_ELITE: int = 4
## Добавка угрозы за командира.
const THREAT_BOSS: int = 8
## Добавка угрозы за лишнюю группу в помещении.
const THREAT_EXTRA_WAVE: float = 0.35
## Пауза между телами внутри группы.
const WAVE_GAP: float = 0.55
## Пауза до следующей группы, даже если прошлая жива.
const WAVE_PERIOD: float = 8.0
## Кривая напряжения помещения. Стартовые, калибруются.
## Доля пиковых кривых среди обычных боевых комнат. Элита и командиры — линейные.
const CURVE_PEAK_SHARE: float = 0.40
## Доля пика в начале объекта.
const CURVE_PEAK_EARLY: float = 0.22
## Доля пика в конце объекта.
const CURVE_PEAK_LATE: float = 0.58
## Линейная кривая: пауза между пачками к концу комнаты, секунды.
const CURVE_LINEAR_GAP_END: float = 5.0
## Пики: короткий рывок между пачками внутри натиска, секунды.
const CURVE_PEAK_BURST_GAP: float = 3.4
## Пики: пауза после 2–3 пачек, в начале и в конце объекта, секунды.
const CURVE_PEAK_PAUSE_EARLY: float = 9.0
## Пауза после натиска в конце объекта.
const CURVE_PEAK_PAUSE_LATE: float = 5.2
## Минимум групп в одном натиске.
const CURVE_PEAK_BURST_MIN: int = 2
## Максимум групп в одном натиске.
const CURVE_PEAK_BURST_MAX: int = 3
## К концу объекта паузы между пачками короче. 1,0 — без сжатия.
const CURVE_LATE_GAP_SCALE: float = 0.82
## Доля патронов с трупа. 1,0 — без скрытого множителя, база в AMMO_DROP.
const RESOURCE_DROP_MULT: float = 1.0
## Бумажный расход патронов на одно тело следующей комнаты. Стартовые, калибруются.
## J-fix1: 8,5 держит долю нехватки около 30% после каталога +15% и множителя 1,0.
const RESOURCE_SHOTS_PER_BODY: float = 8.5
## Нижняя вилка бумажного расхода патронов на тело.
const RESOURCE_SPEND_MIN: int = 7
## Верхняя вилка бумажного расхода патронов на тело.
const RESOURCE_SPEND_MAX: int = 11
## На долгой перезарядке кольцо без жетона ближе к игроку.
const RELOAD_ORBIT_SCALE: float = 0.72
## Только рой перестаёт замечать игрока дальше этого расстояния. Остальные смотрят лучом.
const SWARM_NOTICE: float = 12.0
## Угроза вида при наборе группы.
const ENEMY_THREAT: Dictionary = {
	## Угроза боевика при наборе группы.
	&"runner": 1,
	## Угроза стрелка при наборе группы.
	&"shooter": 2,
	## Угроза тяжёлого штурмовика при наборе группы.
	&"heavy": 3,
	## Угроза бойца со щитом при наборе группы.
	&"shield": 3,
	## Угроза гранатомётчика при наборе группы.
	&"grenadier": 3,
	## Угроза подрывника при наборе группы.
	&"sapper": 3,
	## Угроза ветерана при наборе группы.
	&"elite": 5,
	## Угроза офицера при наборе группы.
	&"officer": 4,
	## Угроза служебных собак при наборе группы.
	&"swarm": 1,
	## Угроза таранщика при наборе группы.
	&"charger": 2,
	## Угроза снайпера при наборе группы.
	&"sniper": 3,
	## Угроза санинструктора при наборе группы.
	&"medic": 3,
	## Угроза сапёра-диверсанта при наборе группы.
	&"saboteur": 3,
	## Угроза радиста при наборе группы.
	&"summoner": 4,
}
## Потолок вида в одной группе.
const ENEMY_CAP: Dictionary = {
	## Потолок боевиков в одной группе.
	&"runner": 6,
	## Потолок стрелков в одной группе.
	&"shooter": 4,
	## Потолок тяжёлых штурмовиков в одной группе.
	&"heavy": 2,
	## Потолок бойцов со щитом в одной группе.
	&"shield": 2,
	## Потолок гранатомётчиков в одной группе.
	&"grenadier": 2,
	## Потолок подрывников в одной группе.
	&"sapper": 2,
	## Потолок ветеранов в одной группе.
	&"elite": 2,
	## Потолок офицеров в одной группе.
	&"officer": 1,
	## Потолок служебных собак в одной группе.
	&"swarm": 6,
	## Потолок таранщиков в одной группе.
	&"charger": 3,
	## Потолок снайперов в одной группе.
	&"sniper": 2,
	## Потолок санинструкторов в одной группе.
	&"medic": 1,
	## Потолок сапёров-диверсантов в одной группе.
	&"saboteur": 2,
	## Потолок радистов в одной группе.
	&"summoner": 1,
}
## Виды, которые идут в контакт, а не держат пост.
const CONTACT_KINDS: Array[String] = ["runner", "charger", "swarm", "shield"]
## Сколько видов бывает в группе в начале объекта.
const WAVE_TYPES_EARLY: int = 3
## Сколько видов бывает в группе в конце объекта.
const WAVE_TYPES_LATE: int = 4
## --- Особые роли ---
## Здоровье снайпера.
const SNIPER_HP: int = 45
## Скорость хода снайпера.
const SNIPER_SPEED: float = 2.2
## Дальность огня снайпера.
const SNIPER_RANGE: float = 28.0
## Ёмкость обоймы снайпера.
const SNIPER_MAG: int = 5
## Длительность перезарядки снайпера.
const SNIPER_RELOAD: float = 3.0
## Урон выстрела снайпера.
const SNIPER_DAMAGE: int = 28
## Длительность лазера снайпера до выстрела.
const SNIPER_LASER: float = 1.0
## Здоровье таранщика.
const CHARGER_HP: int = 30
## Скорость хода таранщика.
const CHARGER_SPEED: float = 3.2
## Скорость рывка таранщика.
const CHARGER_DASH: float = 14.0
## Длительность замаха рывка таранщика.
const CHARGER_WIND: float = 0.55
## Урон рывка таранщика.
const CHARGER_HIT: int = 12
## Здоровье одной служебной собаки.
const SWARM_HP: int = 10
## Скорость хода служебной собаки.
const SWARM_SPEED: float = 4.4
## Урон укуса служебной собаки.
const SWARM_DAMAGE: int = 8
## Здоровье санинструктора.
const MEDIC_HP: int = 45
## Скорость хода санинструктора.
const MEDIC_SPEED: float = 2.6
## Сколько здоровья санинструктор возвращает за тик.
const MEDIC_HEAL: int = 2
## Длительность канала лечения.
const MEDIC_CHANNEL: float = 2.0
## Урон пистолета санинструктора.
const MEDIC_PISTOL: int = 5
## Дальность пистолета санинструктора.
const MEDIC_PISTOL_RANGE: float = 12.0
## Пауза между выстрелами санинструктора.
const MEDIC_INTERVAL: float = 2.4
## Здоровье радиста.
const SUMMON_HP: int = 45
## Скорость хода радиста.
const SUMMON_SPEED: float = 2.0
## Пауза между вызовами подкрепления.
const SUMMON_INTERVAL: float = 15.0
## Сколько тел радист вызывает за раз.
const SUMMON_COUNT: int = 3
## Длительность метки призыва.
const SUMMON_PORTAL: float = 1.5
## Здоровье сапёра-диверсанта.
const SABOTEUR_HP: int = 45
## Скорость хода сапёра-диверсанта.
const SABOTEUR_SPEED: float = 3.4
## Длительность запала заряда на укрытии.
const SABOTEUR_FUSE: float = 3.0
## Множитель скорости усиленного тела.
const AFFIX_FAST: float = 1.28
## Скорость восстановления усиленного тела.
const AFFIX_REGEN: float = 2.0
## Длительность рывка усиленного тела.
const AFFIX_BLINK: float = 0.7
## --- Командир ---
## Здоровье начальника охраны.
const BOSS_HP: int = 1400
## Здоровье командира наёмников.
const BOSS_HP_2: int = 1800
## Здоровье командира спецгруппы.
const BOSS_HP_3: int = 1920
## Здоровье командира группы.
const MINI_HP: int = 450
## Скорость хода командира.
const BOSS_SPEED: float = 2.4
## Урон ближнего удара командира.
const BOSS_MELEE: int = 25
## Урон рывка командира.
const BOSS_CHARGE: int = 25
## Длительность рывка командира.
const BOSS_CHARGE_TIME: float = 0.7
## Длительность оглушения командира после удара в открытую зону.
const BOSS_STUN: float = 1.2
## Урон рукопашного удара игрока.
const PLAYER_MELEE: int = 30
## Дальность рукопашного удара игрока.
const PLAYER_MELEE_REACH: float = 2.0
## Пауза до следующего рукопашного удара игрока.
const PLAYER_MELEE_WAIT: float = 0.5
## Сколько гранат командир кидает за приём.
const BOSS_GRENADES: int = 4
## Урон ручной гранаты игрока.
const PLAYER_GRENADE_DAMAGE: int = 90
## Урон выстрела командира наёмников.
const BOSS_SHOT: int = 8
## Урон удара командира по полу.
const BOSS_SLAM: int = 24
## Радиус удара командира по полу.
const BOSS_SLAM_RADIUS: float = 3.6
## Удар шире корпуса, но из круга и из луча можно выйти за время замаха.
const BOSS_MELEE_REACH: float = 3.2
## Насколько командир должен смотреть на цель для ближнего удара.
const BOSS_MELEE_DOT: float = 0.2
## Дальность попадания рывка командира.
const BOSS_CHARGE_REACH: float = 2.6
## Радиус попадания удара по полу.
const BOSS_SLAM_HIT: float = 5.0
## Дальность броска обломка.
const BOSS_RUBBLE_REACH: float = 4.5
## Ширина луча командира спецгруппы.
const BOSS_BEAM_WIDTH: float = 1.8
## Длина луча командира спецгруппы.
const BOSS_BEAM_LENGTH: float = 16.0
## Длительность замаха ближнего удара командира.
const BOSS_WIND_MELEE: float = 0.45
## Длительность замаха крупного удара командира.
const BOSS_WIND_BIG: float = 0.85
## Число выстрелов очереди командира.
const BOSS_BURST_COUNT: int = 5
## Урон одного выстрела очереди командира.
const BOSS_BURST_DAMAGE: int = 6
## Пауза между выстрелами очереди командира.
const BOSS_BURST_GAP: float = 0.25
## Пауза между очередями командира.
const BOSS_BURST_WAIT: float = 4.0
## Ближняя дистанция очереди командира.
const BOSS_BURST_MIN: float = 5.0
## Дальняя дистанция очереди командира.
const BOSS_BURST_MAX: float = 12.0
## Свита полных командиров. Рядовые без усиления. Командир группы свиты не зовёт.
const STOCK_PHASE2: PackedStringArray = [
	"charger",
	"charger",
	"swarm",
	"swarm",
	"swarm",
	"shooter",
	"shooter",
	"runner",
]
## Состав свиты начальника охраны в третьей фазе.
const STOCK_PHASE3: PackedStringArray = [
	"charger",
	"charger",
	"charger",
	"swarm",
	"swarm",
	"swarm",
	"swarm",
	"shooter",
	"shooter",
	"runner",
]
## Состав свиты командира наёмников во второй фазе.
const WELD_PHASE2: PackedStringArray = ["shield", "shooter", "shooter", "grenadier", "runner"]
## Состав свиты командира наёмников в третьей фазе.
const WELD_PHASE3: PackedStringArray = [
	"shield",
	"shooter",
	"shooter",
	"grenadier",
	"heavy",
	"swarm",
	"swarm",
]
## Состав свиты командира спецгруппы во второй фазе.
const WATCH_PHASE2: PackedStringArray = ["shield", "shooter", "medic", "elite"]
## Состав свиты командира спецгруппы в третьей фазе.
const WATCH_PHASE3: PackedStringArray = [
	"shield",
	"sniper",
	"elite",
	"summoner",
	"saboteur",
	"runner",
	"runner",
]
## Пауза между добором свиты начальника охраны.
const STOCK_CALL_GAP: float = 12.0
## Добавка прочности бочки, чтобы взрыв снимал её целиком.
const BARREL_PLATE_HP: int = 1

# Меню этапа 14. Боевые числа выше не менялись.
## --- Меню ---
## Слой холста меню.
const UI_LAYER: int = 30
## Цвет акцента меню.
const UI_NEON: Color = Color(0.25, 0.95, 1.0)
## Цвет предупреждения меню.
const UI_AMBER: Color = Color(1.0, 0.62, 0.18)
## Цвет панели меню.
const UI_PANEL: Color = Color(0.04, 0.06, 0.09, 0.94)
## Цвет кнопки меню.
const UI_BUTTON: Color = Color(0.08, 0.12, 0.16, 1.0)
## Скорость облёта камеры в меню.
const MENU_ORBIT_SPEED: float = 0.18
## Стартовое качество эффектов.
const FX_QUALITY_DEFAULT: int = 1
## Стартовая сила тряски камеры.
const SHAKE_SCALE_DEFAULT: float = 1.0

# Карта объекта и генератор арен. Размеры помещений в клетках, шаг клетки 2 м.
## --- Карта объекта ---
## Шаг клетки сетки помещения в метрах.
const GRID_STEP: float = 2.0
## Минимальная ширина прохода в метрах.
const MIN_LANE_WIDTH: float = 3.0
## Свободное место у двери в метрах.
const DOOR_CLEARANCE: float = 3.0
## Нижняя плотность укрытий на клетку.
const COVER_DENSITY_MIN: float = 0.035
## Верхняя плотность укрытий на клетку.
const COVER_DENSITY_MAX: float = 0.22
## Нижняя оценка годной арены.
const ARENA_SCORE_MIN: float = 2.0
## Сколько раз генератор пересобирает арену.
const ARENA_REGEN_TRIES: int = 8
## Сколько объектов в операции.
const MAP_FLOOR_COUNT: int = 3
## Минимум помещений на объекте.
const MAP_ROOMS_MIN: int = 8
## Максимум помещений на объекте.
const MAP_ROOMS_MAX: int = 10
## Радиус малой сетки старой арены в клетках.
const ARENA_SIZE_SMALL: int = 6
## Радиус средней сетки старой арены в клетках.
const ARENA_SIZE_MEDIUM: int = 8
## Имена трёх объектов на карте.
const BIOME_NAMES: PackedStringArray = ["Склад", "Цех", "Двор"]
## Цвета пола трёх объектов.
const BIOME_COLORS: Array[Color] = [
	Color(0.11, 0.12, 0.14),
	Color(0.13, 0.11, 0.09),
	Color(0.08, 0.1, 0.13),
]
## --- Опасности ---
## Радиус касания опасности.
const HAZARD_RADIUS: float = 0.85
## Стартовые, калибруются. Цикл плиты 4,0 с: покой / искры / удар.
const HAZARD_PLATE_OFF: float = 1.7
## Длительность искр плиты перед ударом.
const HAZARD_PLATE_WARN: float = 0.3
## Длительность удара плиты.
const HAZARD_PLATE_ON: float = 2.0
## Урон плиты за тик.
const HAZARD_PLATE_DAMAGE: int = 8
## Пауза между тиками горящей жидкости.
const HAZARD_FIRE_TICK: float = 0.5
## Урон горящей жидкости за тик.
const HAZARD_FIRE_DAMAGE: int = 5
## Задержка взрыва газового баллона. Ноль: взрыв сразу после попадания.
const HAZARD_GAS_FUSE: float = 0.0
## Дистанция срабатывания газового баллона.
const HAZARD_GAS_RANGE: float = 1.7
## Урон взрыва газового баллона.
const HAZARD_GAS_DAMAGE: int = 60
## Радиус взрыва газового баллона.
const HAZARD_GAS_RADIUS: float = 4.0
## Длительность метки падающих обломков.
const HAZARD_DEBRIS_WARN: float = 2.5
## Пауза между падениями обломков.
const HAZARD_DEBRIS_GAP: float = 6.0
## Урон падающих обломков.
const HAZARD_DEBRIS_DAMAGE: int = 20
## Стартовые, калибруются. Сенсор лужи по высоте, чтобы зажигательная на 0,8 м зажигала.
const HAZARD_PUDDLE_SENSOR_H: float = 1.2
## Стартовые, калибруются. Доп. стоимость клетки активной плиты / горящей лужи (как 5 клеток).
const HAZARD_NAV_COST: float = 5.0
## Стартовые, калибруются. Доля обычных боевых помещений с комнатой «Опасная зона».
const HAZARD_ZONE_SHARE: float = 0.5
## Стартовые, калибруются. Особых опасностей в одной «Опасной зоне».
const HAZARD_ZONE_MIN: int = 1
## Максимум особых опасностей в одной опасной зоне.
const HAZARD_ZONE_MAX: int = 2
## Стартовые, калибруются. Точек обвала в одном очаге.
const HAZARD_DEBRIS_POINTS_MIN: int = 2
## Максимум точек обвала в одном очаге.
const HAZARD_DEBRIS_POINTS_MAX: int = 3
## Длительность предупреждения турели охраны.
const TURRET_WARN: float = 0.2
## Длительность предупреждения турели перед выстрелом по игроку.
const TURRET_PLAYER_WARN: float = 0.2
## Пауза между выстрелами турели.
const TURRET_GAP: float = 0.5
## Урон выстрела турели по противнику после перехвата.
const TURRET_DAMAGE: int = 6
## Урон выстрела турели по игроку.
const TURRET_PLAYER_DAMAGE: int = 6
## Прочность турели охраны.
const TURRET_HP: int = 4
## Стартовые, калибруются. Перехват турели рубильником, затем вечное выключение.
const TURRET_CAPTURE: float = 15.0
## Ближняя дистанция рубильника от турели.
const TURRET_SWITCH_MIN_M: float = 4.0
## Дальняя дистанция рубильника от турели.
const TURRET_SWITCH_MAX_M: float = 10.0
## Доля помещений, куда можно спуститься по верёвке.
const ROPE_SPAWN_SHARE: float = 0.25
## Короткий спуск по верёвке.
const ROPE_TIME_MIN: float = 1.5
## Длинный спуск по верёвке.
const ROPE_TIME_MAX: float = 2.0
## Ширина проёма двери.
const DOOR_GAP: float = 2.4
## Дистанция, с которой дверь открывается.
const DOOR_REACH: float = 3.2
## Дистанция автоматического открытия двери.
const DOOR_AUTO: float = 2.0
## Цвет двери игрока.
const DOOR_PLAYER_COLOR: Color = Color(0.82, 0.68, 0.32)
## Цвет двери появления противника.
const DOOR_ENEMY_COLOR: Color = Color(0.55, 0.18, 0.16)
## --- Ночь ---
## Доля штатного света помещения в ночи после рубильника.
const NIGHT_LIGHT_DIM: float = 0.42
## Сила света в тёмном помещении ночи.
const NIGHT_DARK_ENERGY: float = 0.0
## Запас батареи фонаря в секундах.
const FLASHLIGHT_BATTERY: float = 240.0
## Длительность полной зарядки фонаря.
const FLASHLIGHT_CHARGE: float = 8.0
## Ближняя граница луча фонаря.
const FLASHLIGHT_CLOSE: float = 1.6
## Дальность луча фонаря.
const FLASHLIGHT_RANGE: float = 20.0
## Дальность луча при слабой батарее.
const FLASHLIGHT_RANGE_LOW: float = 10.0
## Половина угла луча фонаря.
const FLASHLIGHT_HALF: float = 0.40
## Доля батареи, ниже которой луч слабеет.
const FLASHLIGHT_LOW: float = 0.2
## Сила луча фонаря.
const FLASHLIGHT_ENERGY: float = 73.0
## Затухание луча фонаря.
const FLASHLIGHT_ATTEN: float = 2.0
## Половина угла яркого пятна фонаря.
const FLASHLIGHT_HOT_HALF: float = 0.20
## Дальность яркого пятна фонаря.
const FLASHLIGHT_HOT_RANGE: float = 5.5
## Сила яркого пятна фонаря.
const FLASHLIGHT_HOT_ENERGY: float = 154.0
## Сила ближнего света у линзы фонаря.
const FLASHLIGHT_LENS_OMNI: float = 1.6
## В темноте тела без вспышки не светятся. ПНВ — две зелёные точки.
const NIGHT_SILHOUETTE_EMIT: float = 0.0
## Радиус точки прибора ночного видения.
const NVG_DOT_RADIUS: float = 0.032
## Цвет точки прибора ночного видения.
const NVG_DOT_COLOR: Color = Color(0.18, 1.0, 0.32)
## Длительность вспышки дула.
const MUZZLE_FLASH: float = 0.25
## Засвет и обнаружение от вспышки дула, не радиус слуха.
const MUZZLE_FLASH_RANGE: float = 5.0
## Рубильник в ночи: свет помещения, турель гаснет всегда.
const SWITCH_LIGHT_CHANCE: float = 0.2
## Радиус слуха выстрела в ночи.
const HEAR_SHOT: float = NAV_HEAR_SHOT
## Радиус слуха взрыва.
const HEAR_BLAST: float = 20.0
## Радиус слуха бега.
const HEAR_RUN: float = 6.0
## Дневной слух тактики (не ночной HEAR_SHOT 80 м): открытый воздух, затухание стена/дверь.
const HEAR_SHOT_AIR: float = 18.0
## Множитель слуха через стену.
const HEAR_WALL_MUL: float = 0.55
## Множитель слуха через дверь.
const HEAR_DOOR_MUL: float = 0.8
## Сколько стен луч слуха может пройти.
const HEAR_MAX_HITS: int = 2
## Как быстро падает уверенность памяти о игроке.
const MEM_CONF_DECAY: float = 0.09
## Порог уверенности, ниже которого память сбрасывают.
const MEM_CONF_MIN: float = 0.30
## Уверенность памяти после слуха.
const MEM_HEAR_CONF: float = 0.9
## Потолок разброса точки памяти.
const MEM_SPREAD_CAP: float = 6.0
## Дистанция передачи памяти между своими.
const MEM_SHARE_RANGE: float = 8.0
## Задержка передачи памяти.
const MEM_SHARE_DELAY: float = 0.6
## Разброс переданной точки памяти.
const MEM_SHARE_SPREAD: float = 1.5
## Уверенность переданной памяти.
const MEM_SHARE_CONF: float = 0.2
## Сколько тел сразу идут к точке памяти.
const MEM_PURSUE_CAP: int = 4
## Пауза между сменами поста при поиске.
const MEM_POST_GAP: float = 3.0
## Скорость волны сигнала по помещению: задержка = расстояние / скорость, потолок SIGNAL_MAX_DELAY.
const SIGNAL_SPEED: float = 10.0
## Потолок задержки сигнала: дальше 20 м всё равно не дольше этого.
const SIGNAL_MAX_DELAY: float = 2.0
## Сколько контактный обыскивает комнату минимум, без знания игрока.
const SEARCH_ROOM_TIME_MIN: float = 10.0
## Сколько контактный обыскивает комнату максимум, без знания игрока.
const SEARCH_ROOM_TIME_MAX: float = 15.0
## Радиус секторных точек дальних вокруг поста комнаты.
const SEARCH_SECTOR_RADIUS: float = 3.0
## Сколько поисковиков одновременно в одной комнате без нужды.
const SEARCH_ROOM_CAP: int = 2
## Пост обыска не ближе этого к двум стенам (не угол).
const SEARCH_CORNER_PAD: float = 3.0
## Задержка реакции вида на звук.
const HEAR_REACT: Dictionary = {
	## Задержка реакции боевика на звук.
	&"runner": 0.3,
	## Задержка реакции служебных собак на звук.
	&"swarm": 0.3,
	## Задержка реакции подрывника на звук.
	&"sapper": 0.3,
	## Задержка реакции таранщика на звук.
	&"charger": 0.45,
	## Задержка реакции сапёра-диверсанта на звук.
	&"saboteur": 0.45,
	## Задержка реакции стрелка на звук.
	&"shooter": 0.7,
	## Задержка реакции гранатомётчика на звук.
	&"grenadier": 0.7,
	## Задержка реакции санинструктора на звук.
	&"medic": 0.7,
	## Задержка реакции ветерана на звук.
	&"elite": 0.7,
	## Задержка реакции снайпера на звук.
	&"sniper": 1.0,
	## Задержка реакции тяжёлого штурмовика на звук.
	&"heavy": 1.2,
	## Задержка реакции бойца со щитом на звук.
	&"shield": 1.0,
	## Задержка реакции офицера на звук.
	&"officer": 0.8,
	## Задержка реакции радиста на звук.
	&"summoner": 0.8,
}
## Множитель хода во время зарядки фонаря.
const CHARGE_MOVE: float = 0.7
## Длительность ослепления без прибора ночного видения.
const BLIND_PLAIN: float = 1.5
## Длительность ослепления с прибором ночного видения.
const BLIND_NVG: float = 2.5
## Разброс ослеплённого стрелка.
const BLIND_SPREAD: float = 0.18
## Разброс ослеплённого стрелка с прибором ночного видения.
const BLIND_SPREAD_NVG: float = 0.32
## Минимум освещённых комнат на ночном объекте.
const LIT_ROOMS_MIN: int = 1
## Максимум освещённых комнат на ночном объекте.
const LIT_ROOMS_MAX: int = 2
## Дальность конуса патруля.
const PATROL_RANGE: float = 10.0
## Половина угла конуса патруля.
const PATROL_HALF: float = 0.32
## Скорость хода патруля.
const PATROL_SPEED: float = 1.2
## Минимум точек маршрута патруля.
const PATROL_POINTS_MIN: int = 2
## Максимум точек маршрута патруля.
const PATROL_POINTS_MAX: int = 3
## Сколько противник ищет игрока после потери взгляда.
const SEARCH_TIME: float = 6.0
## --- Осада ---
# Осада: таймеры волн, комплекс из трёх помещений, вилка Средств — заглушка G/H.
## Пауза до первой волны осады.
const SIEGE_FIRST_DELAY: float = 20.0
## Короткая пауза между волнами осады.
const SIEGE_WAVE_MIN: float = 40.0
## Длинная пауза между волнами осады.
const SIEGE_WAVE_MAX: float = 60.0
## Число волн осады на стандартной сложности.
const SIEGE_WAVES: int = 12
## Число волн осады на повышенной сложности.
const SIEGE_WAVES_HARD: int = 16
## Короткая задержка следования в соседнее помещение осады.
const SIEGE_FOLLOW_MIN: float = 3.0
## Длинная задержка следования в соседнее помещение осады.
const SIEGE_FOLLOW_MAX: float = 5.0
## Потолок живых тел в осаде.
const SIEGE_ALIVE_CAP: int = 90
## Сколько ждут хвост последней волны осады.
const SIEGE_FINAL_TIMEOUT: float = 180.0
## Короткая пауза ящика осады после волны.
const SIEGE_LOOT_MIN: float = 3.0
## Длинная пауза ящика осады после волны.
const SIEGE_LOOT_MAX: float = 5.0
## Цена починки укрытия в осаде.
const SIEGE_REPAIR_COST: int = 4
## Цена укрепления укрытия в осаде.
const SIEGE_FORT_COST: int = 8
## Сколько прочности даёт укрепление укрытия.
const SIEGE_FORT_HP: int = 2
## Нижняя вилка Средств с обычного трупа в осаде.
const SIEGE_SCRAP_MIN: int = 2
## Верхняя вилка Средств с обычного трупа в осаде.
const SIEGE_SCRAP_MAX: int = 4
## Нижняя вилка Средств с ветерана в осаде.
const SIEGE_ELITE_SCRAP_MIN: int = 8
## Верхняя вилка Средств с ветерана в осаде.
const SIEGE_ELITE_SCRAP_MAX: int = 12
## Половина длины комплекса осады.
const SIEGE_HALF_X: float = 24.0
## Половина ширины комплекса осады.
const SIEGE_HALF_Z: float = 8.0
## Ширина прохода между помещениями осады.
const SIEGE_PASS: float = 4.0
## Пролёт сетки комплекса осады в клетках.
const SIEGE_GRID_SPAN: int = 13
## --- Сложность и объект ---
## Множитель здоровья противника на повышенной сложности.
const HARD_HP: float = 1.2
## Множитель урона противника на повышенной сложности.
const HARD_DAMAGE: float = 1.25
## Множитель здоровья противника по объектам.
const FLOOR_HP: Array[float] = [1.0, 1.1, 1.25]
## Множитель урона противника по объектам.
const FLOOR_DAMAGE: Array[float] = [1.0, 1.15, 1.3]
## Здоровье ветерана на цехе и дворе.
const ELITE_HP: int = 80
## Здоровье ветерана на складе.
const ELITE_FLOOR1_HP: int = 48
## Доля урона, которую держит броня ветерана.
const ELITE_ARMOR: float = 0.2
## Потолок доли брони.
const ARMOR_CAP: float = 0.8
## Доля брони, которую бронебойный патрон не замечает.
const AP_ARMOR_IGNORE: float = 0.7
## Доля брони, которую ожог не замечает.
const BURN_ARMOR_IGNORE: float = 0.5
## Множитель урона бронебойного патрона от обычного.
const AP_DAMAGE_FACTOR: float = 0.9
## Доля урона обычного патрона через пластину.
const PLATE_FMJ: float = 0.35
## Доля урона бронебойного патрона через пластину.
const PLATE_AP: float = 0.85
## Доля урона зажигательного патрона через пластину.
const PLATE_FIRE: float = 0.4
## Доля урона взрыва через пластину.
const PLATE_BLAST: float = 1.0
## Множитель урона по открытой зоне брони.
const OPEN_ZONE: float = 1.5
## Урон ожога за секунду.
const BURN_DPS: int = 12
## Длительность ожога.
const BURN_TIME: float = 3.0
## Сколько ожог запрещает лечение.
const BURN_HEAL_LOCK: float = 4.0
## Потолок множителя урона.
const DAMAGE_MULT_CAP: float = 1.6
## Нижний предел множителя времени перезарядки.
const RELOAD_MULT_FLOOR: float = 0.6
## Потолок пробития от снаряжения.
const PIERCE_CAP: int = 2
## Потолок пластин от снаряжения.
const PLATE_CAP: int = 3
## Потолок лечения за уничтожение.
const KILL_HEAL_CAP: int = 12
## Потолок множителя взрыва.
const BLAST_CAP: float = 1.5
## Шаг силы одной карточки снаряжения. Боевые эффекты снаряжения выключены.
const RELIC_POINT: float = 0.12
## Потолок урона одного попадания по командиру.
const BOSS_HIT_CAP: float = 0.04
## Потолок урона попадания по открытой зоне командира.
const BOSS_HIT_CAP_WEAK: float = 0.08
## Прочность пластины командира.
const BOSS_PLATE: int = 300
## Множитель цен на повышенной сложности.
const HARD_PRICE: float = 1.4
## Потолок глубины угрозы при наборе групп.
const THREAT_DEPTH_CAP: int = 9
## --- Счёт ---
## Очки за уничтожение одного противника.
const SCORE_KILL: int = 10
## Очки за зачищенное помещение.
const SCORE_ROOM: int = 50
## Очки за пройденный объект.
const SCORE_OBJECT: int = 300
## Очки за пережитую волну осады.
const SCORE_WAVE: int = 50
## Очки за выполненную операцию.
const SCORE_WIN: int = 1000
## Потолок бонуса за время.
const TIME_BONUS_MAX: int = 500
## Время, до которого бонус полный.
const TIME_BONUS_FULL: int = 1200
## Время, к которому бонус падает до нуля.
const TIME_BONUS_SPAN: int = 3600
## --- Код операции ---
## Наибольший допустимый код операции.
const SEED_MAX: int = 2147483646
## Сколько цифр можно ввести в код операции.
const SEED_DIGITS: int = 10


## Бонус за время: 500 до 20 мин, линейно до 0 к 60 мин. Уточняется разделом H.
static func time_bonus(elapsed: int) -> int:
	if elapsed <= TIME_BONUS_FULL:
		return TIME_BONUS_MAX
	if elapsed >= TIME_BONUS_SPAN:
		return 0
	var span: float = float(TIME_BONUS_SPAN - TIME_BONUS_FULL)
	return int(round(float(TIME_BONUS_MAX) * float(TIME_BONUS_SPAN - elapsed) / span))


## Пережитые волны осады: при победе все; иначе пришедшие минус текущая, если в ней погибли.
static func siege_scored_waves(
	arrived: int,
	died_in_current: bool,
	victory: bool,
	wave_cap: int,
) -> int:
	if victory:
		return maxi(0, wave_cap)
	var n := arrived
	if died_in_current:
		n -= 1
	return maxi(0, n)


## Пустой код допустим. Иначе только цифры 1…SEED_MAX, не длиннее SEED_DIGITS.
static func seed_text_ok(text: String) -> bool:
	var raw := text.strip_edges()
	if raw == "":
		return true
	if raw.length() > SEED_DIGITS:
		return false
	if not raw.is_valid_int():
		return false
	var value := int(raw)
	return value >= 1 and value <= SEED_MAX
