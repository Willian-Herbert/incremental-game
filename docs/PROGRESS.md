# Progresso

Estado atual do protótipo: o que funciona hoje, o que falta validar e os problemas conhecidos.
O que vem depois está em [ROADMAP.md](ROADMAP.md); o registro por data está em [HISTORY.md](HISTORY.md).

**Fase atual:** semana 1 (pegar, limpar, guardar) concluída. Falta o teste manual de sensação.
**Última atualização:** 2026-12-09

## Funcionalidades

| Funcionalidade | Status | Onde |
|---|---|---|
| Controle em primeira pessoa (WASD, mouse, pulo, Esc libera o mouse) | Feito | `scripts/player.gd` |
| Mirar com um raio a partir do centro da tela e pegar com E | Feito | `scripts/player.gd` |
| Soltar no chão e pegar do chão de novo | Feito | `scripts/player.gd`, `scripts/pile.gd` |
| 5 categorias (cubo, esfera, cilindro, cone, toro), sujo/restaurado, raro dourado (1 em 200) | Feito | `scripts/rules.gd`, `scripts/shapes.gd` |
| Pilha de 5.000 objetos (MultiMesh + corpos estáticos) | Feito | `scripts/pile.gd` |
| Prateleira por categoria, 100 vagas, encaixe com tween e som | Feito | `scripts/shelf.gd` |
| Avisos: objeto sujo, categoria errada, prateleira cheia | Feito | `scripts/rules.gd` |
| Bancada: segurar E por 1,5 s restaura, com barra de progresso | Feito | `scripts/player.gd` |
| Moedas (comum 1, raro 50) e HUD (moedas, pilha, FPS, avisos) | Feito | `scripts/game_state.gd`, `scripts/hud.gd` |
| Estado central pronto para o coop (pedidos com o id do jogador) | Feito | `scripts/game_state.gd` |
| Valores de jogo num único arquivo | Feito | `config/game.cfg` |
| Autoteste (regras, moedas, raros, fluxo do estado) | Feito, 22 casos | `tests/self_test.gd` |

## Validação

| Item | Resultado |
|---|---|
| Autoteste | 22/22 passando |
| Cena principal em modo headless | Sem erros |
| Fluxo completo dentro da cena (script temporário) | Pegar, recusar sujo, limpar, recusar categoria errada, guardar, soltar e pegar do chão: OK |
| FPS com 5.000 objetos (RTX 4070, sem vsync) | ~1.450 FPS, 1,47 milhão de triângulos, 223 chamadas de desenho |
| FPS num PC comum ou com placa integrada | **Não medido** |
| Sensação (mouse, animação de encaixe, volume do som) | **Pendente:** teste manual no editor |

## Problemas conhecidos

- **Objetos flutuando na pilha:** a pilha não tem física, então objetos ficam no ar quando os de baixo são retirados.
- **Objetos que se atravessam:** alguns objetos da pilha se sobrepõem e só aparecem quando os de fora saem.
- **Prateleiras pequenas para a pilha:** cada prateleira tem 100 vagas, mas há cerca de 1.000 objetos por categoria. Ajustável em `config/game.cfg`.
- **Prateleira errada:** o objeto fica na mão com um aviso. O documento de design diz "volta para a pilha"; falta decidir qual dos dois vale.

## Riscos de desempenho

1. Sombras do sol desenham a cena várias vezes. Em GPU fraca, desligar `shadow_enabled` no nó `Sun` é o primeiro ajuste.
2. 5.000 nós `StaticBody3D`: bem com 5 mil; com dezenas de milhares, criar os corpos direto no `PhysicsServer3D`.
3. Cada objeto pego reenvia o buffer inteiro do MultiMesh da categoria. Agrupar as mudanças quando máquinas pegarem vários por quadro.
4. Objetos pegos continuam no MultiMesh com escala zero e ainda passam pela GPU.
