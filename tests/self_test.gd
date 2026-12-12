extends SceneTree
## Autoteste da lógica que não depende de tela. Rode na pasta do projeto:
##   godot --headless --path . --script tests/self_test.gd
## Sai com código 0 se tudo passar, 1 se algo falhar.

const Rules = preload("res://scripts/rules.gd")
const GameStateScript = preload("res://scripts/game_state.gd")
const FactoryScript = preload("res://scripts/factory.gd")
const SaveGameScript = preload("res://scripts/save_game.gd")

var failures := 0


func check(ok: bool, what: String) -> void:
	if ok:
		print("  ok    ", what)
	else:
		failures += 1
		printerr("  FALHA ", what)


func _init() -> void:
	test_shelf_rules()
	test_coins()
	test_rare_roll()
	test_game_state()
	test_economy_rules()
	test_purchases_and_stack()
	test_section_bonus()
	test_zones()
	test_sections()
	test_take_from_pile()
	test_factory()
	test_factory_backpressure()
	test_helpers()
	test_reserved_cells()
	test_timings_log()
	test_reset()
	test_save()
	test_save_all_places()
	test_save_file()
	test_save_rejects()
	test_save_async()
	print("%d falha(s)" % failures)
	quit(1 if failures > 0 else 0)


func test_shelf_rules() -> void:
	print("Regras da prateleira")
	var dirty_cube := {category = 0, rare = false, clean = false}
	var clean_cube := {category = 0, rare = false, clean = true}
	check(Rules.store_problem(0, 0, 100, dirty_cube) != "", "recusa objeto sujo")
	check(Rules.store_problem(1, 0, 100, clean_cube) != "", "recusa categoria errada")
	check(Rules.store_problem(0, 0, 100, clean_cube) == "", "aceita limpo da categoria certa")
	check(Rules.store_problem(0, 99, 100, clean_cube) == "", "aceita na última vaga")
	check(Rules.store_problem(0, 100, 100, clean_cube) != "", "recusa prateleira cheia")


func test_coins() -> void:
	print("Moedas")
	check(Rules.coin_value(false, 1, 50) == 1, "comum vale 1")
	check(Rules.coin_value(true, 1, 50) == 50, "raro vale 50")


func test_rare_roll() -> void:
	print("Sorteio de raros")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var rares := 0
	for i in 200000:
		if Rules.roll_rare(rng, 0.005):
			rares += 1
	check(rares > 800 and rares < 1200, "~1 em 200 (deu %d em 200000, esperado ~1000)" % rares)
	var never := true
	var always := true
	for i in 1000:
		never = never and not Rules.roll_rare(rng, 0.0)
		always = always and Rules.roll_rare(rng, 1.0)
	check(never, "chance 0 nunca sorteia")
	check(always, "chance 1 sempre sorteia")
	var a := RandomNumberGenerator.new()
	var b := RandomNumberGenerator.new()
	a.seed = 42
	b.seed = 42
	var same := true
	for i in 1000:
		same = same and Rules.roll_rare(a, 0.3) == Rules.roll_rare(b, 0.3)
	check(same, "mesma semente, mesmo sorteio")
	check(Rules.color_of({category = 0, rare = true, clean = false}) == Rules.DIRTY_COLOR, "raro sujo fica cinza")
	check(Rules.color_of({category = 0, rare = true, clean = true}) == Rules.RARE_COLOR, "raro limpo fica dourado")


func test_economy_rules() -> void:
	print("Economia")
	check(Rules.cost(10, 1.6, 0) == 10, "custo nível 0 = base")
	check(Rules.cost(10, 1.6, 2) == 26, "custo nível 2 = 10 × 1,6² arredondado")
	check(Rules.cost(5, 1.0, 7) == 5, "esteira tem preço fixo")
	check(Rules.can_buy(2, 3) and not Rules.can_buy(3, 3), "respeita nível máximo")
	check(Rules.can_buy(99, 0), "0 = sem limite")
	check(Rules.carry_capacity([1, 3, 5, 10], 0) == 1 and Rules.carry_capacity([1, 3, 5, 10], 3) == 10, "capacidade da mão por nível")
	check(Rules.ITEM_NAMES.size() == 14, "todo item tem nome")
	check(Rules.shop_label("carry", 2, 3, 40, true) == "Carregar mais — nível 2 — 40 moedas", "linha de upgrade mostra nível e preço")
	check(Rules.shop_label("carry", 3, 3, 40, true) == "Carregar mais — nível 3 — Nível máximo", "linha de upgrade no máximo")
	check(Rules.shop_label("washer", 0, 0, 25, false) == "Lavadora — 25 moedas", "linha de máquina só mostra preço")


func test_game_state() -> void:
	print("Estado central: pegar, limpar, guardar")
	var gs = GameStateScript.new()
	var messages := []
	gs.message.connect(func(text): messages.append(text))
	gs._ready()
	gs.coins = 0
	var count: int = gs.config.get_value("pile", "count")
	check(gs.objects.size() == count and gs.pile_count == count, "gera %d objetos na pilha" % count)

	var id := 0
	var cat: int = gs.objects[id].category
	gs.try_pick(1, id)
	check(gs.held_items(1) == [id] and gs.pile_count == count - 1, "pegar tira da pilha e põe na mão")
	gs.try_pick(1, 1)
	check(gs.held_items(1) == [id], "mão ocupada não pega outro")

	gs.try_store(1, cat, Transform3D())
	check(gs.held_items(1) == [id] and gs.coins == 0 and messages.size() == 1, "sujo não entra na prateleira e avisa")
	gs.restore(1)
	check(gs.objects[id].clean, "bancada restaura")
	var before_pile: int = gs.pile_count
	gs.try_store(1, (cat + 1) % 5, Transform3D())
	check(gs.held_items(1).is_empty() and gs.pile_count == before_pile + 1 and gs.objects[id].where == gs.Where.PILE and not gs.objects[id].clean and gs.coins == 0 and messages.size() >= 2, "categoria errada volta suja para a pilha e avisa")
	gs.try_pick(1, id)
	gs.restore(1)
	gs.try_store(1, cat, Transform3D())
	var expected := Rules.coin_value(gs.objects[id].rare, gs.config.get_value("economy", "coins_common"), gs.config.get_value("economy", "coins_rare"))
	check(gs.held_items(1).is_empty() and gs.shelves[cat] == [id] and gs.coins == expected, "guarda na vaga 0 e paga %d" % expected)

	gs.try_pick(1, 1)
	gs.drop(1, Transform3D())
	check(gs.held_items(1).is_empty() and gs.objects[1].where == gs.Where.FLOOR, "soltar põe no chão")
	gs.try_pick(2, 1)
	check(gs.held_items(2) == [1] and gs.pile_count == count - 2, "outro jogador pega do chão sem mexer na pilha")
	gs.free()


func test_purchases_and_stack() -> void:
	print("Compras e mão em pilha")
	var gs = GameStateScript.new()
	gs.timings_path = "user://test_timings.csv"
	gs._ready()
	gs.coins = 0
	gs.coins = 5
	check(not gs.try_buy(1, "carry") and gs.coins == 5 and gs.upgrade_level("carry") == 0, "sem moedas: recusa e não cobra")
	gs.coins = 1000
	check(gs.try_buy(1, "carry") and gs.coins == 990 and gs.carry_capacity() == 3, "compra nível 1: paga 10, mão de 3")
	gs.try_buy(1, "carry")
	gs.try_buy(1, "carry")
	var coins_before: int = gs.coins
	check(not gs.try_buy(1, "carry") and gs.coins == coins_before, "nível máximo: recusa e não cobra")
	# nível 3 = mão de 10
	for id in 11:
		gs.try_pick(1, id)
	check(gs.held_items(1).size() == 10 and gs.held_items(1).back() == 9, "mão empilha até 10 e recusa o 11º")
	for id in 10:
		gs.objects[id].clean = true
	var cat: int = gs.objects[0].category
	var same := range(10).filter(func(i): return gs.objects[i].category == cat)
	gs.try_store(1, cat, Transform3D())
	check(gs.held_items(1).is_empty() and gs.pile_count == 5000 - same.size(), "guarda os da categoria; os outros voltam para a pilha")
	# corredor cheio
	var full_cat: int = gs.objects[same[0]].category
	gs.try_pick(1, 10)
	gs.objects[10].clean = true
	full_cat = gs.objects[10].category
	gs.shelves[full_cat].resize(gs.shelf_capacity(full_cat))
	var before: int = gs.coins
	check(gs.store_object(10, Transform3D()) != "" and gs.coins == before, "corredor cheio: recusa e não paga")
	var paid: int = gs.spend("washer")
	var level_before: int = gs.purchases.get("washer", 0)
	gs.refund("washer", paid)
	check(gs.purchases.get("washer", 0) == level_before - 1 and gs.coins == before, "refund devolve moedas e a compra")
	check(FileAccess.file_exists(gs.timings_path), "compra grava o tempo")
	if FileAccess.file_exists(gs.timings_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(gs.timings_path))
	gs.free()


func test_section_bonus() -> void:
	print("Bônus de seção completa")
	var gs = GameStateScript.new()
	gs.timings_path = "user://test_timings.csv"
	gs._ready()
	gs.coins = 0
	var per_section: int = gs.config.get_value("shelf", "columns") * gs.config.get_value("shelf", "rows")
	var cat: int = gs.objects[0].category
	gs.shelves[cat].resize(per_section - 1)
	gs.coins = 0
	var completed := []
	gs.section_completed.connect(func(c, s): completed.append([c, s]))
	gs.try_pick(1, 0)
	gs.objects[0].clean = true
	var expected_coins: int = Rules.coin_value(gs.objects[0].rare, 1, 50) + 50
	check(gs.store_object(0, Transform3D()) == "" and gs.coins == expected_coins, "última vaga da seção paga o bônus de 50")
	check(completed == [[cat, 0]], "emite section_completed(cat, 0)")
	gs.free()


func test_zones() -> void:
	print("Zonas compráveis")
	var gs = GameStateScript.new()
	gs.timings_path = "user://test_timings.csv"
	gs._ready()
	gs.coins = 0
	gs.coins = 99
	check(not gs.try_buy_zone(1, "deposito") and gs.zones_unlocked == ["oficina"], "zona sem moedas: recusa")
	gs.coins = 100
	var unlocked := []
	gs.zone_unlocked.connect(func(z): unlocked.append(z))
	check(gs.try_buy_zone(1, "deposito") and gs.coins == 0 and gs.zones_unlocked.has("deposito"), "compra o Depósito por 100")
	check(unlocked == ["deposito"], "emite zone_unlocked")
	gs.coins = 1000
	check(not gs.try_buy_zone(1, "deposito") and gs.coins == 1000, "não compra a mesma zona duas vezes")
	check(gs.zone_rect("linha") == Rect2(-4, -20, 24, 22), "retângulo da zona vem do config")
	check(gs.objects[0].transform.origin.distance_to(Vector3(8, gs.objects[0].transform.origin.y, 11)) <= 6.01, "pilha gerada em volta do centro do config")
	check(not gs.try_buy_zone(1, "inexistente") and gs.coins == 1000, "zona desconhecida: recusa")
	gs.zones_unlocked = []
	check(not gs.try_buy_zone(1, "linha") and gs.coins == 1000, "zona sem vizinha aberta: recusa e não cobra")
	check(Rules.rects_touch(Rect2(0, 0, 4, 4), Rect2(4, 1, 4, 4)), "retângulos que dividem um lado se tocam")
	check(not Rules.rects_touch(Rect2(0, 0, 4, 4), Rect2(5, 0, 4, 4)), "retângulos afastados não se tocam")
	check(not Rules.rects_touch(Rect2(0, 0, 4, 4), Rect2(4, 4, 4, 4)), "só o canto em comum não conta")
	if FileAccess.file_exists(gs.timings_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(gs.timings_path))
	gs.free()


func test_sections() -> void:
	print("Seções de prateleira")
	var gs = GameStateScript.new()
	gs.timings_path = "user://test_timings.csv"
	gs._ready()
	gs.coins = 0
	check(Rules.sections_allowed(false, 6, 1) == 1 and Rules.sections_allowed(true, 6, 1) == 6, "seções permitidas dependem do Depósito")
	check(Rules.completes_section(199, 200) and not Rules.completes_section(200, 200), "vaga 199 fecha a seção 0")
	check(Rules.corridor_origin(2) == Vector3(-12, 0, 8) and Rules.corridor_entry(2) == Vector3(-10.8, 0, 9), "origem e entrada do corredor")
	gs.coins = 1000
	check(not gs.try_buy_section(1, 2) and gs.sections[2] == 1, "sem Depósito: não compra seção")
	gs.zones_unlocked.append("deposito")
	var added := []
	gs.section_added.connect(func(c): added.append(c))
	check(gs.try_buy_section(1, 2) and gs.sections[2] == 2 and gs.coins == 960 and gs.shelf_capacity(2) == 400, "2ª seção custa 40 e soma 200 vagas")
	check(added == [2], "emite section_added(2)")
	check(gs.price_section(2) == 60 and gs.price_section(0) == 40, "preço da seção é por categoria")
	for i in 4:
		gs.try_buy_section(1, 2)
	check(not gs.try_buy_section(1, 2) and gs.sections[2] == 6, "máximo de 6 seções")
	if FileAccess.file_exists(gs.timings_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(gs.timings_path))
	gs.free()


func _factory_for(gs) -> Node:
	gs.timings_path = "user://test_timings.csv"
	gs._ready()
	gs.coins = 0
	gs.coins = 100000
	gs.zones_unlocked = ["oficina", "deposito", "linha"]
	var f = FactoryScript.new()
	f.state = gs
	f._ready()
	return f


func _cleanup_factory(gs, f) -> void:
	if FileAccess.file_exists(gs.timings_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(gs.timings_path))
	f.free()
	gs.free()


func test_take_from_pile() -> void:
	print("Retirar da pilha")
	var gs = GameStateScript.new()
	gs._ready()
	gs.coins = 0
	var count: int = gs.pile_count
	var top := -1
	for id in gs.objects.size():
		if top < 0 or gs.objects[id].transform.origin.y > gs.objects[top].transform.origin.y:
			top = id
	var got: int = gs.take_from_pile()
	check(got == top and gs.objects[got].where == gs.Where.MACHINE and gs.pile_count == count - 1, "tira o mais alto e baixa o contador")
	var second: int = gs.take_from_pile()
	var third_expected := -1
	for id in gs.objects.size():
		if gs.objects[id].where == gs.Where.PILE and (third_expected < 0 or gs.objects[id].transform.origin.y > gs.objects[third_expected].transform.origin.y):
			third_expected = id
	gs.try_pick(1, third_expected)
	var third: int = gs.take_from_pile()
	check(third != third_expected and gs.objects[third].where == gs.Where.MACHINE and third != second, "pula o que o jogador pegou à mão")
	check(gs.pile_count == count - 4, "contador acompanha mão e máquina")
	gs.free()


func test_factory() -> void:
	print("Fábrica: máquinas e simulação")
	var gs = GameStateScript.new()
	var f = _factory_for(gs)
	check(Rules.sorter_output(0, 3, 3) == 1 and Rules.sorter_output(0, 3, 2) == 0, "classificador: filtro sai pela direita")
	check(Rules.cell_of(Vector3(2.4, 0, -0.2), 1.0) == Vector2i(2, -1), "célula de uma posição")
	var yaw_ok := true
	for d in 4:
		var pointed := Basis(Vector3.UP, Rules.dir_yaw(d)) * Vector3.FORWARD
		yaw_ok = yaw_ok and Vector2(pointed.x, pointed.z).is_equal_approx(Vector2(Rules.DIRS[d]))
	check(yaw_ok, "dir_yaw gira a seta para a direção da máquina")
	check(f.can_place("arm", Vector2i(-10, -10)) != "", "braço longe da pilha: recusa")
	check(f.can_place("conveyor", Vector2i(-10, 0)) != "", "célula de corredor reservada: recusa")
	var coins_start: int = gs.coins
	check(not f.try_place_machine(1, "conveyor", Vector2i(8, 11), 0) and gs.coins == coins_start, "dentro da pilha: recusa e não cobra")
	var a := Vector2i(1, 11)
	check(f.try_place_machine(1, "arm", a, 3), "coloca o braço virado para −X")
	check(not f.try_place_machine(1, "bin", a, 0), "célula ocupada: recusa")
	f.try_place_machine(1, "conveyor", a + Vector2i(-1, 0), 3)
	f.try_place_machine(1, "washer", a + Vector2i(-2, 0), 3)
	f.try_place_machine(1, "conveyor", a + Vector2i(-3, 0), 3)
	f.try_place_machine(1, "bin", a + Vector2i(-4, 0), 3)
	var pile_before: int = gs.pile_count
	for i in 600:
		f.step(1.0 / 60)
	var bin: Dictionary = f.machines[a + Vector2i(-4, 0)]
	check(bin.items.size() >= 1, "objeto chegou na caixa")
	check(bin.items.all(func(it): return gs.objects[it.id].clean), "lavadora limpou")
	check(gs.pile_count < pile_before, "braço tira da pilha")
	var held_total := 0
	for c in f.machines:
		held_total += f.machines[c].items.size()
	check(held_total == pile_before - gs.pile_count, "nenhum objeto some na linha")
	var washer_paid: int = f.machines[a + Vector2i(-2, 0)].paid
	var coins_before: int = gs.coins
	var in_washer: Array = f.machines[a + Vector2i(-2, 0)].items.map(func(it): return it.id)
	check(f.try_remove_machine(1, a + Vector2i(-2, 0)) and gs.coins == coins_before + washer_paid, "remover devolve o valor pago")
	check(in_washer.all(func(id): return gs.objects[id].where == gs.Where.FLOOR), "objetos da máquina removida vão para o chão")
	check(gs.upgrade_level("washer") == 0, "remover baixa a contagem de preço")

	var sorter_cell := Vector2i(4, 18)
	f.try_place_machine(1, "sorter", sorter_cell, 0)
	f.try_place_machine(1, "bin", sorter_cell + Vector2i(0, -1), 0)
	f.try_place_machine(1, "bin", sorter_cell + Vector2i(1, 0), 0)
	var sorted_ids: Array = []
	for i in 4:
		sorted_ids.append(gs.take_from_pile())
	f.machines[sorter_cell].filter = gs.objects[sorted_ids[0]].category
	check(f.try_insert_from_player(1, sorter_cell) == false, "jogador não insere no classificador")
	for id in sorted_ids:
		f.machines[sorter_cell].items.clear()
		f.machines[sorter_cell].items.append({id = id, t = 0.0})
		for i in 120:
			f.step(1.0 / 60)
	var straight: Dictionary = f.machines[sorter_cell + Vector2i(0, -1)]
	var side: Dictionary = f.machines[sorter_cell + Vector2i(1, 0)]
	check(straight.items.size() + side.items.size() == 4, "classificador entrega tudo")
	check(side.items.all(func(it): return gs.objects[it.id].category == f.machines[sorter_cell].filter) and straight.items.all(func(it): return gs.objects[it.id].category != f.machines[sorter_cell].filter), "classificador separa pelo filtro")
	f.cycle_filter(1, sorter_cell)
	check(f.machines[sorter_cell].filter == (gs.objects[sorted_ids[0]].category + 1) % 5, "E troca o filtro em ciclo")

	var wcell := Vector2i(3, 5)
	f.try_place_machine(1, "washer", wcell, 0)
	var picked: int = gs.objects.find_custom(func(o): return o.where == gs.Where.PILE)
	gs.try_pick(1, picked)
	check(f.try_insert_from_player(1, wcell) and gs.held_items(1).is_empty() and gs.objects[picked].where == gs.Where.MACHINE and f.machines[wcell].items.size() == 1, "jogador põe o objeto da mão na lavadora")
	_cleanup_factory(gs, f)


func test_factory_backpressure() -> void:
	print("Fábrica: fila acumula sem perder objetos")
	var gs = GameStateScript.new()
	var f = _factory_for(gs)
	var a := Vector2i(1, 11)
	f.try_place_machine(1, "arm", a, 3)
	f.try_place_machine(1, "conveyor", a + Vector2i(-1, 0), 3)
	f.try_place_machine(1, "bin", a + Vector2i(-2, 0), 3)
	var capacity: int = gs.config.get_value("machines", "bin_capacity")
	var bin: Dictionary = f.machines[a + Vector2i(-2, 0)]
	for i in capacity:
		bin.items.append({id = gs.take_from_pile(), t = 0.0})
	var pile_before: int = gs.pile_count
	for i in 900:
		f.step(1.0 / 60)
	var belt: Dictionary = f.machines[a + Vector2i(-1, 0)]
	check(bin.items.size() == capacity, "caixa cheia não passa da capacidade")
	check(belt.items.size() == 1 and belt.items[0].t == 1.0, "esteira antes da caixa cheia espera em t = 1")
	check(pile_before - gs.pile_count == 1, "braço para de tirar quando a frente não aceita")
	var coin_before: int = gs.coins
	var held_before: int = gs.held_items(1).size()
	check(not f.try_insert_from_player(1, a + Vector2i(-2, 0)) and gs.held_items(1).size() == held_before and gs.coins == coin_before, "mão vazia ou caixa cheia: nada entra")
	_cleanup_factory(gs, f)


func _helper_setup() -> Array:
	var gs = GameStateScript.new()
	var f = _factory_for(gs)
	var bin_cell := Vector2i(0, 12)
	f.try_place_machine(1, "bin", bin_cell, 0)
	var id := 10
	gs.objects[id].clean = true
	gs.objects[id].where = gs.Where.MACHINE
	f.machines[bin_cell].items.append({id = id, t = 0.0})
	return [gs, f, bin_cell, id]


func test_reserved_cells() -> void:
	print("Células reservadas (bancada, terminal, nascimentos)")
	var gs = GameStateScript.new()
	var f = _factory_for(gs)
	var reserved := {"bancada": [Vector2i(-9, 12), Vector2i(-8, 12)], "terminal": [Vector2i(-14, 12), Vector2i(-13, 12)], "jogador": [Vector2i(0, 18), Vector2i(-1, 17)], "auxiliar": [Vector2i(-13, 15), Vector2i(-13, 14)]}
	for name: String in reserved:
		for cell: Vector2i in reserved[name]:
			check(not f.is_cell_free(cell) and f.can_place("conveyor", cell) != "", "%s: %s reservada" % [name, cell])
	check(f.is_cell_free(Vector2i(4, 19)) and f.can_place("conveyor", Vector2i(4, 19)) == "", "célula comum do chão continua livre")
	_cleanup_factory(gs, f)


func test_timings_log() -> void:
	print("Registro de tempos: reembolso e separador de jogo")
	var gs = GameStateScript.new()
	var f = _factory_for(gs)
	f.try_place_machine(1, "conveyor", Vector2i(4, 19), 0)
	f.try_remove_machine(1, Vector2i(4, 19))
	gs.reset()
	var lines := FileAccess.get_file_as_string(gs.timings_path).strip_edges().split("
")
	check(lines.size() == 3 and lines[0].ends_with(",conveyor,5") and lines[1].ends_with(",conveyor,-5") and lines[2] == "# new run", "compra, reembolso negativo e separador de jogo novo")
	_cleanup_factory(gs, f)


func test_helpers() -> void:
	print("Auxiliares")
	check(Rules.nearest_job(Vector3.ZERO, [{pos = Vector3(5, 0, 0)}, {pos = Vector3(1, 0, 0)}]) == 1, "escolhe a caixa mais próxima")
	check(Rules.nearest_job(Vector3.ZERO, []) == -1, "sem candidatos devolve -1")

	var setup := _helper_setup()
	var gs = setup[0]
	var f = setup[1]
	var bin_cell: Vector2i = setup[2]
	var id: int = setup[3]
	check(f.try_buy_helper(1), "compra um auxiliar")
	var h: int = f.helpers.keys()[0]
	check(f.helpers[h].pos == Vector3(-12.5, 0, 15) and f.helper_target(h) == f.helpers[h].pos, "nasce no spawn e parado fica onde está")
	f.step(0.1)
	check(f.helpers[h].phase == "to_bin" and f.machines[bin_cell].items[0].reserved_by == h, "auxiliar reserva o objeto e vai à caixa")
	check(f.helper_target(h) == Rules.cell_center(bin_cell, 1.0), "alvo em to_bin é o centro da caixa")
	f.helper_arrived(h)
	check(f.helpers[h].phase == "to_shelf" and gs.objects[id].where == gs.Where.HELPER and f.machines[bin_cell].items.is_empty(), "pega o objeto")
	check(f.helper_target(h) == Rules.corridor_entry(gs.objects[id].category), "alvo em to_shelf é a entrada do corredor")
	var coins_before: int = gs.coins
	f.helper_arrived(h)
	check(gs.objects[id].where == gs.Where.SHELF and gs.coins > coins_before and f.helpers[h].phase == "idle", "guarda e paga")
	_cleanup_factory(gs, f)

	setup = _helper_setup()
	gs = setup[0]
	f = setup[1]
	bin_cell = setup[2]
	id = setup[3]
	f.try_buy_helper(1)
	h = f.helpers.keys()[0]
	f.step(0.1)
	f.try_remove_machine(1, bin_cell)
	check(f.helpers[h].phase == "idle" and f.helpers[h].item == -1, "caixa removida em to_bin: auxiliar volta a idle")
	check(gs.objects[id].where == gs.Where.FLOOR, "caixa removida: o objeto vai para o chão")
	_cleanup_factory(gs, f)

	setup = _helper_setup()
	gs = setup[0]
	f = setup[1]
	bin_cell = setup[2]
	id = setup[3]
	f.try_buy_helper(1)
	f.try_buy_helper(1)
	f.step(0.1)
	var going: Array = f.helpers.values().filter(func(x): return x.phase == "to_bin")
	check(going.size() == 1 and f.helpers.has(f.machines[bin_cell].items[0].reserved_by), "dois auxiliares, um objeto: só um reserva")
	check(f.helpers.values().filter(func(x): return x.phase == "idle").size() == 1, "o outro continua parado")
	_cleanup_factory(gs, f)

	setup = _helper_setup()
	gs = setup[0]
	f = setup[1]
	bin_cell = setup[2]
	id = setup[3]
	f.try_buy_helper(1)
	h = f.helpers.keys()[0]
	f.step(0.1)
	f.helper_arrived(h)
	var cat: int = gs.objects[id].category
	gs.shelves[cat].resize(gs.shelf_capacity(cat))
	var messages := []
	gs.message.connect(func(t): messages.append(t))
	coins_before = gs.coins
	f.helper_arrived(h)
	check(gs.objects[id].where == gs.Where.FLOOR and gs.coins == coins_before and f.helpers[h].phase == "idle", "corredor cheio em to_shelf: objeto vai ao chão sem pagar")
	check(messages.size() == 1, "corredor cheio em to_shelf: emite aviso")
	check(gs.objects[id].transform.origin.distance_to(Rules.corridor_entry(cat)) < 1.0, "objeto cai perto da entrada")
	_cleanup_factory(gs, f)

	setup = _helper_setup()
	gs = setup[0]
	f = setup[1]
	bin_cell = setup[2]
	id = setup[3]
	f.try_buy_helper(1)
	h = f.helpers.keys()[0]
	f.step(0.1)
	var price_paid: int = f.helpers[h].paid
	coins_before = gs.coins
	check(f.try_remove_helper(1, h) and gs.coins == coins_before + price_paid and f.helpers.is_empty(), "remover auxiliar devolve o valor pago")
	check(not f.machines[bin_cell].items[0].has("reserved_by"), "remover em to_bin solta a reserva")
	check(gs.upgrade_level("helper") == 0, "remover baixa a contagem de preço")
	f.try_buy_helper(1)
	h = f.helpers.keys()[0]
	f.step(0.1)
	f.helper_arrived(h)
	f.try_remove_helper(1, h)
	check(gs.objects[id].where == gs.Where.FLOOR, "remover carregando larga o objeto no chão")
	_cleanup_factory(gs, f)

	setup = _helper_setup()
	gs = setup[0]
	f = setup[1]
	bin_cell = setup[2]
	id = setup[3]
	gs.objects[id].clean = false
	f.try_buy_helper(1)
	messages = []
	gs.message.connect(func(t): messages.append(t))
	f.step(0.1)
	f.step(0.1)
	check(f.helpers.values()[0].phase == "idle" and messages == ["Caixa com objeto sujo."], "objeto sujo na caixa: ignora e avisa uma vez")
	f.step(5.0)
	check(messages.size() == 2, "o aviso volta depois de 5 s")
	_cleanup_factory(gs, f)

	setup = _helper_setup()
	gs = setup[0]
	f = setup[1]
	bin_cell = setup[2]
	id = setup[3]
	var cat2: int = gs.objects[id].category
	var other := -1
	for i in gs.objects.size():
		if i != id and gs.objects[i].category == cat2 and gs.objects[i].where == gs.Where.PILE:
			other = i
			break
	gs.objects[other].clean = true
	gs.objects[other].where = gs.Where.MACHINE
	f.machines[bin_cell].items.append({id = other, t = 0.0})
	gs.shelves[cat2].resize(gs.shelf_capacity(cat2) - 1)
	f.try_buy_helper(1)
	f.try_buy_helper(1)
	f.step(0.1)
	var reserved: Array = f.machines[bin_cell].items.filter(func(it): return it.has("reserved_by"))
	check(f.helpers.values().filter(func(x): return x.phase == "to_bin").size() == 1 and f.helpers.values().filter(func(x): return x.phase == "idle").size() == 1 and reserved.size() == 1, "uma vaga, dois objetos, dois auxiliares: só um reserva")
	_cleanup_factory(gs, f)

	setup = _helper_setup()
	gs = setup[0]
	f = setup[1]
	bin_cell = setup[2]
	id = setup[3]
	f.try_buy_helper(1)
	h = f.helpers.keys()[0]
	f.step(0.1)
	f.helper_gave_up(h)
	check(f.helpers[h].phase == "idle" and f.helpers[h].item == -1 and not f.machines[bin_cell].items[0].has("reserved_by") and gs.objects[id].where == gs.Where.MACHINE, "desistir em to_bin: solta a reserva e o objeto fica na caixa")
	f.step(0.1)
	check(f.helpers[h].phase == "idle", "a caixa evitada não é escolhida de novo logo")
	f.step(31.0)
	f.step(0.1)
	check(f.helpers[h].phase == "to_bin", "depois do tempo a caixa volta a ser candidata")
	f.helper_arrived(h)
	messages = []
	gs.message.connect(func(t): messages.append(t))
	f.helper_gave_up(h)
	check(f.helpers[h].phase == "idle" and gs.objects[id].where == gs.Where.FLOOR and messages.size() == 1 and gs.objects[id].transform.origin.distance_to(Rules.corridor_entry(gs.objects[id].category)) < 1.0, "desistir em to_shelf: objeto no chão perto da entrada, com aviso")
	f.helper_gave_up(h)
	check(messages.size() == 1, "desistir parado não faz nada")
	_cleanup_factory(gs, f)


func _save_game_for(gs, f) -> Node:
	var sg = SaveGameScript.new()
	sg.gs = gs
	sg.factory = f
	sg.save_path = "user://test_save.json"
	return sg


func _where_counts(gs) -> Array:
	var counts := [0, 0, 0, 0, 0, 0]
	for obj in gs.objects:
		counts[obj.where] += 1
	return counts


func _fresh_pair() -> Array:
	var gs2 = GameStateScript.new()
	gs2.timings_path = "user://test_timings.csv"
	gs2._ready()
	gs2.coins = 0
	var f2 = FactoryScript.new()
	f2.state = gs2
	f2._ready()
	return [gs2, f2]


## Estado com objetos em todos os lugares, caixa com reserva e dois auxiliares ocupados.
func _save_scenario(gs, f) -> void:
	var W = gs.Where
	f.try_buy_helper(1)
	f.try_buy_helper(1)
	var bin_cell := Vector2i(0, 12)
	f.try_place_machine(1, "bin", bin_cell, 0)
	f.try_place_machine(1, "washer", Vector2i(1, 12), 1)
	gs.try_buy(1, "carry")
	gs.try_buy_section(1, 0)
	gs.try_pick(1, 0)
	gs.place_on_floor(1, Transform3D(Basis(), Vector3(1, 0.2, 1)))
	gs.objects[2].clean = true
	gs.store_object(2, Transform3D())
	for id in [3, 4]:
		gs.objects[id].where = W.MACHINE
		f.machines[bin_cell].items.append({id = id, t = 0.0})
	f.machines[bin_cell].items[0].reserved_by = 1
	gs.objects[5].where = W.MACHINE
	f.machines[Vector2i(1, 12)].items.append({id = 5, t = 1.5})
	gs.objects[6].where = W.HELPER
	f.helpers[1].phase = "to_bin"
	f.helpers[1].bin = bin_cell
	f.helpers[1].item = 3
	f.helpers[1].pos = Vector3(3, 0, 13)
	f.helpers[1].skipped = {bin_cell: 12.0}
	f.helpers[2].phase = "to_shelf"
	f.helpers[2].item = 6
	f.helpers[2].pos = Vector3(-2, 0, 14)
	gs.pile_count = _where_counts(gs)[W.PILE]
	gs.play_time = 77.5


func test_reset() -> void:
	print("Reiniciar o estado")
	var gs = GameStateScript.new()
	var f = _factory_for(gs)
	_save_scenario(gs, f)
	gs.take_from_pile()
	gs.try_buy_zone(1, "deposito")
	gs.reset()
	f.reset()
	var fresh = GameStateScript.new()
	fresh.timings_path = "user://test_timings.csv"
	fresh._ready()
	var fresh_f = FactoryScript.new()
	fresh_f.state = fresh
	fresh_f._ready()
	check(gs.coins == fresh.coins and gs.purchases == fresh.purchases and gs.sections == fresh.sections and gs.zones_unlocked == fresh.zones_unlocked, "economia volta ao início")
	check(gs.objects == fresh.objects and gs.pile_count == fresh.pile_count and gs.shelves == fresh.shelves and gs.held == fresh.held, "objetos, prateleiras e mãos iguais a um jogo novo")
	check(gs.play_time == fresh.play_time and gs._pile_sorted == fresh._pile_sorted and gs._pile_next == fresh._pile_next and gs._pile_order.is_empty(), "tempo e cache da pilha zerados")
	check(f.machines == fresh_f.machines and f.helpers == fresh_f.helpers and f.next_helper_id == fresh_f.next_helper_id, "fábrica volta ao início")
	var id: int = gs.take_from_pile()
	check(id == fresh.take_from_pile() and gs.pile_count == fresh.pile_count, "retirar da pilha depois do reset igual a um jogo novo")
	fresh_f.free()
	fresh.free()
	_cleanup_factory(gs, f)


func test_save() -> void:
	print("Salvar e carregar (dados)")
	var gs = GameStateScript.new()
	var f = _factory_for(gs)
	_save_scenario(gs, f)
	var sg = _save_game_for(gs, f)
	var data: Dictionary = sg.to_dict(gs, f)
	var text := JSON.stringify(JSON.from_native(data))
	var pair := _fresh_pair()
	var gs2 = pair[0]
	var f2 = pair[1]
	check(sg.apply(gs2, f2, JSON.to_native(JSON.parse_string(text))), "carrega o que salvou")
	check(gs2.coins == gs.coins and gs2.purchases == gs.purchases and gs2.sections == gs.sections and gs2.zones_unlocked == gs.zones_unlocked, "economia igual")
	check(gs2.objects.size() == gs.objects.size() and gs2.objects[5].transform.is_equal_approx(gs.objects[5].transform), "objetos iguais")
	check(f2.machines.keys() == f.machines.keys(), "máquinas iguais (chaves Vector2i preservadas)")
	check(gs2.shelves == gs.shelves and gs2.play_time == gs.play_time and f2.next_helper_id == f.next_helper_id, "prateleiras, tempo e próximo id de auxiliar iguais")
	var before: Dictionary = sg.to_dict(gs2, f2)
	check(not sg.apply(gs2, f2, {"version": 999}), "versão diferente: recusa")
	check(not sg.apply(gs2, f2, {}), "save vazio: recusa")
	var broken: Dictionary = data.duplicate()
	broken.erase("machines")
	check(not sg.apply(gs2, f2, broken), "falta uma chave: recusa")
	var bad_objects: Dictionary = JSON.to_native(JSON.parse_string(text))
	bad_objects.objects[0].erase("where")
	check(not sg.apply(gs2, f2, bad_objects), "objeto incompleto: recusa")
	check(sg.to_dict(gs2, f2) == before, "recusar não muda nada")
	sg.free()
	f2.free()
	gs2.free()
	_cleanup_factory(gs, f)


func test_save_all_places() -> void:
	print("Salvar com objetos em todos os lugares")
	var gs = GameStateScript.new()
	var f = _factory_for(gs)
	_save_scenario(gs, f)
	var W = gs.Where
	var counts_before := _where_counts(gs)
	var sg = _save_game_for(gs, f)
	var text := JSON.stringify(JSON.from_native(sg.to_dict(gs, f)))
	var pair := _fresh_pair()
	var gs2 = pair[0]
	var f2 = pair[1]
	check(sg.apply(gs2, f2, JSON.to_native(JSON.parse_string(text))), "carrega")
	var counts := _where_counts(gs2)
	check(counts[W.PILE] == counts_before[W.PILE] and counts[W.SHELF] == counts_before[W.SHELF] and counts[W.MACHINE] == counts_before[W.MACHINE], "pilha, prateleira e máquinas mantêm a contagem")
	check(counts[W.HAND] == 0 and counts[W.HELPER] == 0 and counts[W.FLOOR] == counts_before[W.FLOOR] + counts_before[W.HAND] + counts_before[W.HELPER], "mão e auxiliares voltam ao chão")
	check(gs2.objects.size() == gs.objects.size() and gs2.pile_count == counts[W.PILE], "nenhum objeto perdido; pile_count confere")
	var seen := {}
	var duplicated := false
	for cell in f2.machines:
		for item in f2.machines[cell].items:
			duplicated = duplicated or seen.has(item.id) or gs2.objects[item.id].where != W.MACHINE
			seen[item.id] = true
	for list in gs2.shelves:
		for id in list:
			duplicated = duplicated or seen.has(id) or gs2.objects[id].where != W.SHELF
			seen[id] = true
	check(not duplicated and seen.size() == counts[W.MACHINE] + counts[W.SHELF], "cada objeto em exatamente um lugar")
	check(gs2.held.is_empty() or gs2.held_items(1).is_empty(), "mão vazia")
	var near: bool = Vector2(gs2.objects[6].transform.origin.x, gs2.objects[6].transform.origin.z).distance_to(Vector2(-2, 14)) < 1.5
	check(gs2.objects[0].where == W.FLOOR and gs2.objects[6].where == W.FLOOR and near, "o que o auxiliar levava cai perto dele")
	var reserved := false
	for cell in f2.machines:
		for item in f2.machines[cell].items:
			reserved = reserved or item.has("reserved_by")
	var idle := true
	for helper in f2.helpers.values():
		idle = idle and helper.phase == "idle" and helper.item == -1 and helper.skipped.is_empty()
	check(not reserved and idle and f2.helpers.size() == 2, "reservas limpas e auxiliares parados")
	check(gs2.coins == gs.coins and gs2.purchases == gs.purchases and gs2.sections == gs.sections and gs2.zones_unlocked == gs.zones_unlocked, "moedas, compras, seções e zonas iguais")
	f2.try_remove_machine(1, Vector2i(0, 12))
	f2.step(0.1)
	var next_id: int = gs2.take_from_pile()
	check(next_id >= 0 and gs2.objects[next_id].where == W.MACHINE, "retirar da pilha funciona depois de carregar")
	sg.free()
	f2.free()
	gs2.free()
	_cleanup_factory(gs, f)


func test_save_file() -> void:
	print("Salvar e carregar (arquivo)")
	var gs = GameStateScript.new()
	var f = _factory_for(gs)
	_save_scenario(gs, f)
	var sg = _save_game_for(gs, f)
	var path: String = sg.save_path
	var abs_path := ProjectSettings.globalize_path(path)
	sg.save_now()
	check(FileAccess.file_exists(path), "gravou o arquivo")
	var pair := _fresh_pair()
	var gs2 = pair[0]
	var f2 = pair[1]
	var sg2 = _save_game_for(gs2, f2)
	sg2.load_or_new()
	check(gs2.coins == gs.coins and f2.machines.keys() == f.machines.keys() and f2.helpers.size() == 2, "load_or_new usa o save")
	var messages: Array = []
	var pair3 := _fresh_pair()
	pair3[0].message.connect(func(t): messages.append(t))
	var sg3 = _save_game_for(pair3[0], pair3[1])
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("{ isto não é json")
	file.close()
	sg3.load_or_new()
	check(messages == ["Save inválido: começando um jogo novo."] and pair3[0].coins == 0 and pair3[1].machines.is_empty(), "arquivo corrompido: jogo novo com aviso")
	check(not FileAccess.file_exists(path) and FileAccess.get_file_as_string(path + ".bad") == "{ isto não é json", "arquivo recusado vai para .bad")
	DirAccess.remove_absolute(abs_path + ".bad")
	FileAccess.open(path, FileAccess.WRITE).store_string("{ outro")
	sg3.load_or_new()
	var again := FileAccess.get_file_as_string(path + ".bad")
	check(again == "{ outro", "novo arquivo recusado substitui o .bad antigo")
	sg3.enabled = false
	FileAccess.open(path, FileAccess.WRITE).store_string("{ desligado")
	sg3.load_or_new()
	check(FileAccess.file_exists(path), "salvamento desligado não mexe no arquivo")
	DirAccess.remove_absolute(abs_path)
	DirAccess.remove_absolute(abs_path + ".bad")
	sg3.enabled = true
	messages.clear()
	sg3.load_or_new()
	check(messages.is_empty() and pair3[0].coins == 0, "sem arquivo: jogo novo sem aviso")
	sg3.free()
	pair3[1].free()
	pair3[0].free()
	sg2.free()
	f2.free()
	gs2.free()
	sg.free()
	_cleanup_factory(gs, f)


func _good_save(sg, gs, f) -> Dictionary:
	return JSON.to_native(JSON.parse_string(JSON.stringify(JSON.from_native(sg.to_dict(gs, f)))))


func test_save_rejects() -> void:
	print("Saves ruins são recusados sem mudar nada")
	var gs = GameStateScript.new()
	var f = _factory_for(gs)
	_save_scenario(gs, f)
	var sg = _save_game_for(gs, f)
	var pair := _fresh_pair()
	var gs2 = pair[0]
	var f2 = pair[1]
	gs2.coins = 7
	var before: Dictionary = sg.to_dict(gs2, f2)
	var bin_cell := Vector2i(0, 12)
	var cases := {
		"item de auxiliar fora do intervalo": func(d): d.helpers[1].item = 99999; d.coins = 1,
		"item de auxiliar que não é int": func(d): d.helpers[1].item = "3"; d.coins = 1,
		"item de auxiliar float": func(d): d.helpers[1].item = 3.5,
		"fase de auxiliar desconhecida": func(d): d.helpers[1].phase = "voando",
		"prateleira com objeto inexistente": func(d): d.shelves[0].append(99999); d.coins = 1,
		"tipo de máquina desconhecido": func(d): d.machines[bin_cell].type = "teleporte",
		"direção de máquina inválida": func(d): d.machines[bin_cell].dir = 7,
		"item de máquina com id inexistente": func(d): d.machines[bin_cell].items[0].id = 99999,
		"objeto com clean de tipo errado": func(d): d.objects[3].clean = "sim"; d.coins = 1,
		"objeto com where inválido": func(d): d.objects[3].where = 42,
		"objeto com categoria inválida": func(d): d.objects[3].category = 9,
		"seções fora do limite": func(d): d.sections[0] = 0,
		"zona desconhecida": func(d): d.zones_unlocked.append("lua"),
		"sem moedas": func(d): d.erase("coins"),
		"moedas de tipo errado": func(d): d.coins = "muitas",
		"próximo id inválido": func(d): d.next_helper_id = 0,
	}
	for label: String in cases:
		var data := _good_save(sg, gs, f)
		cases[label].call(data)
		var refused: bool = not sg.apply(gs2, f2, data)
		check(refused and sg.to_dict(gs2, f2) == before, label + ": recusa e não muda nada")
	check(sg.apply(gs2, f2, _good_save(sg, gs, f)), "o save bom continua sendo aceito")
	sg.free()
	f2.free()
	gs2.free()
	_cleanup_factory(gs, f)


func test_save_async() -> void:
	print("Salvar em segundo plano")
	var gs = GameStateScript.new()
	var f = _factory_for(gs)
	_save_scenario(gs, f)
	var sg = _save_game_for(gs, f)
	var path: String = sg.save_path
	check(sg.save_async(), "começa um salvamento")
	var second: bool = sg.save_async()
	sg._wait_thread()
	check(FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".tmp"), "arquivo gravado, sem sobra do .tmp")
	check(sg.save_async(), "depois de terminar, outro pode começar")
	gs.coins += 5
	sg._wait_thread()
	var pair := _fresh_pair()
	var sg2 = _save_game_for(pair[0], pair[1])
	sg2.load_or_new()
	check(pair[0].coins + 5 == gs.coins and pair[1].machines.keys() == f.machines.keys(), "o arquivo é válido e é o estado do instante do pedido (%s)" % ("segundo pedido ignorado" if not second else "segundo pedido aceito"))
	check(not second or sg.save_now(), "salvar de forma síncrona logo depois funciona")
	sg.free()
	sg2.free()
	pair[1].free()
	pair[0].free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_cleanup_factory(gs, f)
