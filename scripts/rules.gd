## Regras puras do jogo: não dependem de cena nem de tela, então dá para testar
## com tests/self_test.gd. Use com: const Rules = preload("res://scripts/rules.gd")

const CATEGORY_NAMES := ["cubo", "esfera", "cilindro", "cone", "toro"]
const CATEGORY_COLORS := [
	Color(0.85, 0.2, 0.2),   # vermelho
	Color(0.2, 0.4, 0.9),    # azul
	Color(0.2, 0.7, 0.3),    # verde
	Color(0.95, 0.8, 0.15),  # amarelo
	Color(0.6, 0.25, 0.8),   # roxo
]
const DIRTY_COLOR := Color(0.42, 0.41, 0.4)
const RARE_COLOR := Color(1.0, 0.75, 0.1)
## Direções da grade: 0 = −Z, 1 = +X, 2 = +Z, 3 = −X. Girar à direita = (dir + 1) % 4.
const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
# Meia altura de cada forma (m), para apoiar o objeto em cima de uma superfície.
const HALF_HEIGHTS := [0.15, 0.17, 0.16, 0.17, 0.05]


## Devolve "" se a prateleira aceita o objeto, ou o aviso para mostrar na tela.
static func store_problem(shelf_category: int, used_slots: int, total_slots: int, obj: Dictionary) -> String:
	if not obj.clean:
		return "Limpe o objeto na bancada antes de guardar."
	if obj.category != shelf_category:
		return "Prateleira errada: isto é um %s." % CATEGORY_NAMES[obj.category]
	if used_slots >= total_slots:
		return "Esta prateleira está cheia."
	return ""


static func coin_value(rare: bool, common_coins: int, rare_coins: int) -> int:
	return rare_coins if rare else common_coins


static func roll_rare(rng: RandomNumberGenerator, chance: float) -> bool:
	return rng.randf() < chance


const ITEM_NAMES: Dictionary = {
	"carry": "Carregar mais",
	"clean_speed": "Limpar mais rápido",
	"highlight": "Destacar prateleira",
	"magnet": "Ímã",
	"walk_speed": "Andar mais rápido",
	"washer": "Lavadora",
	"conveyor": "Esteira",
	"sorter": "Classificador",
	"arm": "Braço robótico",
	"bin": "Caixa de coleta",
	"helper": "Auxiliar",
	"section": "Seção de prateleira",
	"zone_deposito": "Zona: Depósito",
	"zone_linha": "Zona: Linha de produção",
}


static func sections_allowed(deposito_unlocked: bool, max_sections: int, without_deposito: int) -> int:
	return max_sections if deposito_unlocked else without_deposito


static func completes_section(slot: int, section_slots: int) -> bool:
	return (slot + 1) % section_slots == 0


## Os corredores correm de z=8 para -Z, um a cada 3 m em x.
static func corridor_origin(category: int) -> Vector3:
	return Vector3(-18 + 3 * category, 0, 8)


## Onde os auxiliares entregam: na frente da primeira vaga.
static func corridor_entry(category: int) -> Vector3:
	return corridor_origin(category) + Vector3(1.2, 0, 1.0)


## Dois retângulos se tocam se dividem um trecho de lado; só o canto em comum não conta.
static func rects_touch(a: Rect2, b: Rect2) -> bool:
	if a.intersects(b):
		return false  # sobrepostos, não vizinhos
	var x_gap: float = maxf(a.position.x - b.end.x, b.position.x - a.end.x)
	var y_gap: float = maxf(a.position.y - b.end.y, b.position.y - a.end.y)
	var x_overlap: float = minf(a.end.x, b.end.x) - maxf(a.position.x, b.position.x)
	var y_overlap: float = minf(a.end.y, b.end.y) - maxf(a.position.y, b.position.y)
	return (is_zero_approx(x_gap) and y_overlap > 0.0) or (is_zero_approx(y_gap) and x_overlap > 0.0)


## Índice do candidato ({pos}) mais perto de `from`, ou -1 se não há nenhum.
static func nearest_job(from: Vector3, candidates: Array) -> int:
	var best := -1
	var best_distance := INF
	for i in candidates.size():
		var distance: float = from.distance_squared_to(candidates[i].pos)
		if distance < best_distance:
			best = i
			best_distance = distance
	return best


## Preço do próximo nível: base × crescimento^n, arredondado.
static func cost(base: float, growth: float, n: int) -> int:
	return roundi(base * pow(growth, n))


## max_level 0 significa sem limite.
static func can_buy(level: int, max_level: int) -> bool:
	return max_level == 0 or level < max_level


static func carry_capacity(levels: Array, level: int) -> int:
	return int(levels[level])


## Raro só se revela depois de limpo.
static func color_of(obj: Dictionary) -> Color:
	if not obj.clean:
		return DIRTY_COLOR
	return RARE_COLOR if obj.rare else CATEGORY_COLORS[obj.category]


## Texto de uma linha da loja; só upgrades têm nível.
static func shop_label(item: String, level: int, max_level: int, price: int, is_upgrade: bool) -> String:
	var name: String = ITEM_NAMES[item]
	if not is_upgrade:
		return "%s — %d moedas" % [name, price]
	var cost_text := "%d moedas" % price if can_buy(level, max_level) else "Nível máximo"
	return "%s — nível %d — %s" % [name, level, cost_text]


static func cell_of(pos: Vector3, cell_size: float) -> Vector2i:
	return Vector2i(floori(pos.x / cell_size), floori(pos.z / cell_size))


## Centro da célula no chão (y = 0).
static func cell_center(cell: Vector2i, cell_size: float) -> Vector3:
	return Vector3((cell.x + 0.5) * cell_size, 0.0, (cell.y + 0.5) * cell_size)


## A categoria do filtro sai pela direita da máquina; as outras seguem em frente.
static func sorter_output(dir: int, filter: int, category: int) -> int:
	return (dir + 1) % 4 if category == filter else dir


## Giro em Y que leva uma seta apontando para −Z até a direção `dir` da grade.
static func dir_yaw(dir: int) -> float:
	return -dir * PI / 2.0
