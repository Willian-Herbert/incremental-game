extends SceneTree
## Autoteste da lógica que não depende de tela. Rode na pasta do projeto:
##   godot --headless --path . --script tests/self_test.gd
## Sai com código 0 se tudo passar, 1 se algo falhar.

const Rules = preload("res://scripts/rules.gd")
const GameStateScript = preload("res://scripts/game_state.gd")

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
	gs.try_store(1, (cat + 1) % 5, Transform3D())
	check(gs.held_items(1) == [id] and messages.size() >= 2, "categoria errada não entra e avisa")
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
	check(gs.held_items(1).size() == 10 - same.size(), "guarda só os da categoria; o resto fica na mão")
	check(gs.held_items(1).all(func(i): return gs.objects[i].category != cat), "nenhum da categoria sobrou na mão")
	# corredor cheio
	var full_cat: int = gs.objects[gs.held_items(1)[0]].category
	gs.shelves[full_cat].resize(gs.shelf_capacity(full_cat))
	var before: int = gs.coins
	check(gs.store_object(gs.held_items(1)[0], Transform3D()) != "" and gs.coins == before, "corredor cheio: recusa e não paga")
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
