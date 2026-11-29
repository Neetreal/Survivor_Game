class_name TouchStick
extends Control
## Экранный джойстик для сенсорных устройств (смартфоны и планшеты).
##
## Появляется только там, где есть сенсорный экран: `OS.has_feature("mobile")`
## или `DisplayServer.is_touchscreen_available()`. На обычном ПК его нет вовсе —
## джойстик не мешает и не перехватывает мышь.
##
## Как работает: касание в ЛЕВОЙ половине экрана ставит «пятку» в точку касания
## (плавающий стик — палец всегда там, где удобно), вектор отклонения от пятки
## и есть направление движения. Правая половина свободна: там кнопки интерфейса
## и пауза, джойстик туда не лезет. Оружие стреляет само, поэтому одной палочки
## движения достаточно.
##
## Для проверки на ПК (в редакторе тачскрина нет) поставь FORCE_ON_DESKTOP = true:
## джойстик появится и будет работать от мыши.

## Показывать джойстик и на ПК без тачскрина — только для ручной проверки.
const FORCE_ON_DESKTOP: bool = false
## Мёртвая зона в долях радиуса: мелкое дрожание пальца не двигает героя.
const DEAD_ZONE: float = 0.18
## Радиус хода «пятки» — доля высоты экрана (с зажимом в пикселях).
const RADIUS_OF_SCREEN: float = 0.11
const RADIUS_MIN: float = 56.0
const RADIUS_MAX: float = 130.0

## Текущее направление движения (-1..1 по каждой оси), читает player.gd.
var value: Vector2 = Vector2.ZERO

var _active: bool = false
## Индекс касания (для мыши -1), чтобы несколько пальцев не перебивали друг друга.
var _pointer_index: int = -1
var _origin: Vector2 = Vector2.ZERO
var _radius: float = RADIUS_MIN

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group("touch_stick")
	visible = is_touch_device()
	# На ПК без тачскрина ввод не слушаем совсем — лишней работы нет.
	set_process_input(visible)

## Есть ли смысл показывать джойстик на этом устройстве.
static func is_touch_device() -> bool:
	if FORCE_ON_DESKTOP:
		return true
	return OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event
		if touch.pressed and not _active:
			_start(touch.index, _to_canvas_point(touch.position))
		elif not touch.pressed and _active and touch.index == _pointer_index:
			_stop()
		return
	if event is InputEventScreenDrag and _active and event.index == _pointer_index:
		_drag(_to_canvas_point(event.position))
		return
	# Мышь: нужна для проверки на ПК (FORCE_ON_DESKTOP) и для планшетов с мышью.
	if event is InputEventMouseButton:
		var mouse: InputEventMouseButton = event
		if mouse.button_index != MOUSE_BUTTON_LEFT:
			return
		if mouse.pressed and not _active:
			_start(-1, _to_canvas_point(mouse.position))
		elif not mouse.pressed and _active and _pointer_index == -1:
			_stop()
		return
	if event is InputEventMouseMotion and _active and _pointer_index == -1:
		_drag(_to_canvas_point(event.position))

## Позиция события приходит в координатах канвы, а рисуем мы в локальных.
func _to_canvas_point(event_position: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * event_position

func _start(pointer_index: int, point: Vector2) -> void:
	# Правая половина экрана — не наша: там кнопки интерфейса.
	if point.x > get_viewport_rect().size.x * 0.5:
		return
	_active = true
	_pointer_index = pointer_index
	_origin = point
	_radius = clampf(get_viewport_rect().size.y * RADIUS_OF_SCREEN, RADIUS_MIN, RADIUS_MAX)
	value = Vector2.ZERO
	queue_redraw()

func _drag(point: Vector2) -> void:
	var offset: Vector2 = point - _origin
	var distance: float = offset.length()
	if distance <= _radius * DEAD_ZONE:
		value = Vector2.ZERO
	else:
		# За пределом радиуса — максимум (ход ограничен, как у стика геймпада).
		value = (offset / _radius).limit_length(1.0)
	queue_redraw()

func _stop() -> void:
	_active = false
	_pointer_index = -1
	value = Vector2.ZERO
	queue_redraw()

## Рисуем только пока палец на экране: в спокойном состоянии ничего не висит.
func _draw() -> void:
	if not _active:
		return
	draw_circle(_origin, _radius, Color(1.0, 1.0, 1.0, 0.10))
	draw_arc(_origin, _radius, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, 0.30), 3.0)
	draw_circle(_origin + value * _radius, _radius * 0.42, Color(1.0, 1.0, 1.0, 0.32))
