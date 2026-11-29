extends Area2D
## Кристалл опыта: притягивается к игроку и даёт опыт.
## Тира по ценности: 1-4 малый, 5-19 средний, 20-49 большой, 50+ огромный —
## тир читается по размеру и цвету (см. Palette.gem()).
## Близкие кристаллы со временем сливаются в один более ценный —
## так куча мелких превращается в один крупный и не нагружает игру.
##
## Кристаллы живут в пуле (scripts/gem_pool.gd): `activate()` показывает и включает
## объект, `deactivate()` прячет и выключает, `release()` возвращает в пул.
## Никакого `_ready()` для настройки — он выполняется один раз за всю жизнь объекта.

const MERGE_RADIUS: float = 42.0
const MERGE_INTERVAL: float = 0.5
const COLLECT_RADIUS: float = 22.0

var gem_value: int = 1
var pool = null # GemPool, из которого взят кристалл (null — создан напрямую)
var player = null
var merge_timer: float = 0.0
var merging: bool = false
## Для сцены без пула: что активировать, когда _ready уже отработал.
var pending_activate: bool = false
var pending_value: int = 1
var pending_position: Vector2 = Vector2.ZERO

@onready var visual: Polygon2D = $Visual
@onready var body: Sprite2D = $Body

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	# Одноразовая настройка: спрайт, сигнал и ссылка на игрока.
	# Спрайт кристалла почти бесцветный — тир задаётся тинтом (см. apply_tier_visuals).
	FxVisual.use_sprite(body, visual, "fx_gem")
	body_entered.connect(_on_body_entered)
	player = get_tree().get_first_node_in_group("player")
	deactivate()
	# Прямое создание без пула (например, отдельно запущенная сцена): включаемся сразу.
	if pending_activate:
		activate(pending_value, pending_position)

## Устаревший способ создания без пула: запомнить данные до _ready.
func configure(value: int, spawn_position: Vector2) -> void:
	pending_value = value
	pending_position = spawn_position
	pending_activate = true

## Показать кристалл в точке: включить физику, детект игрока и группу для магнита.
func activate(value: int, spawn_position: Vector2) -> void:
	gem_value = value
	merging = false
	merge_timer = randf_range(0.4, 1.0) # Разброс таймеров, чтобы не все проверяли в один кадр
	if player == null:
		player = get_tree().get_first_node_in_group("player")
	global_position = spawn_position
	# Кристаллы — ранние дети Main (пул): без явного z_index кучка пряталась бы за врагами.
	z_index = 1
	scale = Vector2.ONE
	apply_tier_visuals()
	visible = true
	add_to_group("gems")
	set_physics_process(true)
	# monitoring меняется отложенно: вызов может прийти из физического колбэка.
	set_deferred("monitoring", true)

## Спрятать и выключить: магнит, слияние и пожиратели такой кристалл не видят.
func deactivate() -> void:
	remove_from_group("gems")
	visible = false
	set_physics_process(false)
	merge_timer = 0.0
	merging = false
	set_deferred("monitoring", false)

## Вернуть кристалл в пул (или удалить, если пула нет — например, при прямом создании).
func release() -> void:
	if pool != null and is_instance_valid(pool):
		pool.release(self)
	else:
		queue_free()

## Прибавить к ценности: слияние двух кристаллов и разлив накопленного опыта
## (если пул упёрся в потолок, ценность доливается в уже выпавший кристалл).
func add_value(extra: int) -> void:
	if extra <= 0:
		return
	gem_value += extra
	apply_tier_visuals()

func apply_tier_visuals() -> void:
	# Тир задаётся размером и цветом; цвета берутся из Palette — с включённой
	# палитрой для дальтоников они уходят в бело-синюю гамму.
	if gem_value >= 50:
		scale = Vector2(2.1, 2.1)
	elif gem_value >= 20:
		scale = Vector2(1.7, 1.7)
	elif gem_value >= 5:
		scale = Vector2(1.35, 1.35)
	else:
		scale = Vector2(1.0, 1.0)
	FxVisual.set_color(body, visual, Palette.gem(gem_value))

func _physics_process(delta: float) -> void:
	if player != null:
		var to_player: Vector2 = player.global_position - global_position
		var dist: float = to_player.length()
		var magnet: float = float(player.get("magnet_radius"))
		if dist < magnet and dist > 1.0:
			var pull_speed: float = 260.0 + (1.0 - dist / magnet) * 500.0
			global_position += to_player.normalized() * pull_speed * delta
		elif dist <= COLLECT_RADIUS:
			collect()
			return
	if is_queued_for_deletion():
		return
	merge_timer -= delta
	if merge_timer <= 0.0:
		merge_timer = MERGE_INTERVAL
		try_merge()

func try_merge() -> void:
	# Поглощаем одного соседа за проверку — следующее слияние через интервал.
	# Так большая куча кристаллов превращается в один крупный постепенно и без лагов.
	if merging or is_queued_for_deletion():
		return
	for other in get_tree().get_nodes_in_group("gems"):
		if other == self or other.is_queued_for_deletion():
			continue
		if bool(other.get("merging")):
			continue
		if global_position.distance_squared_to(other.global_position) <= MERGE_RADIUS * MERGE_RADIUS:
			merging = true
			other.set("merging", true)
			add_value(int(other.get("gem_value")))
			other.call("release")
			return

func collect() -> void:
	# Лежащий в пуле кристалл уже не в группе gems — второй раз не собираем.
	if not is_in_group("gems"):
		return
	AudioManager.play("gem", -12.0)
	FX.burst(global_position, Palette.gem_burst(), 5, 70.0)
	if player != null and player.has_method("add_xp"):
		player.call("add_xp", gem_value)
	release()

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		collect()
