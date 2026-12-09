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
- [x] Cortar chamadas de desenho dos corredores (tábuas fundidas em 1 malha por seção): 1.049 para 250
- [ ] Medir FPS num PC comum ou com placa integrada
- [ ] Sombras do sol custam ~1,9 milhão de triângulos: decidir se vale 2 cascatas e 50 m de alcance (ver PROGRESS)
- [ ] Decidir o que acontece com objeto na prateleira errada: aviso (atual) ou volta para a pilha (design)
- [x] Decidir a capacidade das prateleiras: seções de 200 vagas, até 6 por corredor (semana 2)

## Semana 2: da mão à máquina (concluída no código)

- [x] Loja com os upgrades do jogador (carregar mais, limpar mais rápido, destacar prateleira, ímã, andar mais rápido)
- [x] Colocação de máquinas na grade, com pré-visualização transparente
- [x] Lavadora automática, esteira, classificador e braço robótico (mais a caixa)
- [x] Bônus de seção completa (200 objetos = 50 moedas, valor em `config/game.cfg`)
- [x] Salvar e carregar o progresso
- [x] Registrar o tempo até cada compra (`user://timings.csv`)
- [x] Zonas com cercas que afundam, corredores que crescem em seções, auxiliares que guardam
- [ ] Balancear com tempos reais: jogar, olhar `user://timings.csv` e comparar com as metas (primeira compra em até 2 min, primeira máquina em até 15 min); ajustar `[costs]` e `[economy]`
- [ ] Gravar um clipe de 15 segundos: pilha enorme, depois a linha automatizada funcionando

## Surgiu na semana 2

Próximos passos (menores, aceitos na revisão final):

- [x] Levar o alcance do braço (1,5 m) e a folga da pilha (0,5 m), hoje em `factory.gd`, para o `config/game.cfg`
- [ ] Medir o custo de refazer a malha de navegação a cada colocação de máquina
- [ ] Colocação de máquinas ignora jogador ou auxiliar em pé na célula
- [ ] A placa de seção é um obstáculo físico no corredor
- [ ] Objetos restaurados na mão vão para um anel a `pile_radius + 1` que pode cair na faixa do braço
- [ ] Validação do save sem consistência entre lugares nem checagem de `NaN`
- [x] Auxiliares nascem perto do terminal, em (-12,5, 0, 15)


- [ ] Desempenho: juntar as tábuas dos corredores (21 `MeshInstance3D` por seção) numa malha só; avaliar desligar sombras; medir em PC fraco
- [ ] Save: cópia de segurança antes de sobrescrever um arquivo inválido, conferir consistência entre lugares e valores `NaN`/negativos, avisar uma vez só se o salvamento falhar (feito), impedir fechar se o save ao fechar falhar
- [x] Colocação de máquinas: fantasma escondido sem alvo, botão "Posicionar", mensagem de célula ocupada vinda de `Factory.can_place` e só quando muda (centralizar na tela segue em aberto)
- [x] Objetos nas máquinas: mais baixos sobre a esteira, lavadora e caixa translúcidas, capacidade de 5.000 por categoria
- [ ] Auxiliares: nascer perto do terminal, respeitar paredes na chegada; carregar vários objetos por viagem é uma opção futura (a chave `[helpers] carry` foi removida do config por não ser lida)
- [ ] Destaque do corredor ao comprar o upgrade com objeto na mão; bônus de seção (brilho e som) só quando o objeto encaixar (bônus feito; o destaque do corredor segue em aberto)
- [ ] Testes que faltam: desenho dos corredores a partir de estado carregado, cena de zonas, entradas recusadas pela lavadora e pela esteira, objetos no chão ao carregar

## Critérios para seguir em frente

- Jogar 30 minutos seguidos sem ser por obrigação.
- Pelo menos 5 pessoas testam e a maioria quer continuar depois de 20 minutos.
- O clipe gera comentários pedindo o jogo (definir antes a meta de visualizações).

## Depois do protótipo (só se os critérios forem cumpridos)

- Coop online para até 4 jogadores (um jogador hospeda; o estado já está centralizado no `GameState`)
- Teste de tema (museu, brinquedos, vitrais, discos)
- Arte final, música e história
- Modo infinito ou contra o relógio
