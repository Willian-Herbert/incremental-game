extends Node
## Estado central do jogo (autoload "GameState").
##
## Aqui fica tudo que o coop vai precisar sincronizar: objetos, prateleiras,
## o que cada jogador tem na mão e as moedas. Os outros nós só LEEM daqui e
## fazem pedidos (try_pick, try_store, restore, drop) passando o id do jogador.
## Só este script muda o estado, e avisa as mudanças por sinais. No coop, os
## pedidos viram RPCs para o host e os sinais atualizam a tela de cada cliente.

const Rules = preload("res://scripts/rules.gd")

enum Where { PILE, HAND, FLOOR, SHELF }

signal object_picked(id: int, from: int)  # from é um Where (PILE ou FLOOR)
signal object_dropped(id: int)
signal object_stored(id: int, slot: int, from: Transform3D)
signal held_changed(player_id: int)
signal message(text: String)

var config := ConfigFile.new()
## Um Dictionary por objeto: category, rare, clean, where, transform, slot.
## O índice no array é o id do objeto.
var objects: Array[Dictionary] = []
## Uma lista de ids por categoria; a posição na lista é a vaga.
var shelves: Array = [[], [], [], [], []]
## id do jogador -> id do objeto na mão (sem entrada = mão vazia).
var held := {}
var coins := 0
var pile_count := 0


func _ready() -> void:  # autoloads ficam prontos antes da cena principal
	var err := config.load("res://config/game.cfg")
	if err != OK:
		push_error("Não consegui ler config/game.cfg (erro %d)" % err)
		return
	generate_pile()


## Gera os objetos sujos num monte em volta da origem.
func generate_pile() -> void:
	var count: int = config.get_value("pile", "count")
	var chance: float = config.get_value("pile", "rare_chance")
	var radius: float = config.get_value("pile", "radius")
	var height: float = config.get_value("pile", "height")
	var rng := RandomNumberGenerator.new()
	rng.seed = config.get_value("pile", "seed")
	objects.clear()
	for i in count:
		var distance := radius * sqrt(rng.randf())  # sqrt espalha por igual no disco
		var angle := rng.randf() * TAU
		var top := height * (1.0 - distance / radius)
		var y := 0.15 + top * sqrt(rng.randf())  # mais objetos perto da superfície
		var rot := Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU
		objects.append({
			category = rng.randi_range(0, 4),
			rare = Rules.roll_rare(rng, chance),
			clean = false,
			where = Where.PILE,
			transform = Transform3D(Basis.from_euler(rot), Vector3(cos(angle) * distance, y, sin(angle) * distance)),
			slot = -1,
		})
	pile_count = count


func held_by(player_id: int) -> int:
	return held.get(player_id, -1)


func try_pick(player_id: int, id: int) -> void:
	if held_by(player_id) != -1:
		return
	var obj := objects[id]
	var from: int = obj.where
	if from != Where.PILE and from != Where.FLOOR:
		return  # outro jogador pegou antes
	if from == Where.PILE:
		pile_count -= 1
	obj.where = Where.HAND
	held[player_id] = id
	object_picked.emit(id, from)
	held_changed.emit(player_id)


## from: de onde a animação de encaixe começa (a mão de quem guardou).
func try_store(player_id: int, shelf_category: int, from: Transform3D) -> void:
	var id := held_by(player_id)
	if id == -1:
		return
	var obj := objects[id]
	var slots: int = config.get_value("shelf", "columns") * config.get_value("shelf", "rows")
	var problem := Rules.store_problem(shelf_category, shelves[shelf_category].size(), slots, obj)
	if problem != "":
		message.emit(problem)
		return
	var value := Rules.coin_value(obj.rare, config.get_value("economy", "coins_common"), config.get_value("economy", "coins_rare"))
	obj.where = Where.SHELF
	obj.slot = shelves[shelf_category].size()
	shelves[shelf_category].append(id)
	held.erase(player_id)
	coins += value
	if obj.rare:
		message.emit("Raro guardado! +%d moedas" % value)
	object_stored.emit(id, obj.slot, from)
	held_changed.emit(player_id)


func restore(player_id: int) -> void:
	var id := held_by(player_id)
	if id == -1 or objects[id].clean:
		return
	objects[id].clean = true
	if objects[id].rare:
		message.emit("Objeto raro encontrado!")
	held_changed.emit(player_id)


func drop(player_id: int, where: Transform3D) -> void:
	var id := held_by(player_id)
	if id == -1:
		return
	objects[id].where = Where.FLOOR
	objects[id].transform = where
	held.erase(player_id)
	object_dropped.emit(id)
	held_changed.emit(player_id)
