# Phase 8 — retenção (poções, login diário, recompensas por tempo, missões, Settings)

Plano de 14/12/2026, aprovado pelo usuário. **Fase concluída em 15/12/2026**
(etapas 0 a 8; 663 de 663). Ler antes:
[CONTINUIDADE.md](CONTINUIDADE.md), a
[especificação](brainrot_evolution_scope.txt) (seções 7, 9, 11 e 19) e o
[catálogo](CATALOGO.md).

Cada etapa só começa com autorização. Números provisórios em `Balance`.

**Objetivo:** dar ao jogador motivo para ficar mais tempo e para voltar no dia
seguinte, sem que ficar parado valha mais do que jogar.

## 1. Decidido (14/12/2026)

### Escopo
- **Entram:** poções, login diário, recompensas por tempo de jogo (5, 15 e 60
  minutos), missões (diárias, semanais e históricas) e o painel Settings (o
  interruptor dos avisos e o resgate de códigos).
- **Ficam de fora:** a roleta (a especificação diz que é futura), o bônus de
  amigos, a oferta ao sair e o totem de feedback com recompensa (Phase 10),
  tudo que é Robux (Phase 9) e as recompensas offline (não entram).

### Poções (seção 7)
- Três tipos: **Power** (×2 no clique), **Trophy** (×2 nos troféus) e **Luck**
  (×2 na Pet Luck e na Title Luck; o Secret nunca muda).
- **Não são guardáveis** (decisão da Phase 7): valem na hora em que o jogador
  ganha.
- Uma poção igual à que está ativa **soma tempo**, sem empilhar o efeito (5
  min + 10 min = 15 min).
- O tempo só corre enquanto o jogador joga e fica salvo quando ele sai.
- Durações provisórias: 5, 10 e 15 minutos, conforme a recompensa.
- Um mostrador pequeno na HUD com as poções ativas e o tempo restante.

### Login diário
- **Ciclo de 7 dias**, com recompensas crescentes e uma grande no 7º dia;
  depois recomeça.
- **Perder um dia volta a sequência ao dia 1.**
- **Para a Phase 9 (ideia do usuário):** pagar em Robux para recuperar a
  sequência perdida.

### Recompensas por tempo de jogo (seção 9; botão Rewards)
- **Três cronômetros independentes e recorrentes:** 5, 15 e 60 minutos. Por
  serem independentes, no marco de 1 hora as três chegam juntas (e no de 15
  minutos, a de 5 e a de 15).
- Cada recompensa **espera o Claim** no painel Rewards, com um selo no botão.
  (Escolha minha, fácil de trocar: um cronômetro pronto espera o Claim antes de
  começar de novo, para ninguém acumular recompensas longe do computador.)
- **O cronômetro pela metade fica salvo** quando o jogador sai; tempo
  desconectado não conta.
- Recompensas: troféus **proporcionais ao progresso** (múltiplos do que paga o
  Return Pad do maior Stage concluído, para nunca ficarem inúteis) e poções.

### AFK (seção 9; critério decidido por mim, com autorização do usuário)
- **AFK = 10 minutos sem nenhuma ação do próprio jogador:** clicar à mão,
  golpear, andar ou apertar qualquer botão. O **auto-clicker não conta** como
  ação (senão quem o deixa ligado nunca seria AFK). 10 minutos dá tempo de
  ler e conversar, e fica antes dos 20 em que o Roblox desconecta quem está
  parado.
- Em AFK, os **cronômetros das recompensas por tempo andam a 25%**: não param,
  só demoram mais (a de 5 minutos leva 20). A recompensa é a mesma. Os dois
  números ficam no `Balance`.
- **Para depois (usuário, 14/12/2026), não implementar agora:** quem fica AFK
  em cima de um Training Pad também ganha o Power passivo do pad mais devagar,
  para incentivar a atividade.

### Missões (seção 11; botão Quests)
- **4 diárias, 10 semanais e as históricas** (uma vez só; aparecem conforme o
  jogador avança).
- Objetivos contados pelo servidor: derrotar inimigos, concluir Stages, abrir
  ovos, rolar títulos, ganhar Power, juntar troféus, entre outros.
- Recompensas em troféus e poções.

- **Como funcionam (decidido em 15/12/2026, recomendação aceita):**
  - as 4 diárias e as 10 semanais são **sorteadas** de listas maiores a cada
    renovação, e são **iguais para todos** no mesmo dia (na mesma semana): o
    sorteio sai da data, então os dados guardam só o progresso;
  - objetivos por **quantidade de ações** (derrotar inimigos, concluir
    Stages, abrir ovos, rolar títulos...), nunca por valores que dependem do
    progresso (como "ganhe 1M de Power"); quem acompanha o progresso é a
    recompensa (troféus pelo maior Stage concluído);
  - as **históricas** são marcos em ordem (primeiro Rebirth, Stage 10, 5
    pets...); o painel mostra só as **3 próximas** ainda não pegas, e cada
    uma pega libera a seguinte.

### Virada do dia e da semana
- O login diário e as missões diárias viram à **meia-noite UTC** (21h no
  Brasil); as semanais, na **segunda-feira** nesse mesmo horário. O painel
  mostra quanto falta.

### Settings e códigos (seção 19; botão Settings)
- O **interruptor dos avisos** de Mythic e Secret (a opção já é guardada desde
  a Phase 7).
- O **resgate de códigos fica no fim** da página. Cada código vale uma vez
  por jogador; a lista fica numa tabela fácil de editar. A infraestrutura
  entra agora (pedido do usuário).

### Etapa 0 aprovada (15/12/2026)
- Canvas: quadros 23 (painel Rewards: login diário em 7 cartões e os três
  cronômetros com CLAIM), 24 (painel Quests: abas DAILY, WEEKLY e HISTORY) e
  25 (poções ativas na HUD, o aviso ao ganhar uma e os selos de CLAIM nos
  botões Rewards e Quests); o Settings descrito em texto na nota n14 (o
  interruptor dos avisos e, no fim da página, CODES). Aprovados pelo usuário
  sem mudanças.

### Etapa 1 pronta (15/12/2026): poções no servidor
- `Balance.potions` (Power, Trophy e Luck, ×2; o servidor desconta o tempo a
  cada `tickEvery` = 5 s) e `shared/rules/Potions`.
- Dados v12: seção `potions` ({ tipo = segundos que faltam }; uma poção que
  acaba sai da seção). Fica depois do Rebirth.
- `Stats`: `potionFactorOf` entra no clique (Power), na Trophy Bonus
  (`trophyBonusOf`, usado pelas recompensas e pelos números de troféus na
  tela) e na Pet Luck e Title Luck (Luck; o Secret nunca muda).
- `server/features/Boosting`: `grant` (soma tempo, avisa o cliente com
  `PotionGranted`) e a contagem regressiva só de quem está no servidor e tem
  poção ativa (só a seção `potions` muda). Ninguém ganha poção no jogo ainda:
  elas vêm das etapas 3 e 5.
- Ferramenta de teste `TestPotion` ("luck=300"), só na Dev Test.

### Etapa 2 pronta (15/12/2026): poções na tela
- `client/state/PotionsView` (as poções ainda ativas, contadas desde os últimos
  dados; o relógio "12:30"; o texto do aviso), `ui/PotionHud` (uma pílula por
  poção ativa embaixo dos contadores do topo, com ícone, "x2" e o tempo; o
  aviso curto "Luck Potion! x2 Luck +5:00") e `features/Boosting` (cliente;
  o relógio anda a cada meio segundo entre as contagens do servidor).
- Os selos de CLAIM nos botões Rewards e Quests (quadro 25) entram nas etapas
  4 e 6, junto com os painéis.
- Testado pelo usuário: funcionou. Ajuste na ferramenta de teste: o
  `TestPotion` se limpa depois de usado (repetir o mesmo comando funciona) e
  dá a poção 3 s depois, para dar tempo de voltar à visão do cliente e ver o
  aviso. O atraso é só da ferramenta de teste; no jogo, as poções chegam na
  hora.

### Etapa 3 pronta (15/12/2026): login diário, recompensas por tempo e AFK no servidor
- `Balance.rewards` (provisório): os 7 dias do login (troféus nos dias 1, 3 e
  5; poções nos dias 2, 4 e 6; o 7º com troféus e as três poções), os
  cronômetros de 5, 15 e 60 minutos (troféus; o de 15 com Luck e o de 60 com
  Power), AFK depois de 600 s a 25%, contagem a cada 5 s. Os troféus de uma
  recompensa são N vezes o que paga o Return Pad do maior Stage concluído.
- `shared/rules/Rewards` (regras do login: dia a dia, um dia perdido volta ao
  dia 1, uma vez por dia UTC; cronômetros; a conta dos troféus) e dados v13:
  seção `rewards` (`login.next`, `login.last`, `timers`).
- `server/features/Rewarding`: `claimLogin`, `claimTimer` (só pronto; volta a
  0), a contagem dos cronômetros a cada 5 s (um pronto espera o CLAIM) e o
  AFK: qualquer mensagem do cliente do jogador (menos a sincronização
  automática, via o novo `Net.onInbound`) ou andar conta como ação; o
  auto-clicker não. O atributo `Afk` do jogador diz quando os cronômetros
  estão lentos. `RewardClaimed` e `PotionGranted` avisam o cliente.
- **Escolha minha, fácil de trocar:** os troféus das recompensas não ganham
  a Trophy Bonus nem a poção de troféus (elas valem para Stages e bosses),
  para não empilhar bônus.
- Ferramenta de teste `TestReward`: "every60=3590" (adianta um cronômetro),
  "login=yesterday" (o último login foi ontem: hoje continua a sequência) ou
  "login=missed" (perdeu um dia).

### Etapa 4 pronta (15/12/2026): painel Rewards
- `client/state/RewardsView` (os cartões do login, os cronômetros andando
  entre as contagens do servidor, mais lentos em AFK, e quantas recompensas
  esperam CLAIM), `ui/RewardsPanel` (quadro 23) e `features/Rewarding`
  (cliente): o botão Rewards abre o painel; CLAIM pede ao servidor.
- **Selo vermelho** no botão Rewards com quantas recompensas esperam CLAIM
  (`Hud.setAlert`, que também servirá ao Quests); "+N Trophies" ao pegar uma
  recompensa, seguido dos avisos das poções (os avisos agora esperam a vez
  numa fila curta).
- Testado no jogo pelo usuário (15/12/2026): painel, CLAIM, selo, cronômetro
  adiantado, sequência (`login=yesterday`) e sequência perdida
  (`login=missed`); tudo funcionou.

### Etapa 5 pronta (15/12/2026): missões no servidor
- `Balance.quests` (provisório): 12 diárias e 20 semanais nas listas (4 e 10
  sorteadas), 15 históricas em ordem (3 abertas por vez); contadores:
  inimigos, Stages, bosses, Return Pads, ovos, rolagens de título, cliques à
  mão, fusões e recompensas por tempo pegas; marcos lidos dos dados:
  Rebirths, maior Stage, Brainrots, pets, títulos, trails, níveis de
  Upgrade.
- `shared/rules/Quests`: o sorteio do dia (e da semana, que começa na
  segunda) sai da data, igual para todos; a renovação; as históricas
  abertas. Dados v14: seção `quests` (dia, semana, progresso e o que foi
  pego).
- `server/features/Questing`: conta pelo que o jogo já avisa ao jogador (o
  novo `Net.onOutbound`: inimigos derrotados, Stage concluído, boss, Return
  Pad, ovos, rolagens, fusões, recompensas por tempo) e pelos cliques à mão;
  guarda as contas a cada 2 s numa mudança só (e ao sair); CLAIM só de missão
  aberta, feita e não pega (RewardClaimed com source "quest").
- Ferramenta de teste `TestQuest` ("enemies=50"): conta como o jogo contaria.

### Etapa 6 pronta (15/12/2026): painel Quests
- `client/state/QuestsView` (as listas do dia e da semana com o progresso,
  as históricas abertas, a contagem regressiva da renovação, quantas esperam
  CLAIM), `ui/QuestsPanel` (quadro 24: abas DAILY n/4, WEEKLY n/10 e HISTORY;
  uma linha por missão com ícone, texto, barra "feito / meta", recompensa e
  CLAIM ou CLAIMED) e `features/Questing` (cliente). Selo vermelho no botão
  Quests; o aviso "+N Trophies" ao pegar é o mesmo do Rewards.
- Testado no jogo pelo usuário (15/12/2026): a missão de 500 cliques (o
  auto-clicker não conta), CLAIM, selo, semanais e históricas; tudo certo.

### Etapa 7 pronta (15/12/2026): painel Settings
- `ui/SettingsPanel` (nota n14): a linha "Show other players' big rolls" com
  ON/OFF e, no FIM da página, CODES (caixa de texto, REDEEM, a resposta
  embaixo: "Code redeemed!", "Invalid code", "Already used");
  `features/Configuring` (cliente).
- Servidor: `server/features/Settings` (o interruptor salva
  `settings.announcements`, que os avisos já respeitam; o código vale uma vez
  por jogador, sem ligar para maiúsculas e espaços, enquanto durar; dá a
  recompensa como as outras) e dados v15: seção `codes` (`redeemed`).
- **Segurança:** a lista de códigos fica em `src/server/config/Codes.luau`,
  **só no servidor** (o `Balance` vai para o computador dos jogadores, e um
  código secreto ali poderia ser lido). O REDEEM tem limite lento (1 a cada
  5 s, com folga de 3), para ninguém adivinhar códigos tentando muitos.
- Códigos provisórios para teste: `BRAINROT` e `SAHUR`; os de verdade vêm com
  o lançamento.
- **Mais interruptores (pedido do usuário, 15/12/2026):** Music, Sound
  effects (SFX) e Low Detail Mode, além dos avisos; na ordem Music, SFX, Low
  Detail e avisos, com os CODES no fim. Começam Music ON, SFX ON, Low Detail
  OFF. Ficam salvos na conta (o Roblox não deixa guardar nada no aparelho; o
  ideal seria o Low Detail valer só no aparelho fraco). Um pedido só para
  todos (`SetSetting`, nome e ligado/desligado; a lista em `Stats.SETTINGS`).
  Dados v16: os três com os valores iniciais.
- **O SFX já funciona** (recomendação aceita): os sons de efeito tocam num
  grupo só (`ui/Sfx`), zerado com OFF; todo som novo entra nele. **Music e
  Low Detail só guardam a escolha** por enquanto: a música, quando existir,
  vai respeitá-la; o Low Detail vai desligar o que é nosso e pesa (bolinhas
  dos pets e rastros dos outros, títulos de quem está longe, efeitos,
  sombras).
- Testado no jogo pelo usuário (15/12/2026): interruptores, SFX desligando
  os sons, escolhas salvas e códigos; tudo certo.

## 2. Etapas

| Etapa | Entrega | O usuário confere |
|---|---|---|
| 0 | Canvas: painel Rewards (login diário e os três cronômetros), painel Quests e o mostrador de poções desenhados; Settings descrito em texto | o desenho |
| 1 | Poções no servidor: dados, efeitos, tempo que soma | testes |
| 2 | Poções na tela: o mostrador na HUD | jogar |
| 3 | Login diário, recompensas por tempo e AFK no servidor | testes |
| 4 | Painel Rewards | jogar |
| 5 | Missões no servidor: contadores, renovação, recompensas | testes |
| 6 | Painel Quests | jogar |
| 7 | Painel Settings: o interruptor dos avisos e os códigos | jogar |
| 8 | Catálogo (missões, recompensas, poções, códigos) e fechamento | revisar |

### Etapa 8 e fechamento (15/12/2026)
- `CATALOGO.md`: seção "Retenção (Phase 8)" com as poções, o login diário, as
  recompensas por tempo e as listas de missões (diárias, semanais e
  históricas); os códigos **não** são listados ali (o documento vai para o
  GitHub), só onde ficam.
- Auditoria: sem sobras no código; README, CONTINUIDADE e este plano
  atualizados.
- **Pedido do usuário no fechamento (15/12/2026):** no painel TELEPORT, depois
  das abas dos mundos de verdade, uma aba cinza **"WORLD 2 - COMING SOON"**,
  sem ação. Vem de uma lista em `Labels.teleport.soon`: quando o Mundo 2
  existir, tira-se a linha.
- **Pendências para depois:** o pad mais lento em AFK; a Music e o Low Detail
  Mode passarem a fazer efeito; os códigos de verdade (perto do lançamento);
  recuperar a sequência do login com Robux (Phase 9); a questão do Roblox
  desconectar quem fica 20 minutos parado (especificação, seção 16).
