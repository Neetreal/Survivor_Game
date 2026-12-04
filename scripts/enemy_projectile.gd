extends Area2D
## Снаряд врага (плевун): летит в игрока и наносит урон при касании.
##
## Живёт в пуле (`scripts/projectile_pool.gd`): `configure()` задаёт выстрел и сразу
## включает снаряд (если его взяли из пула), `release()` возвращает в пул.
## `_ready()` выполняется один раз за всю жизнь объекта — здесь только одноразовая
## настройка: сигнал, свечение и след.

## Сколько живёт выстрел: плевуны стреляют издалека, снаряд не должен лететь вечно.
const LIFE: float = 3.0

var direction: Vector2 = Vector2.RIGHT
var damage: int = 10
var speed: float = 300.0
var life: float = LIFE
var pending_position: Vector2 = Vector2.ZERO
## Пул, из которого взят снаряд (null — создан напрямую), и вид снаряда в пуле.
var pool = null
var pool_kind: String = "enemy"
## Выстрел применён: снаряд летит. Выключенный снаряд в пуле не двигается и не бьёт.
var in_use: bool = false
## configure() вызвали до попадания в дерево — включимся в _ready().
var pending_activate: bool = false

@onready var visual: Polygon2D = $Visual
@onready var body: Sprite2D = $Body
var glow: Sprite2D = null
var trail: TrailLine = null

func configure(angle: float, dmg: int, spd: float, spawn_position: Vector2) -> void:
	direction = Vector2.from_angle(angle)
	damage = dmg
	speed = spd
	pending_position = spawn_position
	pending_activate = true
	if is_inside_tree():
		activate()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	body_entered.connect(_on_body_entered)
	var shot_color: Color = Palette.enemy_shot()
	glow = FxVisual.add_glow(self, shot_color, 26.0, 0.5)
	trail = FxVisual.add_trail(self, shot_color, 5.0, 0.16)
	if pending_activate:
		activate()
	else:
		deactivate()

## Включить снаряд: показать, включить физику и детект, обнулить прошлый полёт.
func activate() -> void:
	pending_activate = false
	in_use = true
	life = LIFE
	# Палитра могла смениться (режим для дальтоников) — цвет берём заново на каждый выстрел.
	var shot_color: Color = Palette.enemy_shot()
	visual.visible = true
	visual.color = shot_color
	body.visible = false
	# Тинт спрайта только затемняет (modulate умножается), поэтому с включённой
	# палитрой для дальтоников показываем фигуру чистого цвета палитры.
	if not Palette.enabled():
		FxVisual.use_sprite(body, visual, "fx_venom")
	# Поверх врагов (у них z_index 0): снаряд не должен прятаться за спрайтом.
	z_index = 1
	global_position = pending_position
	FxVisual.tint_glow(glow, shot_color, 26.0, 0.5)
	if trail != null:
		trail.setup(self, shot_color, 5.0, 0.16)
		trail.set_process(true)
	visible = true
	set_physics_process(true)
	set_deferred("monitoring", true)
	FX.burst(global_position, shot_color, 3, 60.0)

## Спрятать снаряд: он ждёт в пуле следующего выстрела.
func deactivate() -> void:
	in_use = false
	visible = false
	set_physics_process(false)
	set_deferred("monitoring", false)
	if trail != null:
		trail.set_process(false)
		trail.reset()

## Вернуть снаряд в пул (или удалить, если пула нет — например, при прямом создании).
func release() -> void:
	if pool != null and is_instance_valid(pool):
		pool.release(self)
	else:
		queue_free()

func _physics_process(delta: float) -> void:
	if not in_use:
		return
	global_position += direction * speed * delta
	life -= delta
	if life <= 0.0:
		release()
		return
	if absf(global_position.x) > 1650.0 or absf(global_position.y) > 1650.0:
		release()

func _on_body_entered(body: Node) -> void:
	if not in_use:
		return
	if body.is_in_group("player") and body.has_method("take_damage"):
		body.call("take_damage", damage)
		FX.burst(global_position, Palette.enemy_shot(), 5, 90.0)
		release()
