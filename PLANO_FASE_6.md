# Phase 6 — Brainrots

Plano de 11/12/2026, com as respostas do usuário. Ler antes:
[CONTINUIDADE.md](CONTINUIDADE.md) (forma de trabalho) e a
[especificação](brainrot_evolution_scope.txt), seção 14 (Brainrots).

Cada etapa só começa com autorização, é testada, apresentada e só então vai para
um commit, também autorizado. Os números são provisórios e ficam em
`shared/config/Balance`, fáceis de alterar (decidem-se na fase final de números).

## 1. Decidido

- **O Brainrot troca a base do clique.** Hoje cada clique vale +1 (a base,
  `Balance.click.power`) × os multiplicadores. O Brainrot equipado passa a ser
  essa base: com um de base 2, cada clique (à mão, automático ou de bolha) vale
  +2 × os multiplicadores. **Base 1 é estar sem Brainrot**: o jogador começa
  sem nenhum, com a aparência normal, e os Brainrots começam na base 2
  (decisão do usuário, 11/12/2026). Os demais valores são provisórios (o "3" da
  especificação era só um exemplo).
- **Comprado com troféus**, uma vez; depois se equipa à vontade qualquer um que
  o jogador tenha. **Pode pular** um Brainrot, mas a progressão favorece não
  pular (cada um custa bem mais que o anterior).
- **Sobrevivem ao Rebirth.**
- **No pedestal, com E:** segurar E por 1 segundo para **comprar** (evita gastar
  sem querer); um toque para **equipar** um que já é seu.
- **Aparência provisória** até os modelos 3D (fase posterior): o corpo do
  jogador ganha a cor do Brainrot equipado; no pedestal, a figura neutra ganha
  a cor. **O nome do Brainrot só aparece em cima do pedestal dele.**
- **Números provisórios** (bases e preços ligados ao que os Stages pagam, no
  mesmo formato dos Upgrades), fáceis de mudar.
- **Sem atributos secundários** por ora; a tabela permite acrescentar depois.
- Compra com Robux: Phase 9. Nomes: lista do usuário. Modelos 3D: fase posterior.

## 2. Etapas

| Etapa | Entrega | O usuário confere |
|---|---|---|
| 0 | Desenho no canvas: painel sobre o pedestal (nome, base, preço ou estado), texto do botão E, aviso de compra | o desenho |
| 1 | Etapa de dados: o Power enviado à parte e só o que mudou; medição antes e depois | os números medidos |
| 2 | Regras e dados v6: tabela de Brainrots no `Balance`; quais o jogador tem e qual está equipado; clique = base × multiplicadores | testes |
| 3 | Servidor: comprar (segurar E) e equipar (E), com troféus e distância conferidos | testes |
| 4 | Na tela: painel de cada pedestal com o estado do jogador, texto do E, cor provisória | jogar |
| 5 | Documento de catálogos (lista de Brainrots, nomes provisórios) e números provisórios | revisar |
