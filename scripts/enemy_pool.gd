class_name EnemyPool
extends Node
## Пул врагов: все типы — из одной сцены (`enemy.tscn`), различие задаёт `configure()`.
##
## Зачем: врагов на экране до 165 (лимит сложности + бонус «Арены»), и каждый за забег
## создаётся заново — `instantiate()` со спрайтом, сигналом и физикой плюс `queue_free()`
## на смерть. На плотной волне это сотни созданий в минуту и заметные фризы.
## Пул держит готовых врагов выключенными и переиспользует их.
##
## Особенность, которой нет у пулов кристаллов и снарядов: враг — участник реестра
## `Enemies` и циклов урона. Поэтому возврат в оборот идёт **не сразу**:
##   release(enemy) — враг гаснет в тот же кадр (невидим, физика off, уведён за карту),
##                    но остаётся в реестре до конца кадра;
##   _process()     — в конце кадра он снимается с учёта и попадает в свободные.
## Иначе ссылка на «только что убитого» ещё гуляла бы по циклам урона и расталкивания
## того же кадра, и враг мог быть переиспользован прямо посреди такого цикла.
##
## Сам враг включается в `configure()`: если он уже в дереве (взят из пула), бой
## начинается сразу, иначе ждёт `_ready()` (создание сцены напрямую).

const SCENE: PackedScene = preload("res://scenes/enemy.tscn")
## Сколько врагов готовим заранее: на старте забега их на экране единицы.
const PREWARM: int = 32
## Потолок чуть выше лимита врагов (90/120/150 + 15 «Арена»): дальше пул не растёт.
const MAX_TOTAL: int = 180

## Текущий пул забега (спавн берёт врагов отсюда).
static var instance: EnemyPool = null

var _free: Array = [] # готовые к бою
var _all: Array = [] # все созданные (для подсчёта и отладки)
var _cooling: Array = [] # погибли в этом кадре, вернуть в оборот можно со следующего

func _ready() -> void:
	instance = self
	add_to_group("enemy_pool")
	for i in range(PREWARM):
		_free.append(_create())

func _exit_tree() -> void:
	if instance == self:
		instance = null

## Конец кадра: погибшие снимаются с учёта и возвращаются в свободные.
func _process(_delta: float) -> void:
	if _cooling.is_empty():
		return
	for enemy in _cooling:
		if is_instance_valid(enemy):
			Enemies.unregister(enemy)
			_free.append(enemy)
	_cooling.clear()

## Взять врага под спавн. null — если пул упёрся в потолок (тогда спавн создаст сцену сам).
func take():
	if not _free.is_empty():
		return _free.pop_back()
	if _all.size() >= MAX_TOTAL:
		return null
	return _create()

## Погасить врага и поставить в очередь на возврат (зовёт сам враг из die()).
func release(enemy) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	enemy.call("deactivate")
	if _free.has(enemy) or _cooling.has(enemy):
		return
	_cooling.append(enemy)

## Сколько свободно / всего — для отладки и тестов.
func free_count() -> int:
	return _free.size()

func total_count() -> int:
	return _all.size()

func _create():
	var enemy = SCENE.instantiate()
	enemy.pool = self
	add_child(enemy)
	_all.append(enemy)
	return enemy
