# Projeto Oficina — protótipo (semana 1)

Protótipo em primeira pessoa: pegue objetos sujos da pilha, limpe na bancada e
guarde na prateleira da categoria certa para ganhar moedas. O design completo
está em `docs/Projeto Oficina — Documento de design.md`.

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
| Esc | liberar o mouse (clique para capturar de novo) |

## Regras

- Cada categoria tem forma e cor: cubo (vermelho), esfera (azul), cilindro
  (verde), cone (amarelo), toro (roxo).
- Na pilha tudo está sujo (cinza). Cerca de 1 em 200 é raro, mas isso só
  aparece depois de limpo (fica dourado).
- A prateleira só aceita objeto restaurado da sua categoria. Senão, aparece um
  aviso e o objeto continua na mão.
- Comum guardado = 1 moeda, raro = 50.

Todos os valores (quantidade, chance de raro, tempos, moedas, tamanho das
prateleiras, velocidade) ficam em [`config/game.cfg`](config/game.cfg).

## Autoteste

Testa a lógica que não depende de tela (regras da prateleira, moedas, sorteio
de raros e o fluxo pegar → limpar → guardar no estado central):

```powershell
& "$HOME\Desktop\Godot_v4.7.2-stable_win64.exe" --headless --path . --script tests/self_test.gd
```

Sai com código 0 se tudo passar.

## Estrutura

```
project.godot          configuração do projeto (cena inicial, autoload, teclas)
config/game.cfg        valores de jogo
scenes/main.tscn       a sala: chão, paredes, luz, pilha, prateleiras, bancada
scenes/player.tscn     jogador (corpo, câmera, raio de mira, mão)
scenes/hud.tscn        interface (moedas, pilha, FPS, mira, barra, avisos)
scripts/game_state.gd  ESTADO CENTRAL (autoload): objetos, prateleiras, mãos, moedas
scripts/rules.gd       regras puras (testáveis): prateleira aceita?, moedas, raro, cores
scripts/shapes.gd      malhas, colisões e materiais compartilhados
scripts/player.gd      movimento em primeira pessoa e interação (tecla E)
scripts/pile.gd        desenha a pilha (MultiMesh) e os objetos soltos no chão
scripts/shelf.gd       prateleira de uma categoria: vagas, encaixe animado e som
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
  nome em qualquer script. Aqui, `GameState`.
- **Grupos** são etiquetas em nós (`"shelf"`, `"bench"`, `"floor"`); o jogador
  usa isso para saber no que está mirando.
- **`res://`** é a pasta do projeto. A pasta `.godot/` é cache do editor e não
  vai para o git.
- **Eixos.** Y é para cima; a câmera olha para −Z.

## Coop (mais tarde)

Todo o estado que precisa ser sincronizado está em `scripts/game_state.gd`. O
jogador não muda nada diretamente: ele chama `try_pick`, `try_store`,
`restore` e `drop` passando o id do jogador, e o estado avisa as mudanças por
sinais. Na rede, essas chamadas viram RPCs para o host, e os sinais continuam
atualizando a tela de cada cliente.
