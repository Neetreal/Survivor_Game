class_name GemPool
extends Node
## Пул кристаллов опыта: объекты переиспользуются, а не создаются и удаляются заново.
##
## Зачем: каждый убитый враг роняет кристалл. При сотне врагов на экране это сотни
## `instantiate()` и `queue_free()` в минуту — движок каждый раз создаёт узлы,
## подключает сигналы и освобождает память, а в пиках (взрыв бомбардира, волна)
## это заметно фризами. Пул держит готовые кристаллы выключенными и просто
## включает/выключает их.
##
## Как работает:
##   spawn(value, pos) — взять свободный кристалл (или создать, если пул пуст) и показать;
##   release(gem)      — спрятать, выключить физику и вернуть в список свободных.
##
## Выключенный кристалл: `visible = false`, физика не идёт, `monitoring = false`,
## его нет в группе `gems` — то есть магнит игрока, слияние и пожиратели его не видят.

const SCENE: PackedScene = preload("res://scenes/xp_gem.tscn")
## Сколько кристаллов готовим заранее. Обычно на арене их меньше, но пул растёт по мере надобности.
const PREWARM: int = 96
## Потолок: больше на карте всё равно не бывает — кристаллы сливаются.
const MAX_TOTAL: int = 400

## Текущий пул забега (враги берут его отсюда, чтобы не искать по дереву).
static var instance: GemPool = null

var _free: Array = []
var _all: Array = []

func _ready() -> void:
	instance = self
	add_to_group("gem_pool")
	prewarm(PREWARM)

func _exit_tree() -> void:
	if instance == self:
		instance = null

## Подготовить кристаллы заранее (вызывается один раз на старте забега).
func prewarm(count: int) -> void:
	for i in range(count):
		_free.append(_create())

## Взять кристалл из пула и показать его в точке.
func spawn(value: int, spawn_position: Vector2):
	var gem = null
	if not _free.is_empty():
		gem = _free.pop_back()
	elif _all.size() < MAX_TOTAL:
		gem = _create()
	else:
		return null # Потолок: такое количество кристаллов на карте уже не читается
	gem.activate(value, spawn_position)
	return gem

## Вернуть кристалл в пул (зовёт сам кристалл из collect()/merge()).
func release(gem) -> void:
	if gem == null or not is_instance_valid(gem):
		return
	gem.deactivate()
	if not _free.has(gem):
		_free.append(gem)

## Сколько кристаллов сейчас свободно / всего — для отладки и тестов.
func free_count() -> int:
	return _free.size()

func total_count() -> int:
	return _all.size()

func _create():
	var gem = SCENE.instantiate()
	gem.pool = self
	add_child(gem)
	_all.append(gem)
	return gem
