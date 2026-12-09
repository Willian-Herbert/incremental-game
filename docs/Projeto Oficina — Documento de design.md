# Projeto Oficina — Documento de design

Dec 8, 2026 · @Willian

## Visão

Um jogo em primeira pessoa em que você restaura e organiza milhares de objetos quebrados, começando com as mãos e terminando com uma oficina automatizada que faz o trabalho por você.

"Projeto Oficina" é um nome provisório. O tema (museu, brinquedos, vitrais, discos ou outro) fica para depois do protótipo: primeiro provamos que a mecânica é divertida com formas simples.

### Pilares

1. **Pegar e guardar é gostoso.** Cada objeto encaixa no lugar com som e animação curta. Se isso não for bom, nada mais importa.
2. **Progresso visível.** A pilha encolhe, as prateleiras enchem e a oficina cresce na frente do jogador.
3. **Da mão à máquina.** O jogador começa fazendo tudo e termina projetando uma linha que restaura e classifica sozinha. Essa é a diferença para Librarian e DinoBones, que só dão poderes mágicos.
4. **Curto e com fim.** Entre 3 e 5 horas, um final claro e um modo extra para quem quiser continuar.

### Decisões já tomadas

| Item | Decisão |
| --- | --- |
| Engine | Godot 4, GDScript |
| Visual | 3D low-poly, primeira pessoa |
| Jogadores | Coop online para até 4 jogadores, planejado desde o início; o protótipo começa com um jogador |
| Arte no protótipo | Formas primitivas e pacotes grátis (Kenney); sem arte gerada por IA |
| Preço-alvo | US$ 5 a 7 |
| Plataforma | Steam (PC), com demo grátis antes do lançamento |

## Referências

Os jogos de organizar fazem sucesso com milhares de objetos e um prazer tátil; os de automação, com a sensação de poder crescente. Nenhum dos que encontramos junta os dois de verdade.

| Jogo | O que copiar | O que evitar |
| --- | --- | --- |
| Librarian: Tidy Up the Arcane Library | Milhares de itens, cada seção completa dá recompensa, preço baixo | Começo lento e tedioso, física de pilhas bugada, arte com IA criticada, pouca rejogabilidade, travamentos |
| DinoBones: Tidy Up the Museum | Identificar a peça certa, não só carregar; resultado visual (o esqueleto montado) | Ser só mais um "Tidy Up" manual e finito |
| Moon Sweepers | Premissa de uma frase, da escova de dentes à máquina, progresso visível no mundo | Fim de jogo fraco |
| Find The Needle | Busca misturada com fábrica e automação | Entrar como cópia de um tema que já viralizou |

Regra prática: o primeiro poder ou máquina aparece nos primeiros 10 minutos, para o jogo nunca começar tedioso.

## Ciclo de jogo

O ciclo é: pegar um objeto da pilha, restaurar, guardar no lugar certo, receber moedas e comprar algo que acelera o próximo ciclo. Cada fase troca uma etapa manual por uma máquina.

&#91;embedded content: ciclo principal · 5 etapas\]

No começo o jogador faz as cinco etapas à mão; no fim, a lavadora, a esteira, o classificador e o braço robótico fazem quase tudo.

### Fases

1. **Mão (0 a 15 min).** O jogador pega um objeto sujo, limpa na bancada segurando um botão e guarda na prateleira da categoria. Aprende as categorias e ganha as primeiras moedas.
2. **Ferramentas (15 a 60 min).** Upgrades do próprio jogador: carregar mais itens, limpar mais rápido, destacar a prateleira certa, puxar objetos de longe.
3. **Automação (1 a 3 h).** O jogador compra e posiciona máquinas: lavadora, esteira, classificador e braço robótico. A meta passa a ser montar uma linha que funcione sozinha.
4. **Final (3 a 5 h).** A pilha zera, todas as seções ficam completas e o último objeto raro é revelado. Depois: modo infinito com pilhas novas ou contra-relógio com ranking da Steam.

### Recompensas que mantêm o ritmo

- Moedas por objeto guardado no lugar certo.
- Bônus ao completar uma seção de prateleira, com efeito visual e sonoro.
- Objetos raros (dourados) escondidos na pilha, que valem muito mais e liberam itens especiais.

## Objetos, máquinas e upgrades

O protótipo usa 5 categorias de objeto e 5 máquinas. É o mínimo para testar o ciclo inteiro; o resto entra só se o protótipo for aprovado.

### Objetos (protótipo)

| Categoria | Forma provisória | Cor da prateleira |
| --- | --- | --- |
| A | Cubo | Vermelho |
| B | Esfera | Azul |
| C | Cilindro | Verde |
| D | Cone | Amarelo |
| E | Toro (rosquinha) | Roxo |

Cada objeto tem dois estados: **sujo** (cinza, manchado) e **restaurado** (cor da categoria). Cerca de 1 em 200 é **raro** (dourado). A pilha de teste começa com 5.000 objetos.

### Estações e máquinas

| Máquina | O que faz | Fase |
| --- | --- | --- |
| Bancada de limpeza | Restaura um objeto enquanto o jogador segura o botão | Mão |
| Lavadora automática | Restaura sozinha os objetos colocados nela | Automação |
| Esteira | Leva objetos de um ponto a outro em linha reta, encaixada na grade | Automação |
| Classificador | Desvia cada objeto para a saída da sua categoria | Automação |
| Braço robótico | Pega objetos da pilha e coloca na esteira | Automação |

Máquinas são colocadas numa grade no chão, com pré-visualização transparente antes de confirmar.

### Upgrades do jogador

- Carregar mais objetos de uma vez (1 → 3 → 5 → 10).
- Limpar mais rápido na bancada.
- Destacar a prateleira certa do objeto na mão.
- Ímã: puxar objetos próximos para as mãos.
- Andar mais rápido.

## Economia inicial

Todos os valores são provisórios e devem ficar num arquivo de configuração, para ajustar sem mexer no código. A meta: a primeira compra em até 2 minutos e a primeira máquina em até 15.

### Ganhos

| Evento | Moedas |
| --- | --- |
| Objeto comum guardado no lugar certo | 1 |
| Objeto raro guardado no lugar certo | 50 |
| Seção de prateleira completa (100 objetos) | 25 |
| Objeto guardado no lugar errado | 0 (volta para a pilha) |

### Custos

| Item | Primeiro nível | Crescimento por nível |
| --- | --- | --- |
| Carregar mais objetos | 10 | × 1,6 |
| Limpar mais rápido | 15 | × 1,6 |
| Destacar prateleira | 40 | único |
| Lavadora automática | 120 | × 1,8 por unidade |
| Esteira (por segmento) | 5 | fixo |
| Classificador | 200 | × 1,8 por unidade |
| Braço robótico | 350 | × 1,8 por unidade |

Custo do nível n:

```latex
\text{custo}_n = \text{base} \times \text{crescimento}^{\,n}
```

O balanceamento real só sai jogando. Registre no protótipo quanto tempo leva até cada compra e ajuste os números até as metas acima baterem.

## Protótipo de 2 semanas

O protótipo responde a duas perguntas: pegar e guardar é gostoso, e ver a primeira máquina trabalhar dá vontade de comprar a próxima? Tudo com formas primitivas, em uma sala só.

### Semana 1: pegar, limpar, guardar

- [ ] Projeto Godot criado, com controle em primeira pessoa (andar, olhar, pular)
- [ ] Mirar num objeto e pegar; soltar no chão ou guardar
- [ ] Pilha de 5.000 objetos gerada no chão, rodando a 60 FPS (teste de desempenho)
- [ ] Prateleiras por categoria, com encaixe animado e som
- [ ] Bancada de limpeza: segurar o botão para restaurar
- [ ] Moedas, HUD simples e contador de objetos restantes

### Semana 2: da mão à máquina

- [ ] Loja com os upgrades do jogador
- [ ] Colocação de máquinas na grade, com pré-visualização
- [ ] Lavadora, esteira, classificador e braço robótico
- [ ] Objetos raros e bônus de seção completa
- [ ] Salvar e carregar o progresso
- [ ] Gravar um clipe de 15 segundos: pilha enorme, depois a linha automatizada funcionando

### Critérios para seguir em frente

- Você mesmo joga 30 minutos seguidos sem ser por obrigação.
- Pelo menos 5 pessoas testam e a maioria quer continuar depois de 20 minutos.
- O clipe postado gera comentários pedindo o jogo. Defina antes a meta de visualizações.

Se falhar, mude a mecânica ou o tema antes de investir em arte.

## Fora de escopo e riscos

### Fora do protótipo

- Coop online (entra depois de o ciclo com um jogador ser aprovado)
- Arte final, música e história
- Mais de uma sala ou fase
- Construção livre de máquinas (só grade)
- Conquistas, ranking e integração com a Steam

### Riscos técnicos

| Risco | Como contornar |
| --- | --- |
| Pegar e guardar sem graça ou bugado | Sem física ao guardar: o objeto encaixa com uma animação curta. Física simples só no chão |
| Queda de desempenho com milhares de objetos | Objetos guardados ficam estáticos, sem física; desenhar cópias iguais de uma vez (MultiMesh). Medir na semana 1 |
| Construir em primeira pessoa fica confuso | Grade fixa, pré-visualização transparente, poucas máquinas |
| Esteiras e classificador com muitos objetos | Objetos na esteira andam por caminho fixo, sem física |
| Coop atrasa tudo ou obriga a refazer o código | Estado do jogo (objetos, prateleiras, moedas) num lugar central desde o início; rede só depois do ciclo solo aprovado; um jogador hospeda a partida, sem servidor dedicado |
| Escopo crescer sem fim | Nada entra fora desta lista antes de os critérios do protótipo serem cumpridos |

### Teste de tema (depois do protótipo)

A mesma mecânica pode virar museu, oficina de brinquedos, vitrais ou loja de discos trocando só a arte. Faça uma imagem ou um clipe curto de dois ou três temas, poste e veja qual gera mais reação. Critério extra: um tema que você goste de olhar por meses e que dê um "antes e depois" bonito.

## Prompt para o Claude Code

Copie o bloco abaixo e cole no Claude Code, dentro de uma pasta vazia onde o projeto vai morar. Ele cobre só a semana 1; a semana 2 vem num segundo pedido, depois que você testar.

```text
Quero começar um protótipo de jogo em Godot 4 (versão estável mais recente) usando GDScript. Sou desenvolvedor Python e nunca usei Godot, então explique brevemente as convenções da engine quando forem importantes.

O JOGO
Jogo 3D low-poly em primeira pessoa. O jogador restaura e organiza milhares de objetos: pega um objeto sujo de uma pilha, limpa numa bancada e guarda na prateleira da categoria certa, ganhando moedas. Mais tarde (fora deste pedido) ele compra máquinas que automatizam isso. O tema ainda não foi escolhido: use apenas formas primitivas e cores.

ESCOPO DESTE PEDIDO (semana 1) — faça só isto:
1. Estrutura do projeto: project.godot, pastas scenes/, scripts/, config/ e um README explicando como abrir e rodar.
2. Controle em primeira pessoa: andar (WASD), olhar com o mouse, pular, mouse capturado (Esc libera).
3. Pegar e guardar: mirar num objeto (raycast do centro da tela), tecla E pega; o objeto vai para a mão. Mirando numa prateleira, E guarda: o objeto encaixa na próxima vaga livre com uma animação curta (tween), SEM física. Mirando no chão, solta.
4. Objetos: 5 categorias (cubo, esfera, cilindro, cone, toro), cada uma com sua cor. Estado "sujo" (cinza) e "restaurado" (cor da categoria). Cerca de 1 em 200 é raro (dourado).
5. Pilha: gerar 5.000 objetos sujos amontoados no chão de uma sala grande. Precisa rodar a 60 FPS num PC comum: objetos da pilha não devem usar física completa (use corpos estáticos ou dormindo, e considere MultiMesh para o que está guardado). Mostre o FPS na tela.
6. Prateleiras: uma por categoria, com vagas em grade e a cor da categoria. Só aceita objeto restaurado da categoria certa; o contrário dá um aviso na tela.
7. Bancada de limpeza: com um objeto sujo na mão, mirar na bancada e segurar E por 1,5 s restaura o objeto (barra de progresso).
8. Moedas e HUD: comum guardado = 1 moeda, raro = 50; contador de moedas e de objetos restantes na pilha.
9. Valores de jogo (tempos, moedas, quantidade de objetos, chance de raro) num único arquivo em config/, fácil de editar.

FORA DE ESCOPO: loja, upgrades, máquinas, esteiras, salvar, menus, som final, arte final, multijogador.

COMO TRABALHAR
- Antes de começar, me mostre um plano curto (cenas, scripts e o que cada um faz) e espere minha confirmação.
- Mantenha o código simples e legível; nada de abstrações para o futuro.
- O jogo terá coop online para até 4 jogadores mais tarde. Não implemente rede agora, mas mantenha o estado do jogo (objetos, prateleiras, moedas) num nó central, e não espalhado no controle do jogador, para ser fácil sincronizar depois.
- Se o executável do Godot estiver disponível no terminal, valide o projeto em modo headless e corrija erros. Se não estiver, diga exatamente o que eu devo testar no editor.
- Inclua um script de autoteste simples (asserts) para a lógica que não depende de tela: regra de qual prateleira aceita qual objeto, cálculo de moedas e sorteio de raros.
- Inicialize um repositório git e faça commits pequenos por etapa.
- No fim, liste o que foi feito, o que ficou faltando e os riscos de desempenho que você percebeu.
```
