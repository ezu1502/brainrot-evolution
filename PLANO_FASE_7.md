# Phase 7 — coleções aleatórias (pets, títulos, trails)

Plano de 11/12/2026, aprovado pelo usuário. **Fase concluída em
14/12/2026** (etapas 0 a 7; 616 de 616). Pendências para depois no fim do
histórico e no CONTINUIDADE.md. Ler
antes: [CONTINUIDADE.md](CONTINUIDADE.md), a
[especificação](brainrot_evolution_scope.txt) (seções 4, 5, 6, 18 e a adição
sobre Pet Requiem e Galaxy no fim) e o [catálogo](CATALOGO.md).

Cada etapa só começa com autorização. Números provisórios em `Balance`.

## 1. Decidido (11/12/2026)

### Geral
- **Ovos, rolagens de título e trails custam troféus.**
- **Clique = base do Brainrot × Rebirth × Pad × Global × Pets × Título ×
  Trail**: cada sistema multiplica os outros.
- **Nomes:** o usuário manda as listas de pets, títulos e trails; até lá,
  nomes provisórios ("Pet 1", "Title 1"...).
- **Poções ficam para outra fase:** não são guardáveis; são mini recompensas
  que o jogo dá de vez em quando.

### Pets
- **Pets equipados: de 1 a 5.** Começa com 1; o Upgrade **Pet Slots** (aba
  Upgrades, troféus) sobe até 5; 6 e 7 por Robux (Phase 9). Substitui o "2 a
  5 / 6 a 8" anterior da especificação.
- **Duplicatas existem** (cada ovo dá um pet novo); inventário com limite
  provisório; botão **Equip Best**. Fusão aleatória e troca entre jogadores:
  depois.
- **Vender em vez de excluir:** um pet vendido devolve **o preço do ovo de
  onde veio × um fator da raridade** (de 0 a 1).
- **Pet Requiem e Galaxy** (especificação): 5 pets iguais viram 1 **Requiem**
  (ocupa 1 slot, 3× o pet comum); 5 Requiems iguais viram 1 **Galaxy** (12×).
- **Ovos por mundo:** 3 ovos pagos com troféus, com 6 pets cada (um por
  raridade), nos 3 expositores do mapa; e 1 ou 2 ovos pagos com Robux, com pets
  ou chances melhores (Phase 9, com as regras do Roblox para itens aleatórios
  pagos: chances em % e PolicyService).
- **Aparência provisória:** bolinha colorida pela raridade seguindo o
  jogador; só os equipados aparecem. Modelos 3D numa fase posterior.
- **Sem atributos secundários** por ora.

### Títulos
- **Rolagem com preço fixo e barato**; muitos títulos, e a chance de um bom é
  baixa: o custo é rolar muitas vezes.
- **Sem duplicatas:** rolar um título que já é seu não muda nada.

### Sorteio e Luck (pets e títulos)
- A Luck multiplica as chances das raridades acima de Common.
- **A raridade mais alta tem prioridade:** se as chances, depois da Luck,
  passarem de 100%, quem perde é a raridade mais baixa primeiro (por exemplo,
  se Legendary + Epic já passam de 100%, Epic é cortada; Common fica com o que
  sobrar, possivelmente 0%).
- **A Luck não afeta Secret** (nem Title Luck nem Pet Luck): Secret fica
  sempre com a chance base.

### Trails
- Compradas com troféus, uma vez cada; uma equipada por vez. (Sem raridade:
  ver "Etapa 6: plano das trails", 12/12/2026.)

### Respostas de 11/12/2026 (segunda rodada)
- **Os pets equipados somam:** o bônus dos pets é a soma dos multiplicadores
  deles, e esse total multiplica o resto. O jeito de combinar fica numa linha
  do `Balance` (`sum` ou `product`), para trocar por multiplicação depois sem
  mexer no resto do código.
- **Requiem e Galaxy num totem do mundo, o "Pet Fuser"** (não um botão no
  inventário): 5 pets iguais (a mesma espécie) viram 1 Requiem; 5 Requiems
  iguais viram 1 Galaxy. Pets equipados também podem entrar.
- **Venda do Requiem e do Galaxy:** 5× e 25× a venda do pet normal.
- **Fator de venda por raridade (provisório):** Common 0,1; Rare 0,2; Epic
  0,35; Legendary 0,5; Mythic 0,75; Secret 1.
- **30 títulos e 6 trails provisórios** (mais títulos nas raridades comuns;
  uma trail por raridade), até as listas do usuário.

### Etapa 0 aprovada (11/12/2026)
- Desenhados no canvas só os quadros 20 (inventário de pets), 21 (ovo no
  expositor) e 22 (painel de títulos); abertura do ovo, Pet Fuser, título acima
  da cabeça e painel de trails ficaram descritos em texto (nota n13).
- **A raridade Secret é secreta:** não aparece no cartão do ovo (nem o pet nem
  a chance) nem no painel de títulos (sem chance, sem "???", fora da contagem
  da coleção) até o jogador ter um. **Atenção para a Phase 9:** ovos pagos com
  Robux precisam mostrar todas as chances (regra do Roblox para itens
  aleatórios pagos); isso vale só para eles, não para os ovos de troféus.

### Aviso de sorte grande (pedido em 11/12/2026)
- Quem tirar um pet ou um título **Mythic** ou **Secret** gera um aviso para
  **todos do servidor**, por exemplo "Ezu rolled a MYTHIC pet: Pet 5!" (nome de
  exibição do Roblox, sem filtro de texto). Uma faixa discreta no topo, na cor
  da raridade (mais chamativa no Secret); não usa o chat.
- **Cada jogador pode desligar** o aviso nas Settings: a escolha fica salva nos
  dados (começa ligada). O menu Settings ainda não existe: a opção é guardada
  agora e o interruptor entra quando o Settings for construído.
- **O aviso de um Secret é censurado** (decisão do usuário): mostra a
  raridade, mas não o nome ("Ezu rolled a SECRET pet: ?????!").
- Até existir o menu Settings, o aviso fica ligado para todos (confirmado).

### Auto Roll de títulos (pedido em 11/12/2026)
- O painel de títulos ganha a opção **Auto Roll**: rola 1 título a cada
  **0,8 s** (número no `Balance`) enquanto estiver ligada, pagando cada rolagem.
- Confirmado: quem roda é o servidor, como os auto-clickers (o cliente só liga
  e desliga); para sozinho quando faltam troféus; continua com o painel
  fechado; volta desligado a cada entrada no jogo.

### Etapa 1 concluída (11/12/2026)
- `Balance.rarities` (Common, Rare, Epic, Legendary, Mythic, Secret: fator de
  venda e se a Luck vale) e `shared/rules/Draw`: chances com Luck, a mais rara
  primeiro, Common com o resto, Secret fora da Luck; `pick` pelo número
  sorteado; `visible` esconde o Secret das telas.

### Etapa 2 pronta (11/12/2026)
- `Balance.pets`: modo de somar (`combine = "sum"`), inventário (100), fusão
  (5), níveis (normal ×1, Requiem ×3, Galaxy ×12), 18 pets provisórios (6 por
  ovo, um por raridade) e 3 ovos (preço = Stage 3, 14 e 26; chances base 60 /
  25 / 10 / 4 / 0,99 / 0,01). `shared/rules/Pets` com as regras.
- Dados v7: seção `pets` (`owned`, `equipped`, `next`) e seção `settings`
  (`announcements`, começa ligada).
- `server/platform/WorldEggs` (botão "Hold to Open" nos 3 expositores) e
  `server/features/Petting`: abrir ovo (perto, troféus, espaço; sorteio com a
  Pet Luck; equipa se houver slot), equipar, desequipar, Equip Best, vender e
  fundir (no Pet Fuser, que ainda não existe no mapa: até a etapa 3 a fusão é
  sempre recusada). Avisos de Mythic e Secret (nome do Secret escondido;
  respeita a escolha de cada um).
- Slots e Pet Luck: 1 e ×1 até os Upgrades da etapa 7.

### Etapa 3 concluída (11/12/2026)
- Totem **Pet Fuser** no gerador do mapa (`tools/mapbuild/blockout.luau`,
  `P.fuser`, tag `PetFuser`, peça `Prompt`), espelhando o totem de Feedback, no
  lado dos ovos. Validador 25/26 (a falha antiga e aceita do pedestal mais
  distante). Backup do mapa anterior em
  `brainrot-backups/mapa/2026-12-11_pre-pet-fuser`. Mapa salvo pelo usuário e
  publicado na Dev Test.
- Servidor: `WorldEggs.fuser` e o botão E "Fuse Pets" (o painel abre no
  cliente, na etapa 4); a fusão passa a valer perto do totem.

### Mudanças pedidas para a etapa 4 (11/12/2026)
- **Pet Fuser sem botão E:** chegando perto do totem, o painel do Fuser abre
  sozinho (mesmo estilo dos painéis de pets e títulos); afastando, fecha. O
  botão "Fuse Pets" sai.
- **Ovos:** perto de um expositor aparece um **popup pequeno**, que não cobre
  a tela, com os pets do ovo e as raridades; os pets que o jogador **ainda não
  tirou ficam censurados** ("???", sem spoiler). Botões **Open 1, Open 3 e Open
  10** (no lugar do "Hold to Open"); **Auto Hatch** é uma opção paga.
- Respostas (12/12/2026): o popup **mostra a chance em %** de cada pet (sem o
  Secret); **Auto Hatch funciona como o OP Auto** (de verdade, grátis só na Dev
  Test até a Phase 9; fora dela, preço em Robux e sem ação); **Open 3 e Open
  10** cobram 3× e 10× de uma vez, exigem espaço para todos e a abertura mostra
  os pets juntos numa grade.
- **Para depois (documentado):** talvez um pequeno desconto no Open 3 e no
  Open 10, para sair proporcionalmente mais barato. Decidir na fase de números.
- Para censurar os pets ainda não tirados, os dados guardam os pets que o
  jogador já teve (`pets.seen`); um pet vendido continua revelado.

### Etapa 4a pronta (12/12/2026): servidor
- Dados v8: `pets.seen` (todo pet já tido; a migração marca os que o jogador
  tem). Abrir 1, 3 ou 10 ovos (`OpenEgg`, `Balance.pets.opens`): preço × N,
  espaço para todos, `PetHatched` com a lista. Auto Hatch (`SetAutoHatch`,
  direito `autoHatch`, grátis só na Dev Test): um ovo a cada
  `autoHatchEvery` (1,5 s) perto do expositor; para sozinho se não conseguir
  abrir, ao sair do jogo ou com 0. Saíram os botões E dos ovos e do Fuser.

### Etapa 4b pronta (12/12/2026): na tela
- `client/state/PetsView` (inventário, fusões, cartão do ovo), `ui/PetsPanel`
  (painel PETS do botão da HUD e painel PET FUSER), `ui/EggCard` (cartão
  pequeno sobre o expositor, só perto: pets com cor e chance, "?" nos nunca
  tirados, sem Secret; Open 1/3/10; Auto Hatch, "R$" se não for seu),
  `ui/PetMoments` (revelação em grade e faixa de Mythic/Secret),
  `world/PetFollowers` (bolinhas na cor da raridade seguindo cada jogador; o
  servidor publica o atributo `PetLook`), `features/Petting` (cliente).
- O painel do Fuser abre sozinho perto do totem e fecha ao se afastar;
  fechado à mão, só reabre depois de sair e voltar.
- Ajustes do usuário (12/12/2026): o cartão do ovo ganhou uma faixa colorida
  no topo, como os painéis (uma cor por ovo, em `Theme.pets.eggHeaders`); só
  um cartão por vez, o do ovo mais próximo. (O cartão não aparecia de início:
  com o streaming, o expositor chegava antes das peças; agora espera por elas.)

### Para a próxima sessão (pedido em 12/12/2026)
- ~~O botão TELEPORT esconde o cartão do ovo.~~ **Feito (12/12/2026):** o
  TELEPORT virou um botão largo embaixo da grade do menu da esquerda (escolha do
  usuário), da largura das 2 colunas; o topo da tela ficou livre. Continua
  escondido durante a jornada. O painel do Stage e a barra do boss ficaram onde
  estavam (`HudLayout.stageTop`).
- ~~**Animação do ovo abrindo** antes da revelação.~~ **Feito (12/12/2026),
  aprovado pelo usuário:** o ovo aparece na cor do expositor, balança 6 vezes
  (cada vez mais rápido), incha e estoura num clarão; em Mythic e Secret o
  balanço é mais forte, dura mais e o clarão é maior e na cor da raridade.
  Open 3/10 mostram uma animação só e depois a grade. No Auto Hatch a versão é
  curta (0,45 s). Um clique pula direto para a revelação; uma abertura nova
  substitui a anterior. Os números ficam em `Theme.pets.hatch*`.
- ~~Testar no jogo o resto da 4b.~~ **Feito (12/12/2026):** o usuário testou
  inventário, Equip Best, vender, Fuser e bolinhas; tudo funcionou.

### Etapa 5a pronta (12/12/2026): títulos no servidor
- `Balance.titles` (provisório): rolagem a preço fixo, o que o Return Pad do
  Stage 2 paga; Auto Roll a cada 0,8 s; chance por raridade 70 / 20 / 7 / 2,5
  / 0,49 / 0,01 %, dividida igualmente entre os títulos daquela raridade; 30
  títulos (10 Common, 8 Rare, 6 Epic, 3 Legendary, 2 Mythic, 1 Secret),
  multiplicadores de ×1,05 a ×50. `shared/rules/Titles` com as regras.
- Dados v9: seção `titles` (`owned`, `equipped`); fica depois do Rebirth.
- `server/features/Titling`: rolar (troféus, sorteio com a Title Luck),
  equipar, desequipar, Auto Roll (o servidor roda, para sozinho sem troféus,
  desligado a cada entrada), avisos de Mythic e Secret (o Secret censurado).
  O título equipado multiplica o clique e é publicado no atributo `Title` de
  cada jogador, para todos desenharem acima da cabeça (etapa 5b).
- **Equipa sozinho (decisão do usuário, 12/12/2026):** um título novo melhor
  que o melhor que o jogador já tinha é equipado na hora (o primeiro também).
  Um título mais fraco escolhido à mão continua até sair um melhor que todos.
- Escolha minha, fácil de trocar: **só um título novo gera aviso**, para o
  Auto Roll não repetir a mesma notícia.
- Title Luck: ×1 até o Upgrade da etapa 7.

### Etapa 5b pronta (12/12/2026): títulos na tela
- `client/state/TitlesView`, `ui/TitlesPanel` (painel TITLES do quadro 22:
  título equipado e seu Power, chances por raridade sem o Secret, Title Luck,
  ROLL com o preço, Auto Roll ON/OFF, contagem da coleção),
  `world/TitleTags` (o título acima da cabeça de cada jogador, na cor da
  raridade; maior a partir de Legendary; o Secret colorido), `features/Titling`
  (cliente). Aviso de Mythic/Secret de título no mesmo estilo dos pets.
- **Duas abas (pedido do usuário, 12/12/2026):** MY TITLES (os seus, do mais
  forte ao mais fraco; clicar equipa, clicar no equipado tira) e **CATALOG**
  (todos os títulos; os que o jogador não tem aparecem "???", com raridade,
  multiplicador e chance; o Secret só depois de tê-lo, e nunca com chance).
- **Só "New best title" (decisão do usuário, 12/12/2026):** a faixa no topo
  aparece só quando o título novo é melhor que todos os do jogador (e por isso
  é equipado); com o Auto Roll, uma faixa por título novo seria demais. O
  resultado de cada rolagem aparece numa linha ao lado das abas.
- **Para depois (pedido do usuário):** uma animação para o roll.

### Etapa 6: plano das trails (12/12/2026, decisões do usuário)
- **Sem raridade:** trails são compradas, então o preço já diz o valor; a
  raridade fica para o que é sorteado (pets e títulos). Registrado na
  especificação (seção 18).
- **5 trails por mundo**, uma escada: cada uma um degrau maior que a anterior.
  Mundo novo = mais 5 linhas no `Balance` (cada linha diz o mundo e o Stage de
  referência). No painel, agrupadas por mundo (abas quando houver outros).
- **O preço é o ritmo, sem trava por Stage:** cada trail custa o que paga o
  Return Pad de um Stage de referência; no Mundo 1, Stages 7, 14, 21, 28 e 35
  (uma a cada cerca de 7 Stages). Dá para comprar em qualquer ordem.
- **A trail comprada já fica equipada** (como os Brainrots); uma por vez.
- **Trail especial** (no lugar do "Secret"): não se vende, fica escondida até
  o jogador ter; virá por roleta ou Robux em outra fase.
- Proposta provisória de bônus (Mundo 1): Power ×1.2, ×1.5, ×2, ×3, ×4.5;
  Title Luck ×1.05, ×1.12, ×1.25, ×1.4, ×1.6; especial ×5 e ×2. A Title Luck
  final é Upgrade × trail.
- Divisão: **6a** servidor (dados v10, comprar, equipar, tirar, bônus no
  clique e na Title Luck, atributo `Trail` para todos desenharem, testes) e
  **6b** tela (painel TRAILS, cabeçalho laranja, cartões com a cor da trail;
  o rastro atrás de cada personagem). Sem quadro novo no canvas.

### Etapa 6a pronta (12/12/2026): trails no servidor
- `Balance.trails` (5 do Mundo 1 nos preços dos Stages 7, 14, 21, 28 e 35, hoje
  168, 4,5K, 120K, 3,24M e 87,1M troféus; e a especial `special01`, sem preço),
  `shared/rules/Trails` com as regras.
- Dados v10: seção `trails` (`owned`, `equipped`); fica depois do Rebirth.
- `server/features/Trailing`: comprar (à venda, ainda não sua, com os
  troféus; já fica equipada; avisa com `TrailUnlocked`), equipar, tirar. A
  especial nunca é vendida, mas pode ser equipada quando for sua.
- A trail equipada multiplica o clique e a Title Luck (Upgrade × trail), e é
  publicada no atributo `Trail` de cada jogador, para todos desenharem (6b).

### Etapa 6b pronta (12/12/2026): trails na tela
- `client/state/TrailsView`, `ui/TrailsPanel` (painel TRAILS, cabeçalho
  laranja: a trail equipada e os bônus; cartões agrupados por mundo, depois as
  especiais que o jogador tem; cada cartão com as cores da trail, nome, "x1.2
  Power - x1.05 Title Luck" e um botão: BUY com o preço, cinza sem os troféus;
  EQUIP; ou EQUIPPED, que tira ao clicar), `world/TrailVisuals` (o rastro: um
  `Trail` do Roblox entre dois pontos no corpo de cada jogador, nas cores da
  trail; a especial em várias cores), `features/Trailing` (cliente) e a faixa
  "Unlocked trail: X!" ao comprar.
- Testado no jogo pelo usuário: funcionou.
- **Para depois (pedido do usuário, 12/12/2026):** o rastro está quase
  invisível; deixar mais visível (largura, brilho, transparência, duração),
  sem pressa. Os números ficam em `Theme.trails`.

### Etapa 7a pronta (13/12/2026): Upgrades da Phase 7
- Três linhas novas em `Balance.upgrades`, no painel de Upgrades entre Trophy
  Bonus e Global Multiplier (o painel é feito da tabela, então nada mais
  mudou nele):
  - **Equipped Pet Slots** (nome pedido pelo usuário em 13/12/2026, para não
    confundir com o inventário): de 1 a 5 pets equipados, 4 níveis; hoje 869,
    18,4K, 391K e 8,3M troféus. Os slots 6 e 7 virão por Robux (Phase 9).
  - **Pet Luck**: ×1 a ×3 em 40 níveis (+0,05 por nível); de 35 a 8,3M.
  - **Title Luck**: ×1 a ×3 em 40 níveis; de 22 a 3,24M. A trail equipada
    multiplica por cima.
- Todos ficam depois do Rebirth, como os outros Upgrades. Números
  provisórios.
- Testado pelo usuário: gostou do mecanismo.

### Power sempre inteiro (decisão do usuário, 13/12/2026)
- Pets, títulos e trails têm multiplicadores quebrados, e o Power passou a
  ganhar frações ("37.4"). O usuário não gostou; escolheu, entre três opções,
  o **Power inteiro com sobra**: cada ganho soma só a parte inteira e a fração
  fica guardada (`stats.powerCarry`, de 0 a 1) para o próximo; ×1.2 rende 1,
  1, 1, 1, 2, exato na média. Um lugar só faz isso (`Stats.addClicks`, via
  `Stats.clicksGain`), então vale para clique à mão, auto-clickers, pad e
  bolhas; a previsão do cliente usa a mesma conta.
- Dados v11: a migração deixa inteiro o Power de quem já tinha fração e guarda
  a fração como sobra. Registrado na especificação (seção 4).

### Etapa 7b: nomes dos pets (14/12/2026, decisões do usuário; não implementado)
- O usuário mandou 13 nomes de pets por raridade; eu completei os que
  faltavam no mesmo estilo (marcados com *). Os nomes próprios (Jonathan,
  Charles) são o humor absurdo do usuário e devem ser **raros**: não usar
  nome de gente em toda raridade.
- **Opção A escolhida:** dois Common por ovo (os 60% de Common divididos
  30/30), então cada ovo tem 7 pets e o jogo 21. São 3 linhas novas no
  `Balance` (pet19 a pet21); o resto do jogo já aceita.

| Ovo | Common | Rare | Epic | Legendary | Mythic | Secret |
|---|---|---|---|---|---|---|
| 1 | Tiny Ladybug, Cockroach | Sleepy Owl | Crazy Squirrel | Golden Hamster* | Wise Unicorn* | Glitched Duck* |
| 2 | Lazy Dog, Noisy Beetle | Quick Fox | Disco Frog* | Thunder Goat* | Cosmic Jellyfish* | Void Penguin* |
| 3 | Happy Lizard, Furious Pigeon | Grumpy Turtle* | Jonathan | Neon Snake | Curious Fairy | Charles |

- **Nomes guardados para depois** (o usuário gostou, 14/12/2026): **Gerald**
  e **Margaret**, pets de nome próprio que propus para Secret; ficam para um
  mundo futuro ou um evento, mantendo o nome de gente raro.
- **Ideia para o futuro (usuário):** trocas de pets entre jogadores
  (Trading), numa atualização futura.

### Etapa 7b: nomes dos títulos (14/12/2026, decisões do usuário; não implementado)
- Sugestões minhas aprovadas pelo usuário (com † os dele), sem "Touch Grass"
  (não parece título; trocado por Fast Fingers). **As reservas também entram**
  (pedido do usuário). Sem "Cappuccino Assassin" (já é o nome de um
  Brainrot; tirado pelo usuário): são **37 títulos**, não 30. As chances por raridade
  não mudam (são divididas entre os títulos de cada uma); os multiplicadores
  das linhas novas seguem as faixas da raridade (provisórios).

| Raridade | Títulos |
|---|---|
| Common (10) | Rookie, NPC, Clicker, Speedster†, Button Masher, Try Hard, Grinder, Snack Goblin, Fast Fingers, Main Character |
| Rare (10) | Sigma, Aura Farmer, Rizzler, Big Brain, Combo King, Trophy Hunter, Stage Crusher, Brainrot Fan, Lowkey Cracked, Built Different |
| Epic (9) | Boss Slayer, Pet Whisperer, Mewing Master, Ohio Survivor, Chaos Maker, Unstoppable, Absolute Cinema, Trippi Tropper, Lord of the Pads |
| Legendary (5) | Sahur Legend†, Crocodillo Pilot, Brainrot Royalty, Certified Goat, Patapim Prodigy |
| Mythic (2) | Infinite Aura, Final Boss |
| Secret (1) | Charles's Best Friend |

### Etapa 7b: nomes das trails (14/12/2026, decisões do usuário; não implementado)
- No Mundo 1, nomes de materiais e elementos simples, nada "cósmico" (o
  usuário não quer gastar nomes fortes como Supernova no primeiro mundo). As
  cores de cada trail em `Theme.trails` passam a combinar com o nome.

| Degrau | Nome | Cores |
|---|---|---|
| 1 (Stage 7) | Wooden | marrom-madeira |
| 2 (Stage 14) | Marble | branco e cinza |
| 3 (Stage 21) | Wind | branco e azul-claro |
| 4 (Stage 28) | Mysterious Green | verde-escuro e verde-neon |
| 5 (Stage 35) | Ember | laranja e vermelho |
| Especial | Prism | arco-íris |

- **Guardados para os mundos futuros**, do mais fraco ao mais forte: Ice
  Crystal, Thunderstorm, Lava, Golden, Diamond, Aurora, Plasma, Comet, Void
  e, por último, **Supernova**.

### Etapa 7b pronta (14/12/2026): nomes no jogo e catálogo
- `Balance.pets`: 3 pets novos (`pet19` a `pet21`, o segundo Common de cada
  ovo, um pouco mais fraco que o primeiro) e as chances de Common em 30/30;
  `Balance.titles`: 7 títulos novos (`title31` a `title37`, as reservas), a
  lista em ordem de raridade e, dentro dela, do mais fraco ao mais forte.
- `Labels`: os nomes de pets, títulos e trails; `Theme.trails.colors`: as cores
  de cada trail combinando com o nome.
- `CATALOGO.md`: tabelas de ovos e pets (chance, Power, Requiem, Galaxy,
  venda), títulos (chance, Power) e trails (preço, Stage, Power, Title Luck),
  com os números tirados do jogo, os nomes guardados e as regras de
  manutenção.
- Testado no jogo pelo usuário: tudo funcionou.

## 2. Etapas (proposta)

| Etapa | Entrega | O usuário confere |
|---|---|---|
| 0 | Canvas: ovo com chances, abertura do ovo, inventário de pets (equipar, Equip Best, vender), Pet Fuser, painel de títulos (rolar, coleção, chances), título acima da cabeça, painel de trails | o desenho |
| 1 | Regras compartilhadas de sorteio: raridades, chances, Luck com prioridade da mais alta, Secret fora da Luck | testes |
| 2 | Pets no servidor: seção `pets` nos dados, comprar ovo (segurar E no expositor), sortear, equipar, Equip Best, vender, fundir (Requiem e Galaxy), bônus somado | testes |
| 3 | Mapa: o totem Pet Fuser (gerador do mapa; o usuário salva e publica na Dev Test) | o mapa |
| 4 | Pets na tela: ovos, abertura, inventário, Pet Fuser, bolinhas seguindo o jogador | jogar |
| 5 | Títulos: dados, rolagem, coleção, equipar, título acima da cabeça, painel | jogar |
| 6 | Trails: dados, compra, equipar, rastro provisório, painel | jogar |
| 7 | Upgrades Pet Slots, Pet Luck e Title Luck; catálogo de pets, títulos e trails | revisar |
