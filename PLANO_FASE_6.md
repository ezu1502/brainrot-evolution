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
- **Etapa 0 aprovada (11/12/2026), quadro 19 do canvas.** Sobre cada pedestal,
  só para o jogador: nome (único lugar onde aparece), base (`+N / click`) e
  estado: EQUIPPED, OWNED (toque E), preço dourado (segure E) ou cinza (faltam
  troféus); todos mostram o preço, já que se pode pular. Botão E nativo do
  Roblox (ProximityPrompt): "Hold to Buy" (1 s) e "Equip". **Comprar já
  equipa.** Faixa ao comprar: **"Unlocked <nome>!"** (ex.: "Unlocked Tung Tung
  Sahur!") com `+N / click` embaixo.
- Compra com Robux: Phase 9. Nomes: lista do usuário. Modelos 3D: fase posterior.

### Etapa 1 concluída (11/12/2026)
- Os dados são **seções** (`meta`, `stats`, e uma por coleção no futuro). Uma
  mudança declara as seções que altera (`Stats.SECTIONS` = `{ "stats" }`, usado
  por todos os recursos): só elas são copiadas e conferidas; escrever, trocar,
  apagar ou criar outra seção **recusa a mudança inteira**. Sem declaração,
  tudo é copiado e conferido, como antes (o jeito seguro para mudanças raras).
- O cliente recebe os dados inteiros na primeira mensagem e a cada
  sincronização, e depois **só as seções que mudaram** (`Shared/net/StateDelta`),
  numeradas: uma fora de ordem não é aplicada e o cliente pede tudo de novo. O
  servidor continua a única fonte dos dados.
- O salvamento no DataStore não mudou; o formato salvo também não.
- Medido no Studio (30 jogadores × 30 mudanças/s, `tests/Support/DataCostBench`):

| Pets | Antes (CPU, envio por jogador) | Depois |
|---|---|---|
| 0 | 52 ms/s, 2,0 KB/s | 24 ms/s, 1,4 KB/s |
| 100 | 1.929 ms/s, 70 KB/s | 32 ms/s, 1,4 KB/s |
| 500 | não rodado (travaria o Studio) | 19 ms/s, 1,4 KB/s |

### Etapa 2 concluída (11/12/2026)
- `Balance.brainrots`: uma linha por Brainrot, na ordem dos pedestais (linha N =
  pedestal `Index` N): `id` permanente (`brainrot01`…; o nome mostrado fica em
  `Labels`), `base` e `price` (o Stage cujo Return Pad paga o preço).
- `shared/rules/Brainrots` e dados v6: `stats.brainrots = { owned, equipped? }`,
  migração 5 → 6. O clique = base do Brainrot equipado (sem nenhum:
  `click.power` = 1) × os multiplicadores.
- Números provisórios: bases 2, 5, 12, 30, 75, 180, 450, 1,1 mil, 2,7 mil,
  6,5 mil, 16 mil, 40 mil, 100 mil, 250 mil e 600 mil; preços de 16 (Stage 2) a
  87 milhões (Stage 35), cerca de 3× o anterior.

### Etapa 3 concluída (11/12/2026)
- `server/platform/WorldBrainrots`: lê os pedestais (`BrainrotPodium`, `Index`,
  peça `Prompt`) e põe em cada um dois botões E do Roblox: `BuyPrompt`
  ("Hold to Buy", segurar 1 s) e `EquipPrompt` ("Equip", toque). Avisa no
  início se um pedestal não bate com a tabela.
- `server/features/Brainrotting`: o servidor confere tudo de novo. Comprar:
  o Brainrot existe, não é seu, você está perto daquele pedestal (16 studs) e
  tem os troféus; desconta, marca como seu e **já equipa**, e avisa o cliente
  (`BrainrotUnlocked`). Equipar: é seu, não está equipado, está perto.
- O Roblox mostra só um botão por tecla no mesmo lugar (no primeiro teste só
  aparecia "Equip"). Por isso o cliente (`client/features/Brainrotting`)
  liga, só para si, o botão que serve: "Hold to Buy" (com nome e preço) se não
  é seu, "Equip" se é seu e não está equipado, nenhum no equipado. O servidor
  decide de qualquer jeito.

### Etapa 4 concluída (11/12/2026)
- Painel sobre cada pedestal, só para o jogador (`client/features/Brainrotting`):
  nome, `+N / click` e o estado (EQUIPPED verde, OWNED escuro, preço em azul
  quando dá para comprar ou cinza; o dourado escondia o ícone do troféu e foi
  trocado a pedido do usuário). Aprovada pelo usuário em 11/12/2026. Aparência em `Theme.brainrots`, textos em `Labels.brainrots`.
- Cor provisória (`shared/content/BrainrotLooks`, uma por Brainrot): a figura
  do pedestal ganha a cor quando o Brainrot é seu (cinza antes); o corpo do
  jogador ganha a cor do equipado, pintado pelo servidor a cada 0,5 s (todos
  veem). Roupas do avatar cobrem a cor onde houver.
- Faixa "Unlocked <nome>!" com `+N / click` ao comprar (`Banner`).

### Etapa 5 (11/12/2026)
- Combinado com o usuário: ordem, bases, preços e ids ficam como estão; ele
  mandou os 15 nomes na ordem dos pedestais (de Trippi Troppi a Bombardiro
  Crocodillo), postos em `Labels.brainrots.names`.
- [CATALOGO.md](CATALOGO.md) começado, com a tabela dos Brainrots.

## 2. Etapas

| Etapa | Entrega | O usuário confere |
|---|---|---|
| 0 | Desenho no canvas: painel sobre o pedestal (nome, base, preço ou estado), texto do botão E, aviso de compra | o desenho |
| 1 | Etapa de dados: o Power enviado à parte e só o que mudou; medição antes e depois | os números medidos |
| 2 | Regras e dados v6: tabela de Brainrots no `Balance`; quais o jogador tem e qual está equipado; clique = base × multiplicadores | testes |
| 3 | Servidor: comprar (segurar E) e equipar (E), com troféus e distância conferidos | testes |
| 4 | Na tela: painel de cada pedestal com o estado do jogador, texto do E, cor provisória | jogar |
| 5 | Documento de catálogos (lista de Brainrots, nomes provisórios) e números provisórios | revisar |
