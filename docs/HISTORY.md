# Histórico

Registro do que foi feito, por data, com as decisões tomadas. O mais recente fica no topo.

## 2026-12-12: prateleira errada devolve à pilha; sombras mantidas

**Feito:** guardar um objeto limpo numa prateleira de outra categoria agora o devolve à pilha (suja, na posição de origem, sem moedas) com aviso, em vez de travar a mão. Novo `GameState.return_to_pile` e sinal `object_returned`, tratado em `pile.gd`. Teste do autoteste atualizado.

**Decisões:** o usuário decidiu manter as sombras do sol como estão. A mão cheia de itens de categorias mistas esvazia os errados de uma vez ao tentar guardar.

## 2026-12-09: menos chamadas de desenho nos corredores (branch `perf-corredores`)

**Feito:** as tábuas de cada seção de prateleira (21) e a lateral viraram uma `ArrayMesh` com 2 superfícies num só `MeshInstance3D` (`SurfaceTool.append_from`); colisão e material por seção (brilho do bônus) ficam como estavam. Medido na cena de 5 corredores × 2 seções cheias, pilha de 5.000 e linha completa: 941 para 1.171 FPS e 1.049 para 250 chamadas de desenho; triângulos iguais (2,39 milhões). Imagem antes e depois idêntica.

**Decisões:** as sombras do sol são o maior custo restante (sem elas: 1.560 FPS, 0,49 milhão de triângulos), mas mexer nelas (2 cascatas e 50 m) ou desligar a sombra dos objetos guardados muda o visual, então ficou como item do ROADMAP para decidir. Medição com script descartável fora do repositório. Commit: "Merge each shelf section's planks into one mesh".

## 2026-12-09: polimento da semana 2 (branch `polish-semana-2`)

**Feito:** alcance do braço e folga da pilha em `[machines]` (`arm_reach`, `pile_clearance`); fantasma da colocação some sem alvo e a mensagem de "ocupada" vem de `Factory.can_place`, só quando muda; botão "Posicionar" nas máquinas da loja; objetos a 0,32 m sobre a esteira, lavadora e caixa translúcidas, capacidade de 5.000 por categoria (a pilha inteira); auxiliares nascem em (-12,5, 0, 15) ao lado do terminal, com a reserva de célula movida junto; aviso de falha de salvamento uma vez por sequência e retorno do `rename` do save recusado conferido; brilho e som do bônus de seção só quando o objeto encaixa.

**Decisões:** capacidade fixa de 5.000 em vez de crescer, porque redimensionar um MultiMesh apaga os dados e a pilha inicial limita o total; o rename que falha vira `push_warning` (não `ERROR`). Validação: autoteste 0 falha(s) e cena principal sem `ERROR`. Sem teste novo: as mudanças são de visual e config (o autoteste já cobre braço, reservas e spawn).

## 2026-12-09: semana 2 do protótipo (da mão à máquina)

**Feito:** economia e loja (terminal), melhorias globais, mão em pilha, sala em 3 zonas com cercas, corredores que crescem em seções, máquinas na grade (braço, esteira, lavadora, classificador, caixa), auxiliares que andam e guardam, e salvar/carregar com autosave. Autoteste foi de 22 para 168 verificações. Medição final e documentação fecham a semana.

**Decisões:**
- Zonas: Oficina aberta; Depósito e Linha ficam atrás de cercas que afundam quando compradas. Cada cerca fica do lado de dentro da zona trancada, para comprar uma zona abrir só o lado dela. Só dá para comprar uma zona vizinha de uma aberta.
- Seções de 200 vagas (10 colunas × 20 linhas), até 6 por corredor, para os ~5.000 objetos caberem na sala; guardar só exige mirar em qualquer ponto da prateleira. Sem o Depósito, só 1 seção por corredor.
- Melhorias globais para a oficina inteira, como as moedas (nada é por jogador), pensando no coop.
- Esteira nunca guarda sozinha: o fim da linha é uma caixa, e quem guarda são auxiliares que andam até ela, reservam o objeto (para dois não pegarem o mesmo), levam ao corredor da categoria e desistem da viagem se não chegam (`stuck_seconds`, `skip_seconds`).
- Esteira fica na camada de colisão 4 ("machines") e fora da malha de navegação: não bloqueia o jogador nem os auxiliares. Máquinas sólidas, prateleiras, paredes e o monte são obstáculos. O jogador passou para a camada 5.
- Malha de navegação refeita em tempo de execução (com atraso para juntar pedidos) quando máquinas ou zonas mudam.
- Salvar: foto do estado na thread principal (~8 ms) e escrita (JSON, arquivo temporário e renomear) numa thread separada, para o autosave não travar ~125 ms a cada 30 s; o salvamento ao fechar é síncrono. O arquivo é validado por inteiro antes de aplicar; inválido = aviso e jogo novo. Ao carregar, todo auxiliar fica parado, objetos na mão ou no auxiliar vão para o chão e as reservas são limpas, então nada disso precisa ser salvo.
- Em modo headless o salvamento fica desligado, e `OFICINA_SAVE` troca o caminho: nenhum teste ou script toca o save real nem o `timings.csv` do jogador.
- Valores de economia, tempo e quantidade ficam em `config/game.cfg`. Ficaram no código: a geometria dos corredores (`rules.gd`), o alcance do braço (1,5 m) e a folga da pilha (0,5 m) em `factory.gd`, e o intervalo dos avisos (5 s). As células reservadas (corredores, bancada, terminal, nascimentos) estão em `[grid] blocked`.
- Bônus de seção completa: 50 moedas (200 vagas), no lugar dos 25 de 100 vagas que o design previa.
- Processo: spec e plano escritos antes (`docs/superpowers/`), uma tarefa por vez com revisão independente depois de cada uma; as revisões acharam e levaram a correções em 4 tarefas (cercas de zona, linhas da loja recriadas a cada 0,5 s que perdiam cliques, linha de auxiliar que nunca chegou à loja, save que aplicava pela metade e travava o autosave). O autoteste sai com 0 mesmo quando um script imprime `SCRIPT ERROR`, então toda validação também procura `ERROR` na saída.

**Rodada final de correções (revisão da branch inteira):** malha de navegação refeita ao comprar seção (o auxiliar batia na parede nova); `[grid] blocked` completado com bancada, terminal e nascimentos; save recusado vira `.bad`; chave `[helpers] carry` removida (não era lida); registro de tempos ganha linha de reembolso (custo negativo), separador `# new run` e caminho derivado de `OFICINA_SAVE`. Autoteste de 168 para 181 verificações.

**Medições:** em janela, sem vsync, RTX 4070, pilha de 5.000 à vista + 5 corredores com 2 seções cheias + linha completa: ~966 FPS com 3 auxiliares (892 chamadas de desenho, 2,52 milhões de triângulos) e ~993 FPS sem auxiliares (885 chamadas, 2,45 milhões). Semana 1 era ~1.450 FPS (223 chamadas, 1,47 milhão). Detalhes e suspeitas em `docs/PROGRESS.md`.

**Commits** (da branch `semana-2`):

| Hash | O quê |
|---|---|
| `50d0e2a` | Spec da semana 2 |
| `e083e28` | Spec: auxiliares andando guardam; esteira nunca guarda sozinha |
| `d195ce4` | Plano da semana 2 |
| `ba9d6b3` | Ignorar a pasta de rascunho `.superpowers` |
| `7b4d947` | Plano: títulos "Task" em inglês para os scripts do processo |
| `be24026` | Regras de economia e valores da semana 2 no config |
| `0a68c08` | Compras, melhorias da oficina e mão em pilha |
| `ee207dd` | Layout da sala, camadas de colisão e zonas compráveis |
| `6fc0daa` | Correção das cercas: só as vivas, para comprar a segunda zona |
| `e674009` | Prateleiras viram corredores que crescem em seções de 200 vagas |
| `d6e13b9` | Terminal e painel da loja |
| `e6ce14c` | Linhas da loja mantidas e atualizadas no lugar |
| `7200d62` | Grade de fábrica e simulação das máquinas |
| `d087e03` | Visual das máquinas e modo de colocação |
| `192a0c7` | Auxiliares que andam e guardam o que está nas caixas |
| `70dd662` | Correção: linha do auxiliar na loja, sala do corredor e auxiliares travados |
| `82bb52f` | Salvar e carregar, autosave e novo jogo |
| `13d7ce9` | Validação completa do save e escrita fora da thread principal |
| `f7d8bc4` | Documentação da semana 2 |
| `656b38d` | Correções da revisão final: malha em seções novas, células reservadas, save .bad, registro de tempos |

## 2026-12-09: semana 1 do protótipo

**Feito:** projeto Godot 4.7 criado do zero com todo o escopo da semana 1. Pilha de 5.000 objetos, primeira pessoa, pegar/limpar/guardar, prateleiras com encaixe animado e som, moedas e HUD, valores em `config/game.cfg` e autoteste com 22 casos.

**Decisões:**
- Objeto raro fica cinza na pilha e só aparece dourado depois de limpo (o design fala em raros "escondidos").
- Objeto na prateleira errada fica na mão com um aviso, como pedia o prompt da semana 1. O design diz "volta para a pilha"; ainda aberto.
- Objeto solto no chão fica parado, sem física dinâmica.
- Pilha desenhada com 1 MultiMesh por forma; cada objeto tem só um `StaticBody3D` para a mira.
- Estado do jogo centralizado no autoload `GameState`; o jogador só faz pedidos com o id dele (preparação para o coop).
- Som de encaixe provisório, gerado em código, até existir arte sonora.
- Regras do projeto registradas no `CLAUDE.md`: commits em inglês sem marca d'água, comentários só com o porquê, validar os testes antes de entregar.

**Medições:** ~1.450 FPS sem vsync numa RTX 4070, olhando a pilha inteira.

**Commits:**

| Hash | O quê |
|---|---|
| `18b18f0` | Esqueleto: project.godot, config e README |
| `68c7855` | Jogador em primeira pessoa e sala |
| `990a284` | Estado central, regras puras e autoteste |
| `6df951a` | Pilha de 5.000 objetos com MultiMesh e HUD com FPS |
| `e2c1901` | Pegar com E e soltar no chão |
| `f01fd8f` | Prateleiras com encaixe animado e moedas |
| `28d61e5` | Bancada de limpeza e correção de cor nas prateleiras |
| `9965856` | project.godot no formato do editor e arquivos .uid |
| `9d9ee08` | Som provisório de encaixe |
