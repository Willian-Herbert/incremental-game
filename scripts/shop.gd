extends CanvasLayer
## Painel da loja: compra upgrades e pede para posicionar máquinas.

signal place_requested(type: String)

const Rules = preload("res://scripts/rules.gd")
const UPGRADES := ["carry", "clean_speed", "highlight", "magnet", "walk_speed"]
const MACHINES := ["washer", "conveyor", "sorter", "arm", "bin"]

@export var player: Node

@onready var rows: VBoxContainer = $Panel/Margin/Box/Rows
var entries: Array[Dictionary] = []

@onready var close_button: Button = $Panel/Margin/Box/Close


func _ready() -> void:
	close_button.pressed.connect(close)
	_build_rows()
	_build_new_game()
	GameState.purchased.connect(func(_item, _cost): _refresh())
	var timer := Timer.new()
	timer.wait_time = 0.5
	timer.timeout.connect(_refresh)
	add_child(timer)
	timer.start()


func is_open() -> bool:
	return visible


func open() -> void:
	if visible:
		return
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()


func close() -> void:
	if not visible:
		return
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# Esc é tratado aqui e consumido, para o jogador não soltar o mouse de novo.
func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


# As linhas são criadas uma vez e só atualizadas: trocar um botão entre o
# aperto e a soltura do mouse faria o clique se perder.
func _build_rows() -> void:
	for item in UPGRADES:
		_add_row(item, true, func(): GameState.try_buy(player.PLAYER_ID, item))
	for item in MACHINES:
		_add_row(item, false, func():
			close()
			place_requested.emit(item), "Posicionar")
	_add_row("helper", false, func(): Factory.try_buy_helper(player.PLAYER_ID))


func _build_new_game() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.dialog_text = "Apagar o progresso e começar de novo?"
	dialog.confirmed.connect(SaveGame.new_game)
	add_child(dialog)
	var button := Button.new()
	button.text = "Novo jogo"
	button.pressed.connect(dialog.popup_centered)
	close_button.get_parent().add_child(button)
	close_button.get_parent().move_child(button, close_button.get_index())


func _add_row(item: String, is_upgrade: bool, on_press: Callable, button_text := "Comprar") -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.custom_minimum_size.x = 360
	var button := Button.new()
	button.text = button_text
	button.pressed.connect(on_press)
	row.add_child(label)
	row.add_child(button)
	rows.add_child(row)
	entries.append({item = item, is_upgrade = is_upgrade, label = label, button = button})


func _refresh() -> void:
	if not visible:
		return
	for entry in entries:
		var item: String = entry.item
		var price := GameState.price(item)
		var level := GameState.upgrade_level(item)
		var max_level: int = GameState.config.get_value("costs", item)[2]
		var buyable := Rules.can_buy(level, max_level) if entry.is_upgrade else true
		entry.label.text = Rules.shop_label(item, level, max_level, price, entry.is_upgrade)
		entry.button.disabled = not (buyable and GameState.coins >= price)
