class_name KeyBinds
extends RefCounted
## Переназначение клавиш: четыре движения и пауза.
##
## Игровых действий всего пять (см. project.godot), остальное — стандартные ui_*.
## Для каждого действия в проекте заданы и клавиши, и ввод геймпада: при
## переназначении мы трогаем ТОЛЬКО клавиши, кнопки и стики геймпада остаются
## как были. Поэтому «сброс» возвращает исходный набор из project.godot целиком
## (там у движения по две клавиши: WASD и стрелки).
##
## Хранятся только отличия от умолчаний: Records.keybinds = {действие: physical_keycode}.
## Физический код (а не буква) — чтобы на русской или французской раскладке
## клавиша оставалась на том же месте, а подпись показывала латинскую букву.

## Действия в том порядке, в котором они показываются в окне «Управление».
const ACTIONS: Array[String] = ["move_left", "move_right", "move_up", "move_down", "pause"]

## Исходные события действий — снимок при первом применении.
static var _originals: Dictionary = {}

## Применить сохранённые переназначения к InputMap. Можно звать сколько угодно
## раз: сначала действия возвращаются к исходным, потом накладываются отличия.
static func apply() -> void:
	if _originals.is_empty():
		_snapshot()
	for action in ACTIONS:
		_restore(action)
		var stored: int = int(Records.keybinds.get(action, 0))
		if stored != 0:
			_replace_keys(action, stored)

## Назначить действию клавишу (физический код). Сохраняется сразу.
static func bind(action: String, physical_keycode: int) -> void:
	Records.set_keybind(action, physical_keycode)
	_replace_keys(action, physical_keycode)

## Вернуть одно действие к исходному набору из project.godot.
static func reset_action(action: String) -> void:
	Records.clear_keybind(action)
	_restore(action)

## Вернуть к умолчаниям все действия.
static func reset_all() -> void:
	Records.clear_keybinds()
	for action in ACTIONS:
		_restore(action)

## Подпись клавиш действия для кнопки: «A / ←» или «Нажми клавишу…», если пусто.
static func keys_text(action: String) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for event in InputMap.action_get_events(action):
		if not (event is InputEventKey):
			continue
		var key: InputEventKey = event
		var code: int = key.physical_keycode if key.physical_keycode != 0 else key.keycode
		var text: String = OS.get_keycode_string(code)
		if text != "" and not parts.has(text):
			parts.append(text)
	if parts.is_empty():
		return "—"
	return " / ".join(parts)

static func _snapshot() -> void:
	for action in ACTIONS:
		if not InputMap.has_action(action):
			continue
		var events: Array[InputEvent] = []
		for event in InputMap.action_get_events(action):
			events.append(event.duplicate())
		_originals[action] = events

static func _restore(action: String) -> void:
	if not _originals.has(action) or not InputMap.has_action(action):
		return
	InputMap.action_erase_events(action)
	for event in _originals[action]:
		InputMap.action_add_event(action, event)

## Оставить геймпад как есть, а клавиатуру заменить на одну клавишу.
static func _replace_keys(action: String, physical_keycode: int) -> void:
	if not InputMap.has_action(action):
		return
	var others: Array[InputEvent] = []
	for event in InputMap.action_get_events(action):
		if not (event is InputEventKey):
			others.append(event)
	InputMap.action_erase_events(action)
	for event in others:
		InputMap.action_add_event(action, event)
	var key_event: InputEventKey = InputEventKey.new()
	key_event.physical_keycode = physical_keycode
	InputMap.action_add_event(action, key_event)
