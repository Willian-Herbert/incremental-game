extends Node
## Estado central do jogo (autoload "GameState").

var config := ConfigFile.new()


func _ready() -> void:
	var err := config.load("res://config/game.cfg")
	if err != OK:
		push_error("Não consegui ler config/game.cfg (erro %d)" % err)
