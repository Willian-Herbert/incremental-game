extends CanvasLayer
## Interface: moedas, objetos na pilha, FPS, mira, barra da bancada e avisos.
## Só lê o estado; quem muda as coisas é o GameState.

const MESSAGE_SECONDS := 2.5

@export var player: Node

@onready var stats: Label = $Stats
@onready var progress: ProgressBar = $Progress
@onready var message: Label = $Message

var _message_time_left := 0.0


func _ready() -> void:
	GameState.message.connect(_show_message)


func _process(delta: float) -> void:
	stats.text = "Moedas: %d\nNa pilha: %d\nFPS: %d" % [
		GameState.coins, GameState.pile_count, Engine.get_frames_per_second()]
	progress.visible = player.clean_progress > 0.0
	progress.value = player.clean_progress
	_message_time_left -= delta
	message.visible = _message_time_left > 0.0


func _show_message(text: String) -> void:
	message.text = text
	_message_time_left = MESSAGE_SECONDS
