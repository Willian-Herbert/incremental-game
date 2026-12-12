extends Node
## Estado central do jogo (autoload "GameState").
##
## Aqui fica tudo que o coop vai precisar sincronizar: objetos, prateleiras,
## o que cada jogador tem na mão e as moedas. Os outros nós só LEEM daqui e
## fazem pedidos (try_pick, try_store, restore, drop) passando o id do jogador.
## Só este script muda o estado, e avisa as mudanças por sinais. No coop, os
## pedidos viram RPCs para o host e os sinais atualizam a tela de cada cliente.

const Rules = preload("res://scripts/rules.gd")

enum Where { PILE, HAND, FLOOR, SHELF, MACHINE, HELPER }

signal object_picked(id: int, from: int)  # from é um Where (PILE ou FLOOR)
signal object_dropped(id: int)
signal object_returned(id: int)
signal object_stored(id: int, slot: int, from: Transform3D)
signal held_changed(player_id: int)
signal message(text: String)
signal purchased(item: String, cost: int)
signal section_completed(category: int, section: int)
signal zone_unlocked(zone: String)
signal section_added(category: int)

var config := ConfigFile.new()
## Um Dictionary por objeto: category, rare, clean, where, transform, slot.
## O índice no array é o id do objeto.
var objects: Array[Dictionary] = []
## Uma lista de ids por categoria; a posição na lista é a vaga.
var shelves: Array = [[], [], [], [], []]
## id do jogador -> pilha de ids na mão (o topo é o último; sem entrada = mão vazia).
var held := {}
var coins := 0
var pile_count := 0
## Seções compradas por categoria (cada uma tem columns x rows vagas).
var sections: Array = [1, 1, 1, 1, 1]
## id do item -> quantas vezes foi comprado. Global à oficina, como as moedas.
var purchases := {}
## Zonas abertas; as outras ficam atrás de cercas até serem compradas.
var zones_unlocked: Array = ["oficina"]
var play_time := 0.0
var timings_path := "user://timings.csv"
## Ids da pilha do mais alto para o mais baixo, montado na primeira retirada.
## Nada volta para a pilha, então um ponteiro que só avança basta: ele pula
## os que o jogador pegou à mão no meio do caminho.
var _pile_order: Array[int] = []
var _pile_sorted := false
var _pile_next := 0


func _process(delta: float) -> void:
	play_time += delta


func _ready() -> void:  # autoloads ficam prontos antes da cena principal
	var err := config.load("res://config/game.cfg")
	if err != OK:
		push_error("Não consegui ler config/game.cfg (erro %d)" % err)
		return
	coins = config.get_value("economy", "start_coins", 0) as int
	generate_pile()


## Volta tudo ao início de um jogo novo. A configuração fica.
func reset() -> void:
	_append_timing("# new run")
	shelves = [[], [], [], [], []]
	held = {}
	coins = config.get_value("economy", "start_coins", 0) as int
	sections = [1, 1, 1, 1, 1]
	purchases = {}
	zones_unlocked = ["oficina"]
	play_time = 0.0
	_pile_order.clear()
	_pile_next = 0
	generate_pile()


## Gera os objetos sujos num monte em volta de [pile] center.
func generate_pile() -> void:
	var count: int = config.get_value("pile", "count")
	var chance: float = config.get_value("pile", "rare_chance")
	var radius: float = config.get_value("pile", "radius")
	var height: float = config.get_value("pile", "height")
	var center: Vector3 = config.get_value("pile", "center")
	var rng := RandomNumberGenerator.new()
	rng.seed = config.get_value("pile", "seed")
	objects.clear()
	_pile_sorted = false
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
			transform = Transform3D(Basis.from_euler(rot), center + Vector3(cos(angle) * distance, y, sin(angle) * distance)),
			slot = -1,
		})
	pile_count = count


## Tira o objeto mais alto que ainda está na pilha, como se alguém o tivesse pegado.
## Devolve o id para a máquina (o objeto passa a ser Where.MACHINE), ou -1 se a pilha acabou.
func take_from_pile() -> int:
	if not _pile_sorted:
		_pile_order.clear()
		for id in objects.size():
			if objects[id].where == Where.PILE:
				_pile_order.append(id)
		_pile_order.sort_custom(func(a: int, b: int) -> bool: return objects[a].transform.origin.y > objects[b].transform.origin.y)
		_pile_next = 0
		_pile_sorted = true
	while _pile_next < _pile_order.size():
		var id := _pile_order[_pile_next]
		_pile_next += 1
		if objects[id].where != Where.PILE:
			continue
		objects[id].where = Where.MACHINE
		pile_count -= 1
		object_picked.emit(id, Where.PILE)
		return id
	return -1


func held_items(player_id: int) -> Array:
	return held.get(player_id, [])


func upgrade_level(item: String) -> int:
	return purchases.get(item, 0)


func carry_capacity() -> int:
	return Rules.carry_capacity(config.get_value("upgrades", "carry_capacity"), upgrade_level("carry"))


func price(item: String) -> int:
	var spec: Array = config.get_value("costs", item)
	return Rules.cost(spec[0], spec[1], upgrade_level(item))


func shelf_capacity(category: int) -> int:
	var per_section: int = config.get_value("shelf", "columns") * config.get_value("shelf", "rows")
	return sections[category] * per_section


## Devolve o valor pago, ou -1 (com aviso) se não pôde comprar.
## n_override: nível usado no preço, para itens cujo preço sobe por categoria e não globalmente.
func spend(item: String, n_override := -1) -> int:
	var spec: Array = config.get_value("costs", item)
	if not Rules.can_buy(upgrade_level(item), spec[2]):
		message.emit("Nível máximo.")
		return -1
	var cost := price(item) if n_override < 0 else Rules.cost(spec[0], spec[1], n_override)
	if coins < cost:
		message.emit("Moedas insuficientes.")
		return -1
	coins -= cost
	purchases[item] = upgrade_level(item) + 1
	_log_timing(item, cost)
	purchased.emit(item, cost)
	return cost


## Desfaz um spend() quando a compra não pôde ser concluída (ex.: sem lugar para o objeto).
func refund(item: String, paid: int) -> void:
	purchases[item] = upgrade_level(item) - 1
	coins += paid
	_log_timing(item, -paid)


func price_section(category: int) -> int:
	var spec: Array = config.get_value("costs", "section")
	return Rules.cost(spec[0], spec[1], sections[category] - 1)


## "section" em purchases conta o total comprado; o preço vem de sections[category].
func try_buy_section(_player_id: int, category: int) -> bool:
	var allowed := Rules.sections_allowed(zones_unlocked.has("deposito"), config.get_value("shelf", "max_sections"), config.get_value("shelf", "sections_without_deposito"))
	if sections[category] >= allowed:
		message.emit("Abra o Depósito para ampliar." if not zones_unlocked.has("deposito") else "Corredor no tamanho máximo.")
		return false
	if spend("section", sections[category] - 1) < 0:
		return false
	sections[category] += 1
	section_added.emit(category)
	return true


func try_buy(_player_id: int, item: String) -> bool:
	return spend(item) >= 0


func zone_rect(zone: String) -> Rect2:
	return config.get_value("zones", zone)


## Só dá para comprar uma zona que encosta numa zona já aberta.
func try_buy_zone(_player_id: int, zone: String) -> bool:
	if not config.has_section_key("zones", zone) or zones_unlocked.has(zone):
		return false
	if not zones_unlocked.any(func(open): return Rules.rects_touch(zone_rect(open), zone_rect(zone))):
		message.emit("Abra uma zona vizinha primeiro.")
		return false
	if spend("zone_" + zone) < 0:
		return false
	zones_unlocked.append(zone)
	zone_unlocked.emit(zone)
	return true


## Uma linha por compra: segundos de jogo, item, custo. Custo negativo é reembolso
## (máquina ou auxiliar removido); "# new run" separa um jogo novo do anterior.
func _log_timing(item: String, cost: int) -> void:
	_append_timing("%d,%s,%d" % [int(play_time), item, cost])


func _append_timing(line: String) -> void:
	var file := FileAccess.open(timings_path, FileAccess.READ_WRITE if FileAccess.file_exists(timings_path) else FileAccess.WRITE)
	if file == null:
		push_warning("Não consegui gravar %s" % timings_path)
		return
	file.seek_end()
	file.store_line(line)


func try_pick(player_id: int, id: int) -> void:
	var stack := held_items(player_id)
	if stack.size() >= carry_capacity():
		return
	var obj := objects[id]
	var from: int = obj.where
	if from != Where.PILE and from != Where.FLOOR:
		return  # outro jogador pegou antes
	if from == Where.PILE:
		pile_count -= 1
	obj.where = Where.HAND
	stack.append(id)
	held[player_id] = stack
	object_picked.emit(id, from)
	held_changed.emit(player_id)


## from: de onde a animação de encaixe começa (a mão de quem guardou).
## Guarda os objetos da mão que entram nesta prateleira; o resto continua na mão.
func try_store(player_id: int, shelf_category: int, from: Transform3D) -> void:
	var first_problem := ""
	var stored := false
	for id in held_items(player_id).duplicate():
		if objects[id].category != shelf_category:
			if objects[id].clean:
				return_to_pile(player_id, id)
				message.emit("Prateleira errada: o objeto voltou para a pilha.")
				stored = true
			elif first_problem == "":
				first_problem = Rules.store_problem(shelf_category, 0, 1, objects[id])
			continue
		var problem := store_object(id, from)
		if problem == "":
			stored = true
		elif first_problem == "":
			first_problem = problem
	if not stored and first_problem != "":
		message.emit(first_problem)


## Guarda no corredor da categoria do objeto. Devolve "" ou o aviso.
func store_object(id: int, from: Transform3D) -> String:
	var obj := objects[id]
	var cat: int = obj.category
	var problem := Rules.store_problem(cat, shelves[cat].size(), shelf_capacity(cat), obj)
	if problem != "":
		return problem
	var value := Rules.coin_value(obj.rare, config.get_value("economy", "coins_common"), config.get_value("economy", "coins_rare"))
	obj.where = Where.SHELF
	obj.slot = shelves[cat].size()
	shelves[cat].append(id)
	coins += value
	var per_section: int = config.get_value("shelf", "columns") * config.get_value("shelf", "rows")
	var slot: int = obj.slot
	var completed := Rules.completes_section(slot, per_section)
	if completed:
		coins += config.get_value("economy", "section_bonus") as int
	if obj.rare:
		message.emit("Raro guardado! +%d moedas" % value)
	for player_id in held.keys():
		if held[player_id].has(id):
			held[player_id].erase(id)
			held_changed.emit(player_id)
	object_stored.emit(id, obj.slot, from)
	if completed:
		section_completed.emit(cat, slot / per_section)
	return ""


## Objeto no lugar errado: perde a limpeza e volta para onde estava na pilha, sem moedas.
func return_to_pile(player_id: int, id: int) -> void:
	held[player_id].erase(id)
	objects[id].where = Where.PILE
	objects[id].clean = false
	pile_count += 1
	_pile_sorted = false
	object_returned.emit(id)
	held_changed.emit(player_id)


## Limpa o primeiro objeto sujo da mão.
func restore(player_id: int) -> void:
	for id in held_items(player_id):
		if not objects[id].clean:
			objects[id].clean = true
			if objects[id].rare:
				message.emit("Objeto raro encontrado!")
			held_changed.emit(player_id)
			return


## Solta o objeto do topo da mão.
func drop(player_id: int, where: Transform3D) -> void:
	var stack := held_items(player_id)
	if stack.is_empty():
		return
	place_on_floor(stack.pop_back(), where)
	held_changed.emit(player_id)


func place_on_floor(id: int, where: Transform3D) -> void:
	objects[id].where = Where.FLOOR
	objects[id].transform = where
	object_dropped.emit(id)
