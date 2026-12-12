# Progresso

Estado atual do protótipo: o que funciona hoje, o que falta validar e os problemas conhecidos.
O que vem depois está em [ROADMAP.md](ROADMAP.md); o registro por data está em [HISTORY.md](HISTORY.md).

**Fase atual:** semana 2 (da mão à máquina) concluída no código, na branch `semana-2`. Falta o teste manual de sensação e a decisão de balanceamento com tempos reais de jogo.
**Última atualização:** 2026-12-09

## Funcionalidades

### Semana 1

| Funcionalidade | Status | Onde |
|---|---|---|
| Controle em primeira pessoa (WASD, mouse, pulo, Esc libera o mouse) | Feito | `scripts/player.gd` |
| Mirar com um raio a partir do centro da tela e pegar com E | Feito | `scripts/player.gd` |
| Soltar no chão e pegar do chão de novo | Feito | `scripts/player.gd`, `scripts/pile.gd` |
| 5 categorias (cubo, esfera, cilindro, cone, toro), sujo/restaurado, raro dourado (1 em 200) | Feito | `scripts/rules.gd`, `scripts/shapes.gd` |
| Pilha de 5.000 objetos (MultiMesh + corpos estáticos) | Feito | `scripts/pile.gd` |
| Avisos: objeto sujo, categoria errada, prateleira cheia | Feito | `scripts/rules.gd` |
| Bancada: segurar E por 1,5 s restaura, com barra de progresso | Feito | `scripts/player.gd` |
| Moedas (comum 1, raro 50) e HUD (moedas, pilha, FPS, avisos) | Feito | `scripts/game_state.gd`, `scripts/hud.gd` |
| Estado central pronto para o coop (pedidos com o id do jogador) | Feito | `scripts/game_state.gd` |
| Valores de jogo num único arquivo | Feito | `config/game.cfg` |

### Semana 2

| Funcionalidade | Status | Onde |
|---|---|---|
| Economia: preços que sobem por nível, nível máximo, compra e reembolso, registro de cada compra em `user://timings.csv` | Feito | `scripts/rules.gd`, `scripts/game_state.gd` |
| Mão em pilha (carregar 1, 3, 5 ou 10 objetos) | Feito | `scripts/game_state.gd` |
| Melhorias globais: carregar mais, limpar mais rápido, destacar corredor, ímã, andar mais rápido | Feito | `scripts/game_state.gd`, `scripts/player.gd`, `scripts/shelf.gd` |
| Sala em 3 zonas (Oficina aberta; Depósito e Linha atrás de cercas que afundam ao comprar) | Feito | `scripts/zones.gd`, `scripts/game_state.gd` |
| Corredores por categoria em seções de 200 vagas (até 6), placa para comprar seção, bônus de seção completa (50 moedas) | Feito | `scripts/shelf.gd`, `scripts/game_state.gd` |
| Terminal com a loja (melhorias, máquinas, auxiliar, novo jogo) | Feito | `scenes/shop.tscn`, `scripts/shop.gd` |
| Grade de máquinas e simulação: braço, esteira, lavadora, classificador, caixa | Feito | `scripts/factory.gd` |
| Colocação com pré-visualização transparente (R gira, E confirma, Esc cancela), remoção com X e reembolso | Feito | `scripts/player.gd`, `scripts/factory_view.gd` |
| Auxiliares: andam pela malha de navegação até uma caixa com objeto limpo e guardam no corredor certo, com reserva do objeto e desistência se travarem | Feito | `scripts/factory.gd`, `scripts/helper.gd`, `scripts/helpers.gd` |
| Malha de navegação refeita em tempo de execução quando máquinas ou zonas mudam | Feito | `scripts/navigation.gd` |
| Salvar e carregar (autosave a cada 30 s em segundo plano, ao fechar, validação completa do arquivo, "Novo jogo") | Feito | `scripts/save_game.gd` |
| Salvamento desligado em modo headless; `OFICINA_SAVE` troca o caminho | Feito | `scripts/save_game.gd` |
| Autoteste (regras, economia, zonas, corredores, máquinas, auxiliares, salvar e carregar) | Feito, 181 verificações | `tests/self_test.gd` |

## Validação

Rodadas em 2026-12-09 no HEAD da branch `semana-2`, antes deste commit de documentação:

| Item | Resultado |
|---|---|
| `Godot_v4.7.2-stable_win64.exe --headless --path . --script tests/self_test.gd` | Código de saída 0; 181 linhas `ok` (re-rodado depois do polimento da semana 2: `0 falha(s)`); última linha `0 falha(s)`; nenhuma linha com `ERROR` nem de vazamento (ObjectDB) |
| `Godot_v4.7.2-stable_win64.exe --headless --path . --quit-after 60` | Código de saída 0; a saída tem só a linha de versão do Godot, sem `SCRIPT ERROR` nem `ERROR` |
| Pasta `user://` real depois das validações | Sem `save.json` nem `timings.csv` (headless não toca neles; os testes usam caminhos de teste) |
| Linha completa em janela (script temporário, ver a medição abaixo) | Arma, esteira, lavadora, esteira e caixa colocadas; 3 auxiliares comprados e andando; a pilha desce (5.000 para 4.984 em ~25 s) |
| Sensação (mouse, animação de encaixe, volume do som, loja, colocação) | **Pendente:** teste manual no editor |

### Desempenho (RTX 4070, janela 1280×720, sem vsync)

Cena de teste: pilha de 5.000 objetos à vista, os 5 corredores com 2 seções cheias cada (2.000 objetos guardados além da pilha), as 3 zonas abertas, uma linha (braço → esteira → lavadora → esteira → caixa), câmera olhando pilha, prateleiras e linha ao mesmo tempo. Média de 5 s depois de 20 s de funcionamento.

| Cenário | FPS | Chamadas de desenho | Triângulos |
|---|---|---|---|
| Linha com 3 auxiliares (antes da otimização, re-medido) | ~941 | 1.049 | 2,39 milhões |
| Linha com 3 auxiliares (tábuas de cada seção fundidas em 1 malha) | ~1.171 | 250 | 2,39 milhões |
| Linha com 3 auxiliares, sem sombras do sol (diagnóstico) | ~1.560 | 282 | 0,49 milhão |
| Semana 1 (só a pilha) | ~1.450 | 223 | 1,47 milhão |

Otimização de `perf-corredores`: cada seção virou 1 `MeshInstance3D` com 2 superfícies (lateral e tábuas, com o mesmo material por seção, então o brilho do bônus segue igual) em vez de 22 nós; as colisões não mudaram. Na imagem, antes e depois são idênticos. Os triângulos não mudam (a geometria é a mesma). Não testado e deixado como está porque muda o visual: o sol com 2 cascatas e alcance de 50 m dá ~1.330 FPS e 1,36 milhão de triângulos, mas as sombras dentro das prateleiras ficam diferentes; desligar a sombra dos objetos guardados dá só +5%.

Leitura: bem acima de 60 FPS. A queda em relação à semana 1 vinha de 21 tábuas por seção em nós separados (chamadas de desenho, refeitas em cada cascata de sombra) e das sombras do sol, que desenham a pilha e as prateleiras de novo. Os 3 auxiliares custam ~3% de FPS. As observações de 102 a 144 FPS feitas durante a tarefa 4 provavelmente estavam limitadas pelo vsync do monitor (144 Hz), não pela cena. Um PC comum ou com placa integrada continua **não medido**.

## Problemas conhecidos

Da semana 1, ainda abertos:
- **Objetos flutuando na pilha:** a pilha não tem física, então objetos ficam no ar quando os de baixo são retirados.
- **Objetos que se atravessam:** alguns objetos da pilha se sobrepõem e só aparecem quando os de fora saem.
- **Prateleira errada:** o objeto limpo volta para a pilha (suja, no lugar onde estava) com um aviso e sem moedas. Objeto sujo continua na mão com o aviso de limpar.

Da semana 2 (adiados na revisão, nenhum trava o jogo):
- **Save corrompido:** um arquivo inválido é recusado com aviso, guardado como `save.json.bad` e o jogo começa do zero. A validação não confere consistência entre lugares (mesmo objeto em duas prateleiras) nem valores `NaN` ou negativos. Se o salvamento falha, o aviso sai uma vez por sequência de falhas (a nova tentativa segue a cada 5 s), e uma falha no salvamento ao fechar não impede de fechar.
- **Objetos no chão ao carregar:** só foram testados como dados, não numa cena carregada.
- **Colocação de máquinas:** colocar não olha se o jogador ou um auxiliar está em pé na célula; a placa de seção é um obstáculo físico no corredor; o braço (alcance 1,5 m) e a folga da pilha (0,5 m) estão no código de `factory.gd`; objetos restaurados na mão ficam num anel a `pile_radius + 1` que pode cair na faixa do braço; o custo de refazer a malha de navegação a cada colocação não foi medido. a sombra (fantasma) fica na última célula quando o raio não acerta nada, e E ainda coloca ali. O botão da loja diz "Comprar" mas inicia a colocação. A mensagem "Já existe uma máquina aqui." está duplicada em `player.gd`.
- **Objetos nas máquinas:** são desenhados 0,2 m acima da esteira e somem dentro da lavadora e da caixa. Passando de 1.500 objetos por categoria nas máquinas, o excedente não é desenhado. Objetos de uma caixa removida caem num anel de 0,3 m e se sobrepõem.
- **Destaque do corredor:** comprar o upgrade com um objeto já na mão só acende o corredor quando a mão muda. O brilho e o som do bônus de seção começam ao pedir para guardar, não ao encaixar.
- **Auxiliares:** nascem em (0, 0, 15), longe do terminal (o spec previa perto dele); a chegada ao alvo ignora paredes; cada viagem leva 1 objeto.
- **Testes:** o desenho dos corredores a partir de um estado carregado e a cena de zonas não têm teste automático (só execuções manuais); alguns casos da fábrica (lavadora recusando entrada lateral, esteira recusando entrada pela frente) não estão cobertos.

## Riscos de desempenho

1. Sombras do sol (mantidas ligadas por decisão de qualidade) desenham a cena várias vezes. Em GPU fraca, desligar `shadow_enabled` no nó `Sun` é o primeiro ajuste.
2. Cada corredor tem 21 tábuas por seção, cada uma um `MeshInstance3D`; com 6 seções por corredor são 126 por corredor e 630 no total. Juntar numa malha só (ou num MultiMesh) por corredor reduz as chamadas de desenho.
3. 5.000 nós `StaticBody3D`: bem com 5 mil; com dezenas de milhares, criar os corpos direto no `PhysicsServer3D`.
4. Cada objeto pego reenvia o buffer inteiro do MultiMesh da categoria. Agrupar as mudanças quando máquinas pegarem vários por quadro.
5. Objetos pegos continuam no MultiMesh com escala zero e ainda passam pela GPU.
6. O desenho dos objetos nas máquinas refaz as instâncias a cada quadro (até 7.500 chamadas no limite).
