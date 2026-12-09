extends NavigationRegion3D
## Refaz a malha de navegação dos auxiliares quando o mapa muda.
##
## Esteiras ficam fora da malha (camada 4): o auxiliar anda por cima delas.
## As máquinas sólidas, as prateleiras, as paredes e o monte entram como obstáculos.

const Zones = preload("res://scripts/zones.gd")
## Pedidos em sequência viram uma refeita só; o atraso também deixa o corpo removido sair da árvore.
const DEBOUNCE := 0.2

var _timer := Timer.new()
var _baking := false
var _dirty := false


func _ready() -> void:
	_timer.one_shot = true
	_timer.timeout.connect(_bake)
	add_child(_timer)
	bake_finished.connect(_on_bake_finished)
	Factory.machine_added.connect(func(_cell): _request(DEBOUNCE))
	Factory.machine_removed.connect(func(_cell): _request(DEBOUNCE))
	# A cerca desliga a colisão na hora, mas só sai de cena ao fim da animação.
	GameState.zone_unlocked.connect(func(_zone): _request(Zones.SINK_TIME + 0.1))
	# A seção nova entra com uma caixa de colisão na hora; sem refazer a malha o auxiliar bate nela.
	GameState.section_added.connect(func(_category): _request(DEBOUNCE))
	_request(DEBOUNCE)


func _request(delay: float) -> void:
	_dirty = true
	_timer.start(maxf(delay, _timer.time_left))


func _bake() -> void:
	if _baking:
		return
	_dirty = false
	_baking = true
	bake_navigation_mesh(true)


func _on_bake_finished() -> void:
	_baking = false
	if _dirty:
		_timer.start(DEBOUNCE)
