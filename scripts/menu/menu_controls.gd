class_name MenuControls
extends MenuPanel
## Окно «Управление»: переназначение клавиш движения и паузы.
##
## Строки строятся кодом (пять действий — это пять пар «название + клавиша»),
## поэтому в сцене лежат только заголовок, прокрутка и две кнопки.

## Подписи действий — в том же порядке, что KeyBinds.ACTIONS.
const ACTION_LABELS: Array[String] = ["Влево", "Вправо", "Вверх", "Вниз", "Пауза"]

@onready var rows: VBoxContainer = $VBox/Scroll/Rows
@onready var reset_button: Button = $VBox/ResetButton
@onready var back_button: Button = $VBox/BackButton

## Действие, для которого ждём нажатие ("" — ничего не ждём).
var listening_action: String = ""
## Кнопка, которую подсвечиваем во время ожидания.
var listening_button: Button = null

func _ready() -> void:
	reset_button.pressed.connect(_on_reset_pressed)
	back_button.pressed.connect(back)

## Показ окна: пересобрать строки (клавиши могли измениться) и отдать фокус.
func open() -> void:
	rebuild()
	back_button.grab_focus()

## Собрать список действий заново. Строки пересоздаются, чтобы после сброса
## и смены языка не пришлось отдельно обновлять каждую подпись.
func rebuild() -> void:
	_stop_listening()
	clear_list(rows)
	for i in range(KeyBinds.ACTIONS.size()):
		var action: String = KeyBinds.ACTIONS[i]
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var label: Label = Label.new()
		label.text = Loc.t(ACTION_LABELS[i])
		label.add_theme_font_size_override("font_size", UIScale.font(16))
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

		var key_button: Button = Button.new()
		key_button.custom_minimum_size = Vector2(200, 40)
		key_button.add_theme_font_size_override("font_size", UIScale.font(16))
		key_button.text = KeyBinds.keys_text(action)
		key_button.pressed.connect(_on_key_button_pressed.bind(action, key_button))

		row.add_child(label)
		row.add_child(key_button)
		rows.add_child(row)

func _on_key_button_pressed(action: String, button: Button) -> void:
	click()
	_stop_listening()
	listening_action = action
	listening_button = button
	button.text = Loc.t("Нажми клавишу…")

## Перехват нажатия: пока ждём клавишу, панель забирает ввод себе, чтобы
## меню не закрылось по Esc и кнопки не сработали от той же клавиши.
func _input(event: InputEvent) -> void:
	if listening_action == "" or not is_visible_in_tree():
		return
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event
	if not key_event.pressed or key_event.echo:
		return
	get_viewport().set_input_as_handled()
	# Физический код важнее буквы: на русской раскладке «W» остаётся «W».
	var code: int = key_event.physical_keycode
	if code == 0:
		code = key_event.keycode
	if code == KEY_ESCAPE:
		_stop_listening()
		click()
		return
	if code == KEY_BACKSPACE or code == KEY_DELETE:
		# Backspace/Delete — вернуть умолчание именно для этого действия.
		KeyBinds.reset_action(listening_action)
	else:
		KeyBinds.bind(listening_action, code)
	_stop_listening()
	click()

func _on_reset_pressed() -> void:
	click()
	KeyBinds.reset_all()
	rebuild()
	back_button.grab_focus()

## Закончить ожидание: вернуть кнопке подпись с текущими клавишами действия.
func _stop_listening() -> void:
	if listening_action != "" and listening_button != null and is_instance_valid(listening_button):
		listening_button.text = KeyBinds.keys_text(listening_action)
	listening_action = ""
	listening_button = null
