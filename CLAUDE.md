# Projeto Oficina

Protótipo em Godot 4.7 + GDScript. Design em `docs/Projeto Oficina — Documento de design.md`; como rodar e estrutura no `README.md`.

## Regras

### Commits
- Mensagens em inglês.
- Título curto. Quando o commit faz muitas coisas e precisa ser documentado, adicione uma descrição depois de uma linha em branco.
- Sem marca d'água do Claude: nada de `Co-Authored-By: Claude`, "Generated with Claude Code" ou parecidos.

### Comentários
- Só quando necessário: explique o porquê, nunca o que o código faz.

### Antes de qualquer entrega
Rode todas as validações e só entregue se passarem:

```powershell
& "$HOME\Desktop\Godot_v4.7.2-stable_win64.exe" --headless --path . --script tests/self_test.gd
& "$HOME\Desktop\Godot_v4.7.2-stable_win64.exe" --headless --path . --quit-after 60
```

O primeiro é o autoteste (tem que sair com código 0). O segundo roda a cena principal e não pode imprimir `SCRIPT ERROR` nem `ERROR`.

### Documentação de progresso
Ao terminar uma entrega, atualize em `docs/`:
- `PROGRESS.md`: estado atual (funcionalidades, validação, problemas conhecidos).
- `ROADMAP.md`: marque o que foi concluído e acrescente o que surgiu.
- `HISTORY.md`: uma entrada nova no topo com data, o que foi feito, decisões e commits.

## Arquitetura
- Todo o estado do jogo (objetos, prateleiras, mãos, moedas) fica em `scripts/game_state.gd` (autoload `GameState`), por causa do coop futuro. Os outros nós só leem o estado e fazem pedidos com o id do jogador.
- Regras puras ficam em `scripts/rules.gd` e têm teste em `tests/self_test.gd`.
- Valores de jogo ficam em `config/game.cfg`, nunca soltos no código.
