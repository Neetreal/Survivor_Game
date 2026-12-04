class_name ProjectilePool
extends Node
## Пул снарядов: стрелы и болты игрока, огненные шары и вражеские плевки.
##
## Зачем: снарядов на экране десятки — заклинания «Снаряды», «Огненный шар»,
## плевки плевунов и кольцевые залпы босса. Каждый выстрел раньше создавал узел
## (`instantiate`) вместе со свечением и следом, а по окончании — `queue_free()`;
## на плотном потоке выстрелов это заметные фризы. Пул держит готовые снаряды выключенными
## и только включает/выключает их.
##
## Виды снарядов живут в отдельных списках: у них разные сцены и разные пределы.
##
## Как работает:
##   take(kind)     — взять свободный снаряд (или создать, если пул пуст);
##   release(shot)  — выключить и вернуть в список свободных.
##
## Сам снаряд включает себя в `configure()`: если он уже в дереве (то есть взят из пула),
## выстрел применяется сразу, иначе ждёт `_ready()` (создание сцены напрямую).

# ── Сцены: preload один раз на старте, чтобы не грузить ресурс на каждый выстрел.
const BoltScene: PackedScene = preload("res://scenes/projectile.tscn")
const FireballScene: PackedScene = preload("res://scenes/fireball.tscn")
const EnemyShotScene: PackedScene = preload("res://scenes/enemy_projectile.tscn")
## Вид снаряда -> сцена.
const SCENES: Dictionary = {
	"bolt": BoltScene,
	"fireball": FireballScene,
	"enemy": EnemyShotScene,
}
## Сколько снарядов каждого вида готовим заранее.
const PREWARM: Dictionary = {
	"bolt": 48,
	"fireball": 12,
	"enemy": 24,
}
## Потолок на вид: больше одновременно на экране не бывает.
const MAX_TOTAL: Dictionary = {
	"bolt": 240,
	"fireball": 96,
	"enemy": 160,
}

## Текущий пул забега (оружие и враги берут его отсюда, чтобы не искать по дереву).
static var instance: ProjectilePool = null

var _free: Dictionary = {} # вид -> свободные снаряды
var _all: Dictionary = {} # вид -> все снаряды (для подсчёта и отладки)

func _ready() -> void:
	instance = self
	add_to_group("projectile_pool")
	for kind in SCENES.keys():
		_free[kind] = []
		_all[kind] = []
		var count: int = int(PREWARM.get(kind, 0))
		for i in range(count):
			_free[kind].append(_create(kind))

func _exit_tree() -> void:
	if instance == self:
		instance = null

## Взять снаряд нужного вида. null — если вид неизвестен или достигнут потолок.
func take(kind: String):
	if not _free.has(kind):
		return null
	var free_list: Array = _free[kind]
	if not free_list.is_empty():
		return free_list.pop_back()
	if (_all[kind] as Array).size() >= int(MAX_TOTAL.get(kind, 0)):
		return null # Потолок: лишний выстрел пропадает, зато нет тысяч узлов
	return _create(kind)

## Вернуть снаряд в пул (зовёт сам снаряд из release()).
func release(shot) -> void:
	if shot == null or not is_instance_valid(shot):
		return
	var kind: String = str(shot.get("pool_kind"))
	if not _free.has(kind):
		shot.queue_free()
		return
	shot.call("deactivate")
	var free_list: Array = _free[kind]
	if not free_list.has(shot):
		free_list.append(shot)

## Сколько свободно / всего — для отладки и тестов.
func free_count(kind: String) -> int:
	return (_free.get(kind, []) as Array).size()

func total_count(kind: String) -> int:
	return (_all.get(kind, []) as Array).size()

func _create(kind: String):
	var scene: PackedScene = SCENES[kind]
	var shot = scene.instantiate()
	shot.pool = self
	shot.pool_kind = kind
	add_child(shot)
	_all[kind].append(shot)
	return shot
