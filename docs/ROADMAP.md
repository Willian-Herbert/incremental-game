# Roadmap

O que falta fazer, em ordem. Baseado no [documento de design](Projeto%20Oficina%20—%20Documento%20de%20design.md).
O estado atual está em [PROGRESS.md](PROGRESS.md).

## Semana 1: pegar, limpar, guardar (concluída)

- [x] Projeto Godot com controle em primeira pessoa (andar, olhar, pular)
- [x] Mirar num objeto e pegar; soltar no chão ou guardar
- [x] Pilha de 5.000 objetos rodando a 60 FPS (medido só numa RTX 4070)
- [x] Prateleiras por categoria, com encaixe animado e som (som provisório)
- [x] Bancada de limpeza: segurar o botão para restaurar
- [x] Moedas, HUD simples e contador de objetos restantes

## Antes da semana 2

- [ ] Teste manual no editor: movimento, sensibilidade do mouse, animação de encaixe, volume do som
- [ ] Medir FPS num PC comum ou com placa integrada
- [ ] Decidir o que acontece com objeto na prateleira errada: aviso (atual) ou volta para a pilha (design)
- [ ] Decidir a capacidade das prateleiras (100 vagas hoje, ~1.000 objetos por categoria)

## Semana 2: da mão à máquina

- [ ] Loja com os upgrades do jogador (carregar mais, limpar mais rápido, destacar prateleira, ímã, andar mais rápido)
- [ ] Colocação de máquinas na grade, com pré-visualização transparente
- [ ] Lavadora automática, esteira, classificador e braço robótico
- [ ] Bônus de seção completa (100 objetos = 25 moedas)
- [ ] Salvar e carregar o progresso
- [ ] Registrar o tempo até cada compra (metas: primeira compra em até 2 min, primeira máquina em até 15 min)
- [ ] Gravar um clipe de 15 segundos: pilha enorme, depois a linha automatizada funcionando

## Critérios para seguir em frente

- Jogar 30 minutos seguidos sem ser por obrigação.
- Pelo menos 5 pessoas testam e a maioria quer continuar depois de 20 minutos.
- O clipe gera comentários pedindo o jogo (definir antes a meta de visualizações).

## Depois do protótipo (só se os critérios forem cumpridos)

- Coop online para até 4 jogadores (um jogador hospeda; o estado já está centralizado no `GameState`)
- Teste de tema (museu, brinquedos, vitrais, discos)
- Arte final, música e história
- Modo infinito ou contra o relógio
