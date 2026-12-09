# Semana 2 — Da mão à máquina, com oficina expansível

Data: 2026-12-09 · Base: [documento de design](../../Projeto%20Oficina%20—%20Documento%20de%20design.md), [ROADMAP.md](../../ROADMAP.md), código da semana 1.

## Intenção

O protótipo precisa responder à segunda pergunta do documento: **ver a primeira máquina trabalhar dá vontade de comprar a próxima?** A semana 2 acrescenta a loja, os upgrades, as máquinas e salvar o jogo. Além disso, por pedido do Willian, entra uma **oficina que cresce**: o jogador compra área e prateleiras novas.

A expansão não é um enfeite: **o espaço vira o recurso que liga tudo.** O jogo começa apertado: a pilha, a bancada e 5 corredores com uma seção de 200 vagas cada. A decisão que se repete é *gastar em mais prateleira, em mais área ou em máquina?* As prateleiras enchem e pedem seções novas; as máquinas ocupam chão e pedem área nova. A sensação buscada é "minha oficina cresceu, e fui eu que fiz isso": cada compra muda o ambiente na frente do jogador.

## Objetivos

1. Loja com os 5 upgrades do jogador.
2. Sala dividida em zonas que se compram; ao comprar, a cerca afunda e libera a área.
3. Prateleiras que crescem por seção (+200 vagas) por categoria.
4. Bônus de seção completa (50 moedas, efeito visual e som).
5. Máquinas numa grade com pré-visualização: lavadora, esteira, classificador, braço robótico e caixa de coleta.
6. **Auxiliares:** robôs que andam, compráveis, que levam objetos das caixas de coleta até o corredor certo e guardam. Com máquinas e auxiliares, uma linha montada vai da pilha à prateleira sem o jogador.
7. Salvar e carregar o progresso.
8. Registrar o tempo até cada compra, para balancear.

## Não objetivos (fica para depois)

- Itens especiais liberados por raros e vitrine dos raros.
- Mais de uma sala, construção livre fora da grade e mover máquina (só remover com reembolso; ver abaixo).
- Coop, arte final, música, história, menus além do painel da loja.
- Modo infinito ou contra o relógio.

## Antiobjetivos (seria um fracasso mesmo funcionando)

- **Começo lento:** primeira compra depois de 2 minutos ou primeira máquina depois de 15 (metas do documento).
- **Física bugada em pilhas** (a crítica ao Librarian): nada de física dinâmica em objetos, nem nas esteiras.
- **Cair abaixo de 60 FPS** com a pilha cheia e a linha funcionando.
- **Construir confuso em primeira pessoa:** o jogador precisa ver onde a máquina vai e para que lado ela aponta antes de confirmar.

## Restrições (vêm da semana 1 e do CLAUDE.md)

- **Estado central.** Todo estado novo (compras, zonas, seções, máquinas, objetos nas máquinas e nas esteiras, upgrades) fica no estado central (`GameState` ou outro autoload ao lado dele). Toda mudança é um pedido com o id do jogador (`try_buy(player_id, ...)`, `try_place_machine(...)` etc.). **A simulação das máquinas roda na camada de estado, não nos nós visuais**, porque no coop só o host simula.
- **Valores em `config/game.cfg`:** custos, crescimento, tempos das máquinas, tamanho das zonas, bônus.
- **Fórmula de custo:** `custo_n = base × crescimento^n`, com n = quantas unidades ou níveis já foram comprados.
- **Lógica pura em `rules.gd`, com testes em `tests/self_test.gd`.**
- **Validação antes de entregar:** autoteste e cena principal em modo headless. Commits em inglês, sem marca d'água.
- **Desempenho:** pilha em MultiMesh e objetos em máquinas sem física; meta de 60 FPS.

## Abordagens consideradas para a expansão

| | Como funciona | Troca |
|---|---|---|
| **A) Zonas pré-desenhadas (escolhida)** | A sala é dividida em 3 zonas separadas por cercas. Comprar uma zona faz a cerca afundar. | Simples de fazer e balancear; cada zona pode ter um propósito. Menos liberdade que lotes. |
| B) Lotes numa grade | O jogador compra pedaços de 4×4 m. | Mais flexível, mas exige escolher o lote, preview e preço de cada um. Mais interface. |
| C) Só prateleiras extras | A sala não cresce. | Mais barato, mas perde a sensação de espaço crescendo. |

O Willian escolheu **A**.

## Decisões do design

Os itens marcados com *(escolha do Claude)* foram propostos sem discussão e podem ser revistos.

### Zonas
- A sala atual (40×40 m) é dividida em 3 zonas *(escolha do Claude: número, ordem e propósito)*:
  1. **Oficina** (inicial, aberta): pilha, bancada, terminal da loja e o começo das 5 prateleiras.
  2. **Depósito** (primeira compra de zona): espaço para as prateleiras crescerem além das primeiras seções.
  3. **Linha de produção** (segunda compra): chão livre para máquinas.
- A compra é feita no próprio mundo: cada cerca tem uma placa com nome e preço. Mirar e apertar E compra. A cerca afunda no chão com um tween e some. *(escolha do Claude)*
- As máquinas só podem ser colocadas em células da grade dentro de zonas compradas.
- Preços em `config/game.cfg`, com valores iniciais pensados para o Depósito antes da primeira máquina e a Linha de produção perto dela.

### Prateleiras por seção
- **Seção alta:** cada seção tem 10 colunas × 20 linhas = **200 vagas**, com cerca de 9 m de altura. Decisão do Willian, para que todos os ~5.000 objetos caibam na sala atual de 40×40 m. Guardar não exige alcançar a vaga: basta mirar em qualquer ponto da prateleira.
- **Capacidade:** cada corredor aceita até 6 seções (1.200 vagas, ~27 m), o suficiente para os ~1.000 objetos sorteados de cada categoria com folga. *(escolha do Claude)*
- **Cada categoria vira um corredor.** As prateleiras ficam perpendiculares à parede do fundo, uma fileira por categoria, e cada seção nova (+200 vagas) se acrescenta ao fim do corredor. *(escolha do Claude)* Isso evita o problema de 5 prateleiras lado a lado crescendo uma por cima da outra.
- **Ponta fixa e ponta que cresce** *(escolha do Claude)*: o corredor começa no lado da Oficina, com a **entrada fixa** (onde os auxiliares entregam), e cresce em direção ao fundo da sala. A placa de compra fica na ponta que cresce. Assim o caminho dos auxiliares não muda quando o corredor aumenta. As células da grade ocupadas pelo crescimento de cada corredor ficam reservadas e não aceitam máquinas.
- O corredor começa com 1 seção dentro da Oficina. As seções seguintes precisam do Depósito comprado, porque o corredor entra nele.
- A compra também é no mundo: uma placa no fim de cada corredor mostra "+200 vagas — X moedas". Mirar e apertar E compra. O custo segue a fórmula por categoria.
- O encaixe continua igual: próxima vaga livre, tween e som, sem física.

### Bônus de seção completa
- Quando a última vaga de uma seção (200) é preenchida: +50 moedas (configurável; mesma taxa dos 25 a cada 100 do documento original) *(escolha do Claude)*, a seção brilha por alguns segundos e toca um som diferente do encaixe comum.

### Loja e upgrades
- Um **terminal físico** na Oficina. Mirar e apertar E abre um painel simples (o mouse é liberado), com a lista de itens, o preço e um botão de compra para cada um. Esc fecha. *(escolha do Claude: terminal, não tecla de menu)*
- No terminal ficam os upgrades, as máquinas e os auxiliares. Zonas e seções são compradas nas placas do mundo.
- **Os upgrades são da oficina, não de cada jogador** (decisão do Willian): quem compra melhora todos os jogadores. Os níveis ficam no estado central como valores globais, assim como as moedas. A contagem de preço também é global.
- Upgrades (custos do documento):
  - **Carregar mais:** 1 → 3 → 5 → 10 objetos. A mão vira uma pilha. Na prateleira, E guarda todos os objetos aceitos e os outros ficam na mão. Na bancada, segurar E limpa os sujos um depois do outro. *(escolha do Claude)*
  - **Limpar mais rápido:** cada nível reduz o tempo da bancada por um fator configurável.
  - **Destacar prateleira** (compra única): o corredor da categoria do objeto de cima da mão fica iluminado.
  - **Ímã:** segurar E mirando na pilha puxa objetos sozinho, um a cada intervalo configurável, até encher a mão. *(escolha do Claude: é a interpretação de "puxar objetos próximos")*
  - **Andar mais rápido:** cada nível multiplica a velocidade por um fator configurável.

### Máquinas
- **Grade no chão**, com o tamanho da célula decidido pelo construtor. Cada máquina ocupa 1 célula. *(escolha do Claude)*
- **Colocação:** comprar no terminal entra no modo de colocação. Uma cópia transparente segue a célula mirada, verde se pode e vermelha se não pode, com uma seta mostrando a direção. R gira 90°, E confirma e Esc cancela e devolve o dinheiro.
- **Remover:** mirar numa máquina e apertar X remove e devolve o valor pago por ela. A contagem usada no preço da próxima unidade diminui em 1, então "mover" (remover e colocar de novo) não encarece nada. Objetos que estavam dentro da máquina voltam para o chão ao lado. *(escolha do Claude)*
- **Objetos nas máquinas** andam por caminhos fixos, sem física. O estado de cada objeto ganha onde ele está (máquina ou célula e progresso no caminho), no estado central.
- Comportamento de cada uma:
  - **Esteira:** leva o objeto da entrada para a saída da célula, na direção dela. Se a próxima célula estiver ocupada ou não aceitar, o objeto para e espera (a fila acumula).
  - **Lavadora:** recebe objetos pela entrada (de uma esteira ou colocados pelo jogador com E), restaura depois de um tempo configurável e solta pela saída. Tem capacidade configurável.
  - **Classificador:** tem um filtro de 1 categoria, trocado com E mirando nele. Objetos da categoria saem pelo lado e os outros seguem reto. Para separar as 5 categorias, o jogador encadeia classificadores. *(escolha do Claude, mais simples que uma máquina com 5 saídas)*
  - **Braço robótico:** a cada intervalo, pega um objeto da pilha e põe na célula da frente. Ele funciona se estiver colocado encostado na borda da pilha e trata a pilha como uma fonte só: tira o objeto mais alto ou mais próximo, de qualquer lugar da pilha. *(escolha do Claude)* Sem isso, a linha pararia sozinha quando acabassem os objetos ao alcance, e a automação nunca esvaziaria a pilha. Os objetos saem da pilha como se o jogador tivesse pegado (o contador da pilha diminui).
  - **Caixa de coleta:** recebe objetos de uma esteira (ou do jogador, com E) e guarda até uma capacidade configurável. Cheia, ela para de aceitar e a esteira atrás dela acumula.
- **A esteira nunca guarda sozinha** (decisão do Willian). Sem caixa ou auxiliar, a esteira acumula na ponta e a linha para quando enche, sem perder objetos.

### Auxiliares (robôs que andam)
- **Decisão do Willian:** guardar automaticamente é uma compra própria, feita por um robô que anda, e não uma função da esteira.
- Comprados no terminal com a fórmula de custo (base e crescimento no config). Aparecem perto do terminal. X mirando num auxiliar remove e devolve o valor pago, como as máquinas.
- **Ciclo:** parado, procura uma caixa de coleta com um objeto que possa ser guardado (limpo, com vaga no corredor da categoria). Anda até a caixa, pega, anda até a entrada fixa do corredor da categoria, guarda (com tween, som e moedas como o jogador) e recomeça.
- **Carrega 1 objeto por vez** (configurável). *(escolha do Claude)* O tempo de caminhada é o gargalo de propósito: dá motivo para comprar mais auxiliares ou pôr caixas mais perto dos corredores, usando classificadores para separar por categoria.
- **Objetos que ele não pega:** sujos e de corredor cheio ficam na caixa e geram um aviso no HUD ("caixa com objeto sujo", "corredor cheio"). *(escolha do Claude)*
- **Escolha de trabalho:** vai à caixa com trabalho mais próxima. Dois auxiliares nunca vão buscar o mesmo objeto: o objeto fica reservado para quem o escolheu. *(escolha do Claude)*
- **Movimento:** usa a navegação nativa do Godot (`NavigationAgent3D`) no chão das zonas compradas, desviando de prateleiras, máquinas e cercas. Atravessa o jogador e outros auxiliares, para não travar ninguém. A navegação é refeita quando uma zona é comprada ou uma máquina é colocada ou removida. *(escolha do Claude)*
- **Estado central:** a posição de cada auxiliar, o que carrega, o objeto reservado e o destino ficam no estado central. As decisões (qual objeto, guardar, pagar) são pedidos ao estado, como os do jogador. No coop, só o host calcula o caminho.

### Salvar
- O estado central inteiro vai para `user://save.json`: objetos, prateleiras e seções, zonas, upgrades, máquinas, objetos em máquinas e moedas.
- Salvamento automático a cada 30 s e ao fechar o jogo. Carrega sozinho ao abrir, se existir. O terminal tem um botão "Novo jogo" com confirmação. *(escolha do Claude)*
- Fica por último na ordem. Se a semana apertar, passa para a semana 3, porque é o item que menos afeta a pergunta do protótipo.

### Registro de tempo
- Cada compra grava uma linha em `user://timings.csv` com o tempo de jogo, o item e o custo, para conferir as metas de 2 e 15 minutos.

## O que fica com o construtor

- Coordenadas exatas das zonas, dos corredores, do terminal e das cercas, e o redesenho da sala para caber tudo (a pilha pode mudar de lugar).
- Tamanho da célula da grade e como desenhar os objetos nas esteiras (MultiMesh ou nós), desde que a meta de FPS se mantenha.
- Valores iniciais de custos e tempos que não estão no documento de design (zonas, seções, tempos das máquinas, fatores dos upgrades). Ajustar depois jogando.
- Visual do painel da loja, das placas e do brilho de seção completa.
- Como dividir o estado novo entre `GameState` e outros autoloads, desde que continue central e com pedidos por id de jogador.

## Pendências herdadas

- Prateleira errada: hoje dá um aviso e o objeto fica na mão. O documento original diz "volta para a pilha". Fica como está até o Willian decidir.
- Medir FPS num PC comum continua pendente da semana 1.
