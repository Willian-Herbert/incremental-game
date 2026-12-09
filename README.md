# Projeto Oficina — protótipo (semana 2)

Protótipo em primeira pessoa: pegue objetos sujos da pilha, limpe na bancada e
guarde na prateleira da categoria certa para ganhar moedas. Com as moedas, abra
a loja no terminal, compre melhorias, zonas novas, seções de prateleira e
máquinas (lavadora, esteira, classificador, braço, caixa) e monte uma linha que
tira os objetos da pilha, lava e junta numa caixa; auxiliares andam até a caixa
e guardam por você. O design completo está em
`docs/Projeto Oficina — Documento de design.md`.

## Como abrir e rodar

1. Instale o **Godot 4.7** (versão padrão, não a .NET).
2. Abra o Godot, clique em **Importar**, escolha o `project.godot` desta pasta e
   clique em **Importar e editar**.
3. Aperte **F5** (ou o botão ▶ no canto superior direito) para rodar.

Pela linha de comando, sem abrir o editor:

```powershell
& "$HOME\Desktop\Godot_v4.7.2-stable_win64.exe" --path .
```

## Controles

| Tecla | Ação |
|---|---|
| WASD | andar |
| Mouse | olhar |
| Espaço | pular |
| E | pegar / guardar na prateleira / soltar no chão |
| E (segurar na bancada) | restaurar o objeto sujo na mão (1,5 s) |
| E (segurar na pilha ou num objeto solto, com o ímã) | pegar vários objetos em sequência, também os soltos no chão |
| E no terminal | abrir a loja (Esc ou "Fechar" para sair) |
| E numa placa de seção | comprar mais uma seção para o corredor |
| E numa cerca | comprar a zona atrás dela |
| E na lavadora ou na caixa | colocar o objeto da mão dentro |
| E no classificador | trocar a categoria do filtro |
| R (colocando máquina) | girar a máquina |
| E (colocando máquina) | confirmar a posição; Esc cancela |
| X numa máquina ou num auxiliar | remover e receber o dinheiro de volta |
| Esc | liberar o mouse (clique para capturar de novo) |

Na loja, "Novo jogo" apaga o progresso depois de uma confirmação.

## Regras

- Cada categoria tem forma e cor: cubo (vermelho), esfera (azul), cilindro
  (verde), cone (amarelo), toro (roxo).
- Na pilha tudo está sujo (cinza). Cerca de 1 em 200 é raro, mas isso só
  aparece depois de limpo (fica dourado).
- A prateleira só aceita objeto restaurado da sua categoria. Senão, aparece um
  aviso e o objeto continua na mão.
- Comum guardado = 1 moeda, raro = 50. Completar uma seção (200 vagas) dá 50
  moedas de bônus.
- Cada categoria tem um corredor que cresce em seções de 200 vagas (10 colunas
  × 20 linhas), até 6. Começa com 1; mais seções exigem a zona Depósito.
- Zonas: a Oficina começa aberta; Depósito e Linha ficam atrás de cercas que
  afundam quando compradas (só dá para comprar uma zona vizinha de uma aberta).
- Melhorias da loja valem para todos: carregar mais, limpar mais rápido,
  destacar o corredor da categoria na mão, ímã e andar mais rápido.
- Máquinas ficam numa grade e passam o objeto para a máquina da frente:
  braço (tira da pilha, precisa encostar nela) → esteira → lavadora → esteira →
  caixa. O classificador manda a categoria do filtro para a direita. Esteira
  nunca guarda sozinha: quem guarda são os auxiliares, que andam até uma caixa
  com objeto limpo e levam até o corredor da categoria.
- O jogo salva sozinho a cada 30 s e ao fechar a janela, em `user://save.json`.
  Sem janela (testes, `--headless`) o salvamento fica desligado. A variável de
  ambiente `OFICINA_SAVE` troca o caminho do arquivo, para scripts descartáveis.
- Cada compra é registrada em `user://timings.csv`, uma linha por evento no
  formato `segundos de jogo,item,custo`, para balancear o tempo até a primeira
  compra e a primeira máquina. Custo negativo é reembolso (remover uma máquina
  ou um auxiliar, o que também acontece ao mover uma máquina), e a linha
  `# new run` marca um jogo novo (o tempo volta a zero). Com `OFICINA_SAVE`
  definida, o registro vai para `<nome do save>.timings.csv` na mesma pasta.
- Um save recusado (corrompido ou de versão incompatível) é renomeado para
  `save.json.bad` antes de começar um jogo novo.

Todos os valores (quantidade, chance de raro, tempos, moedas, tamanho das
prateleiras, velocidade) ficam em [`config/game.cfg`](config/game.cfg), em
seções: `pile`, `zones`, `grid`, `machines`, `helpers`, `economy`, `costs`,
`upgrades`, `save`, `bench`, `shelf`, `player`.

## Autoteste

Testa a lógica que não depende de tela (regras, economia e preços, zonas,
corredores e seções, máquinas e auxiliares sobre dados, salvar e carregar, e o
fluxo pegar → limpar → guardar no estado central):

```powershell
& "$HOME\Desktop\Godot_v4.7.2-stable_win64.exe" --headless --path . --script tests/self_test.gd
```

Sai com código 0 se tudo passar. Confira também que a saída não tem `ERROR`:
o autoteste sai com 0 mesmo quando um script imprime erro.

## Estrutura

```
project.godot          configuração do projeto (cena inicial, autoloads, teclas, camadas)
config/game.cfg        valores de jogo
scenes/main.tscn       a sala: chão, paredes, luz, pilha, zonas, linha, corredores, bancada, terminal
scenes/player.tscn     jogador (corpo, câmera, raio de mira, mão)
scenes/hud.tscn        interface (moedas, pilha, FPS, mira, barra, avisos)
scenes/shop.tscn       painel da loja (melhorias, máquinas, auxiliar, novo jogo)
scenes/helper.tscn     corpo de um auxiliar (anda pela malha de navegação)
scripts/game_state.gd  ESTADO CENTRAL (autoload): objetos, prateleiras, mãos, moedas, compras, zonas
scripts/factory.gd     grade de máquinas, simulação da linha e auxiliares (autoload "Factory")
scripts/save_game.gd   salvar e carregar, autosave em segundo plano, novo jogo (autoload "SaveGame")
scripts/rules.gd       regras puras (testáveis): prateleira, moedas, preços, seções, geometria
scripts/shapes.gd      malhas, colisões e materiais compartilhados
scripts/player.gd      movimento, interação (E, R, X) e colocação de máquinas
scripts/pile.gd        desenha a pilha (MultiMesh) e os objetos soltos no chão
scripts/shelf.gd       corredor de uma categoria: seções, vagas, placa, encaixe animado e som
scripts/zones.gd       cercas das zonas trancadas, com placa de nome e preço
scripts/shop.gd        painel da loja
scripts/factory_view.gd desenha as máquinas e os objetos que andam nelas
scripts/helpers.gd     cria e remove o corpo de cada auxiliar
scripts/helper.gd      movimento de um auxiliar até o alvo
scripts/navigation.gd  refaz a malha de navegação quando o mapa muda
scripts/hud.gd         atualiza a interface
tests/self_test.gd     autoteste
```

## Convenções do Godot (para quem vem de Python)

- **Nós e cenas.** Tudo no jogo é um *nó* (câmera, luz, corpo, texto...) numa
  árvore. Uma *cena* (`.tscn`) é uma árvore de nós salva; dá para usá-la dentro
  de outra cena, como instanciar uma classe.
- **Scripts.** Um `.gd` é anexado a um nó e "estende" o tipo dele
  (`extends CharacterBody3D`). GDScript parece Python: indentação, `func`,
  `var`, tipos opcionais (`var x: int`, `var y := 2.0`).
- **Funções chamadas pela engine.** `_ready()` roda quando o nó entra na
  árvore; `_process(delta)` a cada quadro; `_physics_process(delta)` a cada
  passo de física (60/s); `_unhandled_input(event)` a cada tecla/mouse.
- **`@onready var x = $Filho`** pega o nó filho chamado "Filho" quando a cena
  fica pronta. `$` é atalho de `get_node()`.
- **Sinais** são callbacks: `GameState.held_changed.connect(minha_funcao)`.
- **Autoload** é um nó global criado antes da cena principal, acessível pelo
  nome em qualquer script. Aqui são três: `GameState` (estado), `Factory`
  (máquinas e auxiliares) e `SaveGame` (salvar e carregar).
- **Grupos** são etiquetas em nós (`"shelf"`, `"bench"`, `"floor"`); o jogador
  usa isso para saber no que está mirando.
- **`res://`** é a pasta do projeto. A pasta `.godot/` é cache do editor e não
  vai para o git.
- **Eixos.** Y é para cima; a câmera olha para −Z.

## Coop (mais tarde)

Todo o estado que precisa ser sincronizado está em `scripts/game_state.gd`. O
jogador não muda nada diretamente: ele chama `try_pick`, `try_store`,
`restore`, `drop`, `try_buy` e afins passando o id do jogador (as máquinas e os
auxiliares ficam em `scripts/factory.gd`, com o mesmo padrão), e o estado avisa
as mudanças por sinais. Na rede, essas chamadas viram RPCs para o host, e os sinais continuam
atualizando a tela de cada cliente.
