extends Area2D
## Копьё: короткий выпад перед игроком (референс — копьё из Terraria).
##
## Это не снаряд: древко медленно выезжает из игрока и возвращается за 0.34 с, а всё,
## что оказалось в коридоре перед ним, получает урон и отлетает вдоль выпада.
## Копьё **привязано к игроку** (как в Terraria): пока оно выдвинуто, оно едет вместе
## с ним, а направление удара остаётся тем, каким было в момент замаха.
## Узел повёрнут по направлению удара, хитбокс и визуал тянутся по локальной оси +X.

## За сколько древко выезжает на полную длину. Выпад тяжёлый, не мгновенный.
const EXTEND_TIME: float = 0.14
## Возврат древка — чуть дольше выпада, чтобы удар читался глазом.
const RETURN_TIME: float = 0.20
## Сколько живёт выпад целиком (за это время узел удаляется).
const THRUST_TIME: float = EXTEND_TIME + RETURN_TIME
## Длина заготовки-полигона: на неё делим масштаб, чтобы визуал совпал с `reach`.
const SHAFT_LENGTH: float = 36.0
## Толщина коридора попадания.
const THRUST_WIDTH: float = 52.0
## Насколько выпад начинается впереди центра игрока (чтобы не бить за спиной).
const START_OFFSET: float = 10.0
## Минимальная длина выпада: чтобы хитбокс не выродился при странных данных.
const MIN_REACH: float = 40.0

var direction: Vector2 = Vector2.RIGHT
var damage: int = 24
var reach: float = 180.0
var knockback: float = 260.0
var stun: float = 0.1
var hit_enemies: Array = []
## К кому привязано копьё: за ним оно и едет, пока выпад не закончится.
var anchor: Node2D = null

@onready var visual: Polygon2D = $Visual
@onready var collision: CollisionShape2D = $CollisionShape2D

func configure(angle: float, dmg: int, reach_length: float, push: float, stun_time: float, anchor_node: Node2D) -> void:
	direction = Vector2.from_angle(angle)
	damage = dmg
	reach = maxf(reach_length, MIN_REACH)
	knockback = push
	stun = stun_time
	anchor = anchor_node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	rotation = direction.angle()
	_follow_anchor()
	area_entered.connect(_on_area_entered)
	# Хитбокс — коридор вперёд по локальной оси X. Форму копируем: в сцене она общая.
	var rect: RectangleShape2D = (collision.shape as RectangleShape2D).duplicate()
	rect.size = Vector2(reach, THRUST_WIDTH)
	collision.shape = rect
	_animate_thrust()
	_update_hitbox() # сразу короткий: иначе первый физический тик ударит на всю длину

## Древко выезжает и возвращается; по завершении узел удаляется сам.
func _animate_thrust() -> void:
	var full_scale: float = reach / SHAFT_LENGTH
	visual.position = Vector2(START_OFFSET, 0.0) # древко начинается там же, где хитбокс
	visual.scale = Vector2(0.12, 1.0)
	var tween: Tween = create_tween()
	tween.tween_property(visual, "scale:x", full_scale, EXTEND_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_on_full_extension)
	tween.tween_property(visual, "scale:x", 0.12, RETURN_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(queue_free)

## Вспышка на наконечнике — ровно в момент, когда копьё дотянулось до цели.
func _on_full_extension() -> void:
	FX.burst(global_position + direction * (START_OFFSET + reach), Color(0.8, 0.92, 1.0), 6, 120.0)

func _process(_delta: float) -> void:
	_follow_anchor()
	_update_hitbox()

## Копьё держится в руках: если игрок убежал во время выпада, древко едет за ним,
## а не остаётся в воздухе на месте замаха. Направление при этом не меняется.
func _follow_anchor() -> void:
	if is_instance_valid(anchor):
		global_position = anchor.global_position

## Хитбокс едет вместе с древком: пока копьё не дотянулось до врага, оно его не бьёт.
## Иначе при медленном выпаде урон прилетал бы на всю длину сразу.
func _update_hitbox() -> void:
	var length: float = clampf(SHAFT_LENGTH * visual.scale.x, 12.0, reach)
	var rect: RectangleShape2D = collision.shape as RectangleShape2D
	rect.size = Vector2(length, THRUST_WIDTH)
	collision.position = Vector2(START_OFFSET + length * 0.5, 0.0)

func _physics_process(_delta: float) -> void:
	_follow_anchor()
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
