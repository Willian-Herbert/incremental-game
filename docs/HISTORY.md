# Histórico

Registro do que foi feito, por data, com as decisões tomadas. O mais recente fica no topo.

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
