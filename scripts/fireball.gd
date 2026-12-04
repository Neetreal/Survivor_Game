extends Area2D
## Огненный шар: летит до первого врага и взрывается по площади.
##
## Живёт в пуле (`scripts/projectile_pool.gd`): `configure()` задаёт выстрел и сразу
## включает шар (если его взяли из пула), `release()` возвращает в пул.
## `_ready()` выполняется один раз за всю жизнь объекта — здесь только одноразовая
## настройка: сигнал, свечение и след.

const NovaRingScene: PackedScene = preload("res://scenes/nova_ring.tscn")
const FIRE_COLOR: Color = Color(1.0, 0.55, 0.2)
const TRAIL_COLOR: Color = Color(1.0, 0.5, 0.2)

var direction: Vector2 = Vector2.RIGHT
var damage: int = 20
var speed: float = 460.0
var explosion_radius: float = 75.0
var max_range: float = 380.0
var traveled: float = 0.0
var pending_position: Vector2 = Vector2.ZERO
var exploded: bool = false
## Пул, из которого взят шар (null — создан напрямую), и вид снаряда в пуле.
var pool = null
var pool_kind: String = "fireball"
## Выстрел применён: шар летит. Выключенный шар в пуле не двигается и не бьёт.
var in_use: bool = false
## configure() вызвали до попадания в дерево — включимся в _ready().
var pending_activate: bool = false
## Первый кадр после включения: список пересечений ещё от прошлого полёта.
var skip_overlap_frame: bool = false

@onready var visual: Polygon2D = $Visual
@onready var body: Sprite2D = $Body
var glow: Sprite2D = null
var trail: TrailLine = null

func configure(angle: float, dmg: int, spd: float, explosion_rad: float, spawn_position: Vector2) -> void:
	direction = Vector2.from_angle(angle)
	damage = dmg
	speed = spd
	explosion_radius = explosion_rad
	pending_position = spawn_position
	pending_activate = true
	if is_inside_tree():
		activate()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	area_entered.connect(_on_area_entered)
	glow = FxVisual.add_glow(self, FIRE_COLOR, 46.0, 0.6)
	trail = FxVisual.add_trail(self, TRAIL_COLOR, 9.0, 0.26)
	if pending_activate:
		activate()
	else:
		deactivate()

## Включить шар: показать, включить физику и детект, обнулить прошлый полёт.
func activate() -> void:
	pending_activate = false
	in_use = true
	exploded = false
	traveled = 0.0
	skip_overlap_frame = true
	z_index = 2 # Поверх врагов (у них z_index 0)
	global_position = pending_position
	rotation = direction.angle()
	visual.visible = true
	body.visible = false
	FxVisual.use_sprite(body, visual, "fx_fireball")
	FxVisual.tint_glow(glow, FIRE_COLOR, 46.0, 0.6)
	if trail != null:
		trail.setup(self, TRAIL_COLOR, 9.0, 0.26)
		trail.set_process(true)
	visible = true
	set_physics_process(true)
	set_deferred("monitoring", true)
	FX.burst(global_position, Color(1.0, 0.6, 0.25), 5, 80.0)

## Спрятать шар: он ждёт в пуле следующего выстрела.
func deactivate() -> void:
	in_use = false
	visible = false
	set_physics_process(false)
	set_deferred("monitoring", false)
	if trail != null:
		trail.set_process(false)
		trail.reset()

## Вернуть шар в пул (или удалить, если пула нет — например, при прямом создании).
func release() -> void:
	if pool != null and is_instance_valid(pool):
		pool.release(self)
	else:
		queue_free()

func _physics_process(delta: float) -> void:
	if not in_use:
		return
	var step: float = speed * delta
	global_position += direction * step
	traveled += step
	if traveled >= max_range:
		release()
		return
	# Сразу после включения список пересечений ещё от прошлого полёта — пропускаем кадр.
	if skip_overlap_frame:
		skip_overlap_frame = false
		return
	for area in get_overlapping_areas():
		_on_area_entered(area)
		if not in_use:
			break

func _on_area_entered(area) -> void:
	if not in_use:
		return
	if area.is_in_group("enemies"):
		explode()

func explode() -> void:
	if exploded or not in_use:
		return
	exploded = true
	AudioManager.play("explosion", -4.0)
	FX.burst(global_position, Color(1.0, 0.55, 0.25), 20, 180.0)
	FX.shake(0.55, 4.5)
	for enemy in Enemies.all():
		if global_position.distance_to(enemy.global_position) <= explosion_radius:
			enemy.call("take_damage", damage, global_position, "fireball")
	var ring = NovaRingScene.instantiate()
	ring.configure(explosion_radius, global_position, Color(1.0, 0.55, 0.25))
	get_tree().current_scene.call_deferred("add_child", ring)
	release()
