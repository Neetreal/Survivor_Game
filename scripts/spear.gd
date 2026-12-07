extends Area2D
## Копьё: короткий выпад перед игроком (референс — копьё из Terraria).
##
## Это не снаряд: древко выезжает из игрока и возвращается за 0.16 с, а всё, что
## оказалось в коридоре перед ним, получает урон и отлетает вдоль выпада.
## Узел стоит на игроке и повёрнут по направлению удара, хитбокс и визуал тянутся
## по локальной оси +X на длину `reach`.

## Сколько живёт выпад целиком.
const THRUST_TIME: float = 0.16
## За сколько древко выезжает на полную длину (остальное время — возврат).
const EXTEND_TIME: float = 0.06
## Длина заготовки-полигона: на неё делим масштаб, чтобы визуал совпал с `reach`.
const SHAFT_LENGTH: float = 36.0
## Толщина коридора попадания.
const THRUST_WIDTH: float = 52.0
## Насколько выпад начинается впереди центра игрока (чтобы не бить за спиной).
const START_OFFSET: float = 10.0
## Минимальная длина выпада: чтобы хитбокс не выродился при странных данных.
const MIN_REACH: float = 40.0

var direction: Vector2 = Vector2.RIGHT
var damage: int = 30
var reach: float = 180.0
var knockback: float = 260.0
var stun: float = 0.1
var pending_position: Vector2 = Vector2.ZERO
var hit_enemies: Array = []

@onready var visual: Polygon2D = $Visual
@onready var collision: CollisionShape2D = $CollisionShape2D

func configure(angle: float, dmg: int, reach_length: float, push: float, stun_time: float, spawn_position: Vector2) -> void:
	direction = Vector2.from_angle(angle)
	damage = dmg
	reach = maxf(reach_length, MIN_REACH)
	knockback = push
	stun = stun_time
	pending_position = spawn_position

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	global_position = pending_position
	rotation = direction.angle()
	area_entered.connect(_on_area_entered)
	# Хитбокс — коридор вперёд по локальной оси X. Форму копируем: в сцене она общая.
	var rect: RectangleShape2D = (collision.shape as RectangleShape2D).duplicate()
	rect.size = Vector2(reach, THRUST_WIDTH)
	collision.shape = rect
	collision.position = Vector2(START_OFFSET + reach * 0.5, 0.0)
	_animate_thrust()
	FX.burst(pending_position + direction * (START_OFFSET + reach), Color(0.8, 0.92, 1.0), 6, 120.0)

## Древко выезжает и возвращается; по завершении узел удаляется сам.
func _animate_thrust() -> void:
	var full_scale: float = reach / SHAFT_LENGTH
	visual.position = Vector2(START_OFFSET, 0.0) # древко начинается там же, где хитбокс
	visual.scale = Vector2(0.12, 1.0)
	var tween: Tween = create_tween()
	tween.tween_property(visual, "scale:x", full_scale, EXTEND_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(visual, "scale:x", 0.12, THRUST_TIME - EXTEND_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(queue_free)

func _physics_process(_delta: float) -> void:
	# Сигнал может пропустить врага, вошедшего на быстром шаге — проверяем перекрытия руками.
	for area in get_overlapping_areas():
		_on_area_entered(area)

func _on_area_entered(area) -> void:
	if not area.is_in_group("enemies"):
		return
	if hit_enemies.has(area):
		return
	hit_enemies.append(area)
	if area.has_method("take_damage"):
		# Толчок вдоль выпада и короткий стан — главная фишка копья.
		area.call("take_damage", damage, global_position, "spear", knockback, direction, stun)
	FX.burst(area.global_position, Color(0.75, 0.9, 1.0), 5, 90.0)
