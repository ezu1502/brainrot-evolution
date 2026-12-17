# Brainrot Evolution

Jogo de progressão para Roblox. A especificação preliminar está em
[brainrot_evolution_scope.txt](brainrot_evolution_scope.txt); ela distingue
decisões tomadas, ideias provisórias e pontos em aberto.

## Andamento

Atualizado em 08/12/2026. Cada etapa é testada, apresentada e só então vai
para um commit local, autorizado um a um; push só com autorização explícita.

| Fase | Estado |
|---|---|
| 0 e 1: base, dados do jogador, rede | Concluídas (tag `phase-1-completed`) |
| 2: ciclo do clique, Stats, feedback, HUD | Concluída (tag `phase-2-completed`, enviada ao GitHub) |
| 3: Rebirth, auto-clickers, Training Pads, bolhas | Concluída em 08/12/2026 (tag `phase-3-completed`, enviada ao GitHub; 311 de 311) |
| 4: estágios e combate | Concluída em 10/12/2026 (tag `phase-4-completed`; 452 de 452). Plano e decisões em [PLANO_FASE_4.md](PLANO_FASE_4.md) |
| 5: economia de troféus (Upgrades) | Concluída em 11/12/2026 (tag `phase-5-completed`; 499 de 499). Plano, decisões e números provisórios em [PLANO_FASE_5.md](PLANO_FASE_5.md); os definitivos ficam para a fase final de números |
| 6: Brainrots (personagens, base do Power) | Concluída em 11/12/2026 (533 de 533). Plano e decisões em [PLANO_FASE_6.md](PLANO_FASE_6.md); lista em [CATALOGO.md](CATALOGO.md) |
| 7: coleções aleatórias (pets, títulos, trails) | Concluída em 14/12/2026 (616 de 616). Plano, decisões e histórico em [PLANO_FASE_7.md](PLANO_FASE_7.md); nomes e números em [CATALOGO.md](CATALOGO.md). Também tornou o Power sempre inteiro (dados v11) |
| 8: retenção (poções, login diário, recompensas por tempo, missões, Settings) | Concluída em 15/12/2026 (663 de 663). Plano, decisões e histórico em [PLANO_FASE_8.md](PLANO_FASE_8.md); números em [CATALOGO.md](CATALOGO.md) |
| 9: monetização (Game Passes, compras avulsas, ovos pagos, loja) | Concluída em 17/12/2026 (701 de 701). Plano e decisões em [PLANO_FASE_9.md](PLANO_FASE_9.md); preços e itens em [CATALOGO.md](CATALOGO.md). Os produtos de verdade só serão criados no jogo público |
| 10: rankings e social (painéis de ranking, Tab, Friend Boost, totem de feedback) | Concluída em 17/12/2026 (727 de 727). Plano e decisões em [PLANO_FASE_10.md](PLANO_FASE_10.md); números em [CATALOGO.md](CATALOGO.md) |
| 10.5: revisão geral (bugs, segurança dos dados, integridade) | Concluída em 17/12/2026 (734 de 734). Relatório e correções em [REVISAO_FASE_10_5.md](REVISAO_FASE_10_5.md) |
| 11 e final | 11 polimento (visual incluído); por fim, a fase de números (decisão de 17/12/2026) |

Phase 4, etapa por etapa:

| Etapa | Estado |
|---|---|
| 0. Tela de combate no canvas (quadros 9 a 13) | Aprovada pelo usuário em 08/12/2026 |
| 1. Regras puras (`Combat`, `Health`, `Stages`), números em `Balance`, dados v4 | Commit `ca2972d` (347 de 347) |
| 2. Golpes leve e pesado em inimigos parados (horda privada, HUD de combate) | Commit `44c3336` (368 de 368) |
| 3. Inimigos que perseguem, atacam e atiram; vida, recuperação, morte ("You Died!") | Commit `bfc0d39` (392 de 392) |
| 4. Jornada: avançar, fugir, Return Pads, troféus, bloqueios da HUD | Commit `d41ebdd` (417 de 417) |
| 5a. Desenho do boss no canvas (quadros 14 e 15) | Aprovado pelo usuário |
| 5b. Comando de teste de Power e Rebirths (só na Dev Test, nunca salvo) | Testado e aprovado pelo usuário (424 de 424) |
| 5c/5d. Boss no servidor e na tela (Stage 10 com horda) | Commit `4e4ef38` (437 de 437) |
| 6. TELEPORT (o antigo STAGES): painel por mundo, teleporte a Stages | Commit `c1258ac` (450 de 450) |
| 7. Mapa com os 35 Stages (bosses em 10, 20, 30 e 35; cópia publicada na Dev Test) | Commit `161d3dc` (450 de 450) |
| 8. Validação com atraso de rede simulado (limpa, 4G, 3G) | Concluída, testada e aprovada pelo usuário (452 de 452) |

**Decidido em 10/12/2026:** não usar o modo de autoridade do servidor do
Roblox (Workspace.AuthorityMode); trapaças são prevenidas do nosso jeito
(servidor decide tudo e confere a ordem dos Stages).

**Rojo 7.7.1 cai** quando um arquivo aparece e some antes de ele processar o
evento (defeito aberto, rojo-rbx/rojo#1338). Editores que salvam por arquivo
temporário (`nome.luau.tmp.*` renomeado em seguida) provocam isso. Com o
`rojo serve` ligado, grave direto no arquivo ou copie por cima.

Phase 3, etapa por etapa:

| Etapa | Estado |
|---|---|
| 1. Rebirth no servidor (dados v3, `k` explícito) | Commit `5634c4f` |
| 2. Painel de Rebirth e valores reais na HUD | Commit `3db49c3` |
| 3. Auto-clickers (gratuito 4/s, OP 20/s, rodados pelo servidor) | Concluída, revisada pelo usuário (261 de 261) |
| 4. Training Pads no servidor (tabela em `Balance`, pads de teste no Play) | Concluída, aprovada pelo usuário (274 de 274) |
| 5. Pads no cliente (texto flutuante, pad ativo, feedback do ganho passivo) | Concluída, aprovada pelo usuário (285 de 285) |
| 6a. Bolhas: regras e servidor (sorteio, garantia, coleta validada) | Concluída, testada pelo usuário (300 de 300) |
| 6b. Bolhas: visual na HUD (desenho aprovado, quadros 7 e 8 do canvas) | Concluída, aprovada pelo usuário (306 de 306) |
| 7. Validação no mapa real (cópia do mapa publicada na Dev Test) | Concluída: validado em 08/12/2026, ajustes nos textos dos pads aprovados (311 de 311) |

A branch `fases-0-1` e as tags das fases 1 a 3 estão no GitHub; a `main`
continua no primeiro commit. As decisões de design de cada etapa estão na
especificação (seções 15, 16, 22, 27 e 28, marcadas "Decisão" com a data).

**Decidido em 08/12/2026:** o polimento visual (luz do pad à noite, fade das
bolhas, ícones, sons, ideias de interface) fica para **depois que a lógica
inteira do jogo estiver pronta**.

**Pendências conhecidas:** o OP Auto é liberado sem compra só na experiência
de teste, até a fase de monetização (`server/platform/Entitlements.luau`); os efeitos dos cliques
automáticos poluem um pouco a tela (mantidos assim por decisão de 07/12/2026,
a rever no acabamento); ícones em emoji e sons são
provisórios; **as bolhas precisam de fade in ao aparecer e fade out ao
desaparecer** (pedido em 08/12/2026); o arquivo antigo `brainrot-map.rbxl` tem
alterações locais que nunca entram nos commits sem pedido explícito.

**Para retomar uma sessão:** rode `rojo serve` (porta 34872), conecte o plugin
no Studio aberto em `Brainrot - Dev Test` e aceite as mudanças; rode a suíte
(seção Testes) antes de continuar.

## Riscos conhecidos da arquitetura

Levantados na revisão de 07/12/2026; cada um tem a hora de ser resolvido.

| Risco | Resolver |
|---|---|
| ~~O custo dos dados cresce com o inventário.~~ **Resolvido na Phase 6, etapa 1 (11/12/2026).** Os dados são feitos de seções (`meta`, `stats` e, no futuro, uma por coleção). Uma mudança declara as seções que altera (`Stats.SECTIONS` = só `stats`): só elas são copiadas e conferidas, e mexer em outra recusa a mudança inteira. O cliente recebe os dados inteiros na primeira mensagem e a cada sincronização, e depois só as seções que mudaram (`Shared/net/StateDelta`); uma mensagem fora de ordem não é aplicada, e o cliente pede tudo de novo. O salvamento não mudou. Medido no Studio (30 jogadores, 30 mudanças/s; `tests/Support/DataCostBench`): sem pets, 52 → 24 ms de CPU por segundo; com 100 pets, 1.929 → 32 ms e 70 → 1,4 KB/s por jogador; com 500 pets, 19 ms e 1,4 KB/s (o jeito antigo não foi rodado com 500: travaria o Studio) | Feito |
| O clique à mão aceita até 20/s, o mesmo ritmo do OP Auto: um script teria o OP de graça. Baixar o limite manual (o usuário clica a ~6,5/s) | Antes de vender o OP Auto |
| Compras com Robux precisam confirmar que foram salvas antes de serem aceitas; ainda não há essa operação | Fase 8 |
| A posição do personagem não é confiável (teletransporte): troféus e combate precisam de validação própria | Fase 4 |
| Nada foi testado no celular | Antes de publicar |

## Ideias de interface para avaliar depois

Registradas a pedido em 07/12/2026; **nada disto está aplicado**.

1. **STAGES na barra do topo do Roblox.** Hoje o botão fica abaixo da barra, no
   centro, e ocupa bastante o campo de visão (por cima dos textos dos pads). O
   centro da barra do Roblox é livre (na medição, a área livre ia de x = 208 até
   a borda direita, com 58 px de altura; os botões do Roblox têm 44 px, a partir
   de y = 12). Proposta: o botão num `ScreenGui` próprio com `IgnoreGuiInset`,
   160 × 44 px sem escala, centrado na tela e deslocado só para não cobrir os
   botões do Roblox (`GuiService.TopbarInset`). Há um rascunho pronto fora do
   repositório (`brainrot-backups/codigo/2026-12-07_ideia-stages-na-barra`), com
   um teste, que passou na análise de tipos mas **nunca rodou no jogo**.
2. **Rewards, Quests e Settings** também ocupam um bom pedaço do alto à direita;
   como o lado direito da barra é livre, poderiam subir para a mesma linha, em
   tamanho menor.
3. **Estourar bolhas no controle** (a decidir; não implementar ainda): talvez
   uma combinação de botões ou o R3. Hoje só mouse e toque alcançam um ponto da
   tela.

## Como trabalhar

1. Instale as ferramentas com `rokit install` (Rojo 7.7.1).
2. Abra o place no Roblox Studio:
   - para jogar e testar o código, a experiência **Brainrot - Dev Test** (da
     nuvem; desde 08/12/2026 com uma cópia do mapa publicada nela, que não
     acompanha mudanças no arquivo do mapa: publique de novo se ele mudar);
   - para ver ou mexer no mapa, `map/brainrot-world.rbxl`, o mapa aprovado
     (praça, 12 Training Pads, Brainrots, Stages).
3. Rode `rojo serve` na raiz do projeto e clique em **Connect** no plugin.

`brainrot-map.rbxl`, na raiz, é um **arquivo antigo**: não tem os Training
Pads e guarda cópias velhas de scripts. Não use como mapa; ele fica como
está (não restaurar, apagar nem commitar sem pedido).

`rojo build` gera um place só com o que está em `default.project.json`, **sem o
mapa**. Não substitua nenhum `.rbxl` do repositório pelo resultado.

**Salvar o mapa depois que o Rojo sincronizou grava também os scripts dentro do
`.rbxl`.** Antes de salvar `map/brainrot-world.rbxl`, confira que há **0
scripts** nele (o plugin pode reconectar sozinho ao abrir o arquivo com o
`rojo serve` rodando). Essas cópias não são a fonte do código (que está em `src` e `tests`),
envelhecem e rodam se o arquivo for aberto sem o Rojo. Antes de commitar o mapa,
confira o que mudou nele; o Git não mostra o conteúdo de um arquivo binário.

### Problemas conhecidos do Rojo

- **O `rojo serve` fecha com erro em `change_processor.rs`** (visto na 7.7.1,
  "arquivo não encontrado"). Rode-o de novo e reconecte o plugin. A causa
  provável, não confirmada, são ferramentas que gravam por arquivo temporário.
- **Um serviço novo adicionado ao `default.project.json` não aparece** no
  Studio: desconecte e conecte o plugin novamente.

Antes de testar, confira no Explorer se a mudança chegou ao Studio. Um teste
pode passar rodando uma versão antiga ou sem os arquivos novos.

## Estrutura

| Caminho | No Studio |
|---|---|
| `src/shared` | `ReplicatedStorage.Shared` |
| `src/server` | `ServerScriptService.Server` |
| `src/client` | `StarterPlayerScripts.Client` |
| `tests` | `ServerStorage.UnitTest` |

A arquitetura é um monólito modular. O servidor decide os resultados; o cliente
envia intenções e cuida da apresentação.

- `shared` não depende de `server` nem de `client`.
- `src/server/Main.server.luau` e `src/client/Main.client.luau` listam os
  módulos explicitamente. O `Bootstrap` chama todos os `init` e depois todos os
  `start`; nenhum deles pode fazer yield.
- Pastas e sistemas são criados somente na fase em que forem necessários.

### BigNum (`shared/core/BigNum`)

Valor não negativo `m * 10^e`, em tabela imutável sem metatable.

- Mantissa com 15 dígitos significativos; inteiros abaixo de 10^15 são exatos.
- `e` é um `number` inteiro limitado a ±(2^53 − 1).
- Para gastar, verifique com `gte` antes de `sub`, que recusa resultado negativo.
- Para salvar, use `serialize` / `deserialize`. `NumberFormat.short` serve só
  para exibição, trunca em vez de arredondar e usa sufixos **provisórios**.

### Progressão e balanceamento (`shared/config/Balance`, `shared/rules`)

| Módulo | Responsabilidade |
|---|---|
| `config/Balance` | **Só dados**: todos os números de balanceamento (progressão e clique). Nenhum outro módulo repete esses valores |
| `rules/Curves` | As formas de curva de Level (hoje `exponential`) e a validação de cada uma |
| `rules/Progression` | A **única** entrada para Levels: `levelOf`, `requiredFor`, `costOf`, `progressOf` (dados da barra) |
| `rules/Rebirth` | As regras do Rebirth: Level exigido, se pode, progresso até o próximo e o multiplicador M(n) = (n + 1)^k |
| `rules/Combat` | Golpes leve e pesado: espera de cada um (o pesado é 3× a do leve), intervalo mínimo entre um leve e um pesado, dano (Power × multiplicador, pesado × 3,2) e alcance em volta do jogador. Golpe pedido durante a espera não acontece nem fica guardado |
| `rules/Health` | Vida no Stage: máximo 0,7 × Power (mínimo 50), recuperação de 15%/s a partir de 1,5 s depois do último golpe |
| `rules/Stages` | Power recomendado (100, ×2,5 por Stage), vida e dano dos inimigos derivados dele, troféus (10, ×1,6, inteiros), recompensa do Return Pad (troféus do próprio Stage × multiplicador do pad), tamanho da horda e Stages de boss |

- O Level é só uma **leitura** do Power: subir de Level não consome nem altera o
  Power. O Level **não é guardado**: é sempre calculado a partir do Power. Mudar a curva
  não exige migrar dados, mas **muda o Level exibido** dos jogadores existentes.
- **Ajustar números:** edite só `Balance`. **Mudar a forma da curva:** crie um
  tipo novo em `Curves` (com `validate` e `requiredFor`) e troque `curve` no
  `Balance`; quem usa a progressão não muda.
- Um `Balance` inválido impede o servidor de iniciar, com o motivo no Output.
- `Progression_Test` verifica as mesmas propriedades para várias configurações:
  os totais sobem, todo Level custa Power, nenhum Level é pulado, o Level é
  alcançado exatamente no requisito, totais pequenos são inteiros e números
  gigantes do `BigNum` (até 10^(10^9)) têm Level e barra coerentes.
- **Provisório:** a curva atual (base 65, +15% por Level, início no Level 0) é
  uma primeira hipótese a revisar com dados reais; os Rebirths não precisam
  ficar exponencialmente mais demorados. Veja a seção 21 da especificação.

### Clique (`server/features/Click`, `shared/rules/Stats`)

- O cliente envia `Click` **sem argumentos**: o servidor decide quanto o clique
  vale (`Stats.clickGain`: `Balance.click.power` = 1 × multiplicador do Rebirth) e
  soma ao Power. Qualquer argumento faz o `Click` ser recusado.
- `Stats` é o único módulo que sabe onde o Power fica nos dados (`stats.power`,
  texto do `BigNum`) e quanto vale um clique. É compartilhado: o cliente usa a
  mesma regra para mostrar o ganho na hora. Os multiplicadores das próximas
  fases entram em `Stats.clickGain`.
- **O clique só conta com o status `ready`.** Carregando, pausado por falha de
  save, com falha ou saindo, o `PlayerData` recusa a alteração e o clique é
  descartado: nada fica em fila e nada é creditado depois.
- **Limite de cliques** (`Balance.click.rate`, aplicado pelo `InboundGate` antes
  do handler): um "balde de fichas" por jogador, com até `burst` = 25 fichas,
  repostas a `perSecond` = 20 por segundo. Cada `Click` gasta uma ficha; com o
  balde vazio o clique é **descartado em silêncio** (sem fila, sem crédito
  posterior, sem erro). Na prática: um pico curto de até 25 cliques passa, e o
  ritmo sustentado fica em 20 por segundo. Mensagens recusadas por argumentos
  também gastam ficha.
- Validado em 04/12/2026 na experiência de teste: 40 cliques de uma vez
  contaram 25; mais 10 em seguida contaram todos (Power 35, salvo no Stop).

### Clique no cliente e HUD (`client/features/Clicking`, `client/ui`)

Cadeia: `ClickInput` → `ClickLimiter` → `Net.send("Click")` →
`PlayerStats` (previsão) → `ShownState` → HUD, e `ClickFeedback`. O `Clicking`
liga a entrada ao envio; as peças não se conhecem.

| Módulo | Papel |
|---|---|
| `input/ClickInput` | Clique do mouse, toque ou gatilho direito do controle **no mundo**. O que a interface já usou não conta |
| `input/ClickLimiter` | O mesmo limite do servidor (lido do `Contract`), para não prever um clique que seria descartado |
| `state/PlayerStats` | O estado do jogador no cliente: dados do servidor, pad ativo e a previsão (`predict(n)` cliques). É o único que publica o `ShownState` |
| `state/ClickPrediction` | Mostra o ganho na hora. A subida do Power do servidor confirma os ganhos pendentes (nada é somado duas vezes, mesmo um ganho grande confirmado aos pedaços); um Power menor no servidor vence e limpa tudo; ganho não confirmado em 1,5 s é esquecido |
| `state/LevelTracker` | Diz quando o Level mostrado **subiu** (entrar no jogo ou cair de Level não conta) |
| `ui/Hud` | A casca da HUD: monta as regiões a partir do `HudLayout`. As features acham seu botão pelo id (`Hud.button("rebirth")`), mudam textos com `Hud.setText` e põem peças na pilha central com `Hud.mount` |
| `ui/HudLayout` | **Só dados**: o que aparece, onde, com qual cor, texto e ícone. Mover, recolorir, renomear, tirar ou pôr um botão é uma edição aqui |
| `ui/Widgets` | As peças padrão, escritas uma vez: texto com contorno, ícone, bloco quadrado, pílula de contador, botão (com chip), chip, selo, janela (`panel`), cartão "antes > depois", barra de progresso, ajuste a telas menores (`autoScale`) |
| `ui/PanelHost` | A camada das janelas: fundo escurecido, **uma janela por vez**, fecha no X ou clicando fora; com uma janela aberta, nenhum clique chega ao mundo. Todo menu abre por aqui |
| `state/ShownState` | O que o cliente mostra agora (Power previsto + últimos dados do servidor). O `PlayerStats` publica; HUD, selos e janelas leem daqui, então mostram sempre os mesmos números |
| `ui/PowerHud` | Power e barra de Level com valores absolutos ("Lvl. 2   47 / 86"), montados na pilha central da HUD. Interface: `set`, `punch`, `levelUp` |
| `ui/ClickFeedback` | "+1" que sobe do ponto do clique, faíscas e som. Usa conjuntos fixos de objetos reaproveitados: clicar no máximo não cria objetos |
| `ui/Theme` | Cores, fonte, contornos, tempos e sons. **Estilo provisório**: o acabamento visual muda só aqui |
| `shared/content/Labels` | Os nomes exibidos ("Power", "Lvl.") |

- Só envia e prevê com o status `ready`. Fora disso a tela do `DataGate` cobre
  tudo e as previsões são descartadas.
- **Subir de Level é discreto de propósito** (um brilho curto na barra e um
  pulinho no "Lvl. N"): com os upgrades, o Level vai subir muitas vezes por
  segundo.
- Os sons são provisórios (arquivos que vêm com o Roblox, em `Theme.sounds`).
- **Os botões da HUD ainda não fazem nada** (só a animação de apertar): cada
  menu liga no seu botão pelo id quando for implementado. Clicar na HUD nunca
  conta como clique no mundo. Ícones são emoji provisórios (troca por imagem no
  `HudLayout`), e textos entre colchetes (`[QTD]`, `[preço]`, `[%]`) marcam
  valores que ainda não existem.
- A fonte Gotham não tem setas como `▸` e `◀` (aparecem como quadrados): use
  `>` e `<`, ou uma imagem.
- Validado em 05/12/2026 na experiência de teste: 10 e 40 cliques somaram 10 e
  40, o Level subiu de 1 para 2 na hora certa, e o Power salvo bateu com a HUD.

### Rebirth (`shared/rules/Rebirth`, `server/features/Rebirth`)

- O n-ésimo Rebirth exige o **Level 5n** (`Balance.rebirth.levelsPerRebirth`):
  o 1º no Level 5, o 2º no 10, o 3º no 15. O Rebirth zera o Power (volta ao
  Level 0) e soma 1 à contagem. **Um por vez:** Levels a mais se perdem.
- **Multiplicador:** M(n) = (n + 1)^k, com `k` em `Balance.rebirth.multiplier.k`.
  Hoje `k = 1` (x1, x2, x3...), mas o `k` é usado de verdade no cálculo: mudar o
  número muda o jogo, sem tocar no código. O clique vale `base × M(n)`.
- O cliente envia `Rebirth` **sem argumentos**; o servidor confere o Level e
  aplica. Só com o status `ready`, como o clique. Limite: 2 seguidos, 1 por
  segundo.
- Validado em 05/12/2026 na experiência de teste: com 460 Power (Level 5), o
  Rebirth zerou o Power; 5 cliques deram 10 (x2); um segundo pedido no Level 0
  foi recusado; salvo como v3 com 1 Rebirth.

**No cliente** (desenho aprovado no canvas, quadros 5 e 6):

| Módulo | Papel |
|---|---|
| `state/RebirthView` | A conta pura do que mostrar: multiplicador e Rebirths antes > depois, Level atual / exigido, progresso e se o botão pode ser usado |
| `ui/RebirthPanel` | Só a aparência do painel; medidas no bloco `LOOK`, cores no `Theme`, textos em `Labels.rebirthPanel` |
| `features/Rebirthing` | Liga tudo: o botão Rebirth da HUD abre o painel; a confirmação envia o pedido; mantém o contador, o selo de % e o chip do multiplicador |

- O **progresso** segue o Power mostrado (com os cliques previstos), mas o
  **botão** só acende quando o Power **do servidor** basta: nunca se envia um
  Rebirth que o servidor recusaria.
- Depois do pedido o botão espera ("...") até a contagem de Rebirths subir e
  o painel fecha; sem resposta em 3 s, volta a poder ser usado.
- O fundo escurecido é da camada (`PanelHost`), não de cada painel: toda janela
  aberta por ela vem com ele. A força é `Theme.backdropTransparency` (hoje
  0,38, ou seja, 62% de escuro); de dia o efeito parece mais suave que à noite.
  Um número menor escurece mais.
- Skip Rebirth e Auto Rebirth aparecem sem ação (fase de monetização);
  `RebirthPanel.button(id)` os entrega quando chegar a hora.
- Validado em 05/12/2026 na experiência de teste: HUD com x2, 1 Rebirth e 0%;
  painel bloqueado ("Reach Level 10"); clicar fora fechou sem dar Power; no
  Level 10 o painel acendeu ("REBIRTH!", 100%); o clique nele fez o Rebirth:
  painel fechou, Power 0, x3, 2 Rebirths; cliques valendo 3; salvo.

### Auto-clickers (`server/features/AutoClick`, `client/features/AutoClicking`)

- **Quem roda é o servidor:** com o modo `free` (4 cliques/s; era 3 até 07/12/2026) ou `op` (20/s),
  ele soma cliques no ritmo exato (`shared/core/Pacer`, que carrega a fração
  entre quadros e limita a 1 s o que vira clique depois de um travamento). Cada
  clique automático vale o mesmo que um clique à mão (`Stats.clickGain`), com o
  multiplicador do Rebirth. Ritmos em `Balance.autoClick`.
- **Somam com os cliques à mão.** Só um modo por vez; ligar um desliga o outro.
  O modo **não é salvo**: todo jogador entra em OFF.
- Só contam com o status `ready`, como o clique: pausado ou carregando, os
  cliques automáticos se perdem, sem crédito depois.
- O cliente pede com `SetAutoClick("off" | "free" | "op")` e o servidor
  responde com `AutoClickState { mode, opOwned }`. Ao iniciar, o cliente pede
  `"off"`, o que também traz se o OP está liberado.
- **Apertar muitas vezes seguidas:** o servidor aceita um número limitado de
  pedidos e descarta o excesso sem responder. Por isso o cliente envia no máximo
  um por vez dentro desse limite e guarda só a última escolha
  (`client/input/LatestSender`), para o servidor sempre acabar no modo que o
  botão mostra.
- **Na tela:** o cliente prevê os cliques automáticos no mesmo ritmo, então o
  número sobe liso; cada um tem os mesmos efeitos de um clique à mão ("+N",
  faíscas, "soco" no número), num ponto sorteado da área central da tela
  (`Theme.effects.autoArea`). Sem som, que a 20/s cansa
  (`Theme.effects.autoSound`). Os chips dos botões mostram ON/OFF.
- **Conhecido e aceito (07/12/2026):** com o auto-clicker ligado, sobretudo o
  OP, os efeitos poluem um pouco a tela. Fica assim por ora. Opções para o
  acabamento: mostrar só parte dos cliques automáticos (o Power ganho não
  mudaria), menos faíscas por clique, área menor, ou uma opção nas
  configurações para desligar os efeitos.
- Validado em 05/12/2026 na experiência de teste (com x3): Auto Click deu 9/s,
  OP Auto 60/s e desligou o gratuito; desligado, o Power parou; ao reentrar,
  ambos em OFF; o Power salvo bateu com a HUD.

> **Liberado só na experiência de teste:** o OP Auto é grátis apenas na
> "Brainrot - Dev Test" (`server/platform/Entitlements.luau`). Em qualquer
> outra experiência, inclusive o jogo público, ele aparece como não comprado.
> Na fase de monetização vira uma checagem real de Game Pass.

### Training Pads (`shared/rules/Pads`, `server/features/TrainingPads`)

- **A tabela** está em `Balance.trainingPads`: uma linha por pad, na ordem (a
  linha 1 é o pad com `Index` 1 no mapa), com os Rebirths exigidos e o
  multiplicador. As duas colunas precisam crescer; um erro de digitação impede
  o jogo de iniciar, com o motivo no Output. Um 13º pad é uma linha e um pad.
- **O servidor decide o pad ativo** pela posição do personagem (~10 vezes por
  segundo), testando a caixa `PadZone` de cada modelo com a etiqueta
  `TrainingPad` (`platform/WorldPads`). Só um ativo; bloqueado não conta; não é
  salvo. O cliente recebe `PadState { pad }` quando muda.
- **Passivo:** em cima de um pad ativo o jogador também ganha Power sem fazer
  nada, `Balance.padPassive.perSecond` = 3 vezes por segundo, cada vez valendo
  um clique naquele pad. Soma com os cliques à mão e os auto-clickers. Na tela
  um "+36/s" ao lado do Power (pulando a cada ganho) e faíscas subindo do pad,
  sem efeitos sobre a tela.
- **Clique = base × Rebirth × Pad**, à mão e automático. A regra está no
  `Stats.clickMultiplier(data, pad)`, a mesma no servidor e na previsão.
- No Roblox o próprio cliente move o personagem: um trapaceiro poderia se
  teletransportar para um pad, mas só os já liberados contam.
- **Visual** (`client/world/PadVisuals`, só no cliente, o mapa não é alterado):
  sobre cada pad um texto que sempre encara a câmera, "X3 POWER" e
  "2 Rebirths", este com brilho vermelho (bloqueado) ou verde (liberado) pelos
  Rebirths do próprio jogador; superfície cinza ou ciano; no pad em que se
  está, anéis pulsando do centro às bordas e faíscas. O número e a placa fixos
  do mapa são escondidos. Aparência em `Theme.pads`, textos em `Labels.pad`;
  o que cada pad mostra é a conta pura `state/PadView`.
- O **melhor pad desbloqueado** pelo jogador é dourado, com "X6 POWER" em
  dourado e uma pequena etiqueta **BEST**.
- **Textos sobrepostos:** o de trás fica um pouco transparente (55% visível,
  com transição suave; mais fraco que isso parecia um pad desligado), para o da
  frente ser lido. O melhor pad nunca apaga; o pad em que se está só apaga
  quando se sobrepõe ao melhor (o BEST ganha). A conta é
  `PadView.faded` (pura), refeita a cada 0,1 s, com a folga do contorno e do
  brilho (`Theme.pads.overlapMargin`).
- **Pedido para depois (08/12/2026), ainda não feito:** o pad em que o jogador
  está deve **emitir luz de verdade** (não só o desenho dos anéis), brilhante e
  bonito à noite, junto do ciclo de dia e noite. Caminhos a avaliar: material
  `Neon` na superfície e uma `SurfaceLight`/`PointLight` ligada só no pad
  ativo, no cliente.
- Ao iniciar, o servidor avisa no Output sobre pads com `Index` repetido ou
  fora da tabela, ou sem `PadZone`.
- Atenção: em `BillboardGui`, `ExtentsOffsetWorldSpace` é em frações do
  tamanho da peça, não em studs; para studs use `StudsOffsetWorldSpace`.
- Validado no mapa real em 08/12/2026: os 12 pads reconhecidos, detecção nos
  três níveis, pads 1 e 2 com o multiplicador, o passivo e as bolhas.
- **Pads de teste** (para places sem o mapa), só durante o Play, na Command
  Bar do **servidor**:

  ```lua
  require(game.ServerStorage.UnitTest.Fixtures.TrainingPads).run()
  ```

  Cria os pads 1 a 3 perto do spawn; somem no Stop e nada é salvo.
- Validado em 07/12/2026 na experiência de teste (4 Rebirths, x5): no pad 1 o
  chip foi a x15, 2 cliques somaram 30 e o Auto Click deu 45/s; no pad 2
  (bloqueado) e fora dos pads voltou a x5.

### Bolhas de Power (`shared/rules/Bubbles`, `server/features/Bubbles`)

- **Só em cima de um Training Pad.** A cada `rollInterval` (1 s) cada tipo
  sorteia a sua chance (x2 10%, x3 5%, x5 2,5%, x10 1%); no máximo 3 ao mesmo
  tempo (as raras têm preferência); cada uma dura 5,5 s.
- **Garantia:** ao menos uma a cada 10 s em cima de pads (o tempo não zera ao
  sair); o multiplicador dela sai num segundo sorteio ponderado (`weight`).
  Tudo em `Balance.bubbles`.
- **O servidor sorteia e valida a coleta:** a bolha existe, é do jogador, não
  venceu (aceita até 0,75 s de atraso da rede), não foi coletada antes e ele
  continua num pad. Vale o multiplicador dela em cliques (Rebirth e pad
  incluídos). Sair do pad remove as bolhas.
- Remotes: `BubbleSpawned { id, multiplier, lifetime }`, `BubblesCleared` e
  `CollectBubble(id)` (limite 6 seguidos, 4 por segundo).
- Um script poderia coletar cada bolha ao aparecer; isso não rende mais que um
  jogador perfeito.
- Validado em 07/12/2026 na experiência de teste (x15): uma bolha x10 deu 150
  de uma vez; coletá-la de novo não deu nada; sair do pad enviou a limpeza.
- **Visual** (`client/ui/BubbleLayer`, ligado por `client/features/Bubbling`):
  bolhas redondas e translúcidas nas duas faixas ao lado do personagem, sem se
  sobrepor; cor e tamanho pelo multiplicador (a x10 com anel de brilho);
  flutuam, piscam no último 1,5 s e estouram **ao apertar** (anel, faíscas, som
  provisório e o ganho em destaque). A bolha é um botão, então o clique nela
  não vira clique no mundo. Aparência em `Theme.bubbles`, textos em
  `Labels.bubble`. Controle (gamepad) ainda não estoura bolhas (a decidir).
- **PENDENTE (pedido em 08/12/2026):** fade in ao aparecer e fade out ao
  desaparecer. Hoje a bolha surge e some de uma vez (inclusive ao vencer e ao
  sair do pad); só o piscar avisa que vai sumir.

### Combate nos Stages (`server/features/Fighting`, `client/features/Fighting`)

- **Salas:** `server/platform/WorldStages` lê os modelos com o tag `StageRoom`
  (`StageIndex`, `RoomVolume`, `EnemySpawn_1..8`, `BossSpawn`). Uma sala que
  não bate (índice repetido, sem volume, spawns de menos) gera aviso ao iniciar.
- **Horda privada:** cerca de 10 vezes por segundo o servidor vê em que sala
  cada jogador está. Ao entrar, cria uma horda só dele (5 a 8 inimigos nos
  spawns, vida de `Stages.enemyHealth`); ao sair, a horda some (a etapa 4 vai
  guardar a horda vencida até o fim da jornada). Ninguém mais a vê: os
  inimigos existem só no servidor e no cliente do dono.
- **Golpes:** o cliente manda `Strike("light" | "heavy")` quando o próprio
  relógio deixa; o servidor confere com a mesma regra (`shared/rules/Combat`)
  e acerta todo inimigo a até `Balance.combat.radius` do personagem. Golpe no
  vazio conta (gasta a espera); golpe cedo demais não acontece nem fica
  guardado. Folga de 0,1 s para o atraso da rede, contada como se tivesse
  chegado na hora (o ritmo nunca passa da regra).
- **Auto-clicker:** ligado, dá golpes leves sozinho quando há inimigo ao
  alcance; nunca golpeia o vazio.
- **Atraso de rede (etapa 8, 10/12/2026):** um golpe que chega adiantado em
  até 0,2 s conta e é registrado no **primeiro instante em que era
  permitido** (`Combat.readyAt`), nunca depois (antes, era registrado 0,1 s
  tarde, e quem clicava no ritmo máximo perdia perto de 1 golpe em cada 4) e
  nunca antes (o ritmo nunca passa da regra). Medido no simulador de rede do
  Studio, com 40 golpes no ritmo máximo: conexão limpa (ping 1–7 ms), 4G
  (~127 ms) e 3G (~396 ms), **40 de 40 aceitos** nos três. O usuário jogou
  no 3G e conseguiu desviar dos golpes de perto, dos tiros e da pancada do
  boss: nenhuma compensação extra foi necessária.
- **Entrada:** clique esquerdo (ou toque, ou R2) é golpe leve **e** continua
  dando Power; clique direito curto, sem arrastar, é golpe pesado (arrastar
  gira a câmera); no controle, L2. O clique direito **não** dá Power
  (decidido em 08/12/2026). No celular, os botões Light e Heavy da HUD.
- **Na tela** (`client/world/CombatVisuals`, `client/ui/CombatHud`): inimigos
  provisórios (cubo vermelho com olhos) com barra de vida; ao acertar, piscam
  e o dano sobe (branco no leve, laranja e maior no pesado); o derrotado
  encolhe e some; um anel no chão mostra o alcance a cada golpe. Painel
  "STAGE N" com uma bolinha por inimigo e os botões Light/Heavy com a espera.
  Aparência em `Theme.combat`, posições em `HudLayout.combat`, textos em
  `Labels.combat`.
- Remotes: `StageState { stage, enemies }`, `EnemiesHit { kind, auto, damage,
  hits }` e `Strike(kind)` (limite 6 seguidos, 6 por segundo).
- Validado em 08/12/2026 na experiência de teste, no Stage 1 (aprovado pelo
  usuário com alcance de 10 studs e intervalo de 0,25 s entre leve e pesado).
- **Inimigos** (`server/features/EnemyBrain`, regras puras; números em
  `Balance.enemies`): uns 30% atiram (`stages.enemies.shooterShare`), o resto
  luta de perto. Perseguem o jogador dentro da sala, mantêm distância entre si
  e das paredes, e nunca saem da sala. O de perto chega a `reach`, **prepara o
  golpe** por `windup` (incha e fica amarelo na tela: dá para se afastar) e
  acerta se o jogador ainda estiver a `hitReach`. O atirador fica a uns
  `range` e atira a cada `fireEvery`; o tiro voa reto e acerta a
  `projectileRadius` do jogador (pequeno, a favor do jogador). O primeiro
  ataque de cada um sai em momentos diferentes (`firstAttack`). Dano:
  `Stages.enemyDamage` × `damageFactor` do tipo.
- **Vida** (servidor, em BigNum): cheia ao entrar na sala; máximo segue o
  Power; recupera 15%/s a partir de 1,5 s do último golpe (todo golpe conta,
  até no vazio; apanhar não interrompe). Barra verde "HP" acima do Power, que
  brilha com "+15%/s" ao recuperar e fica vermelha abaixo de 30%; um flash
  vermelho na tela a cada golpe recebido.
- **Morte:** com vida zero o personagem fica parado e abre "You Died!":
  RETURN (spawn, horda descartada), REVIVE (pago: vida cheia no lugar; a horda
  espera 1,5 s) e CLEAR THIS STAGE (pago: o resto da horda some, depois
  revive). Os pagos passam por `Entitlements` (`revive`, `clearStage`): grátis
  só na experiência de teste até a monetização.
- Remotes novos: `EnemiesMoved`, `EnemyAction`, `ProjectileFired`,
  `PlayerHit`, `HealthState` e `DeathChoice(choice)` (limite 3 seguidos, 1 por
  segundo).
- **Jornada** (`shared/rules/Journey`, no servidor dentro de `Fighting`):
  entrar no Stage 1 vindo da praça começa a jornada e enche a vida. Vencer a
  horda inteira do Stage N o conclui **nesta jornada** (fica vazio até a
  próxima), abre o N + 1 e salva `highestStageCleared`. Sala que a jornada
  ainda não abriu não dá nada (sem horda, sem pads): a posição do personagem
  não é confiável, então a ordem é conferida no servidor. Fugir de um Stage
  com horda viva a reinicia; o corredor entre salas não encerra a jornada.
- **Return Pads:** só funcionam depois que o Stage deles foi concluído na
  jornada; pagam os troféus **daquele Stage** × o multiplicador do pad (não há
  troféus pendentes), encerram a jornada e levam ao spawn da praça. Os pads 2x
  e 10x passam por `Entitlements` (`returnPad2x`, `returnPad10x`): grátis só
  na experiência de teste. Voltar a pé para a praça ou morrer e escolher
  RETURN também encerram a jornada, sem perder nada.
- **Na tela** (`client/features/Journeying`, `client/world/RouteVisuals`,
  `client/ui/Banner`): a saída de cada sala tem uma barreira vermelha local
  (só o próprio jogador a encontra) até o Stage ser concluído; sobre cada
  Return Pad, "+26" em dourado quando paga, cadeado quando não; faixa "STAGE 3
  CLEAR!" com o que o pad paga e o Stage aberto; "+26 TROPHIES" ao receber;
  painel "STAGE 3 CLEAR". Durante a jornada, STAGES e Rebirth ficam cinza com
  cadeado (o servidor também recusa o Rebirth). O contador de troféus segue os
  dados.
- **Bosses** (decididos em 10/12/2026; comportamento no `EnemyBrain`, números
  em `Balance.enemies.boss`, provisórios): nos Stages de boss com horda, o
  boss aparece no `BossSpawn` da sala depois que a horda cai (sozinho: desde
  o começo). Tem `healthFactor` × a vida de um comum (uns 20 golpes leves),
  dá `damageFactor` × o dano, anda devagar e, abaixo de `fastBelow` da vida,
  fica mais rápido e ataca mais. **Pancada em área:** incha e um círculo
  vermelho no chão mostra a área por `slam.windup` s; quem sair escapa.
  **Leque:** `volley.shots` tiros (`shotsFast` quando rápido) a cada
  `volley.every` s. O Stage só conclui com o boss vencido; vencê-lo paga na
  hora `Stages.bossReward` (50% da recompensa base do pad, arredondado para
  baixo) sem voltar à praça. CLEAR THIS STAGE depois de morrer conclui o
  Stage mas não paga o boss. Na tela: forma 3× maior, barra "BOSS" sob o
  painel do Stage e a faixa "BOSS DEFEATED!" com o que foi pago e o que o pad
  paga. Remotes: `BossSpawned { enemy }`, `BossDefeated { stage, amount }`.
- **PENDENTE para o polimento (pedido em 10/12/2026):** melhorar o visual da
  faixa "STAGE N CLEAR!" e tocar um som quando o Stage é concluído.
- **PENDENTE para o polimento (pedido em 10/12/2026):** a barreira vermelha da
  saída, durante a luta, deve ficar um pouco mais visível; e as placas físicas
  "STAGE N" sobre as portas devem virar texto 2D na tela, do tipo
  "STAGE X - Recommended Power: Y".
- Remotes novos: `JourneyState { active, cleared }`, `StageCleared { stage,
  trophies, nextStage }`, `TrophiesCollected { stage, amount, multiplier }`.

### TELEPORT (`shared/rules/Destinations`, `server/features/Teleporting`, `client/ui/TeleportPanel`)

O botão STAGES virou **TELEPORT** (decidido em 10/12/2026). Ele abre um painel
com uma aba por mundo (hoje só o World 1, lido do `WorldId` das salas) e uma
grade com os Stages que existem no mapa: número, Power recomendado, quanto o
Return Pad paga e a marca BOSS. A regra é a da especificação: **grátis para
qualquer Stage anterior ao último concluído**; os outros ficam cinza com
cadeado, e uma linha explica a regra. O servidor confere tudo (o destino
existe, está aberto, o jogador está vivo e fora de jornada), começa a jornada
naquele Stage com a vida cheia (`Fighting.beginAt`) e leva o personagem ao
`Arrival` da sala. O teleporte não dá nada por si. Durante a jornada o botão
some. Cada destino tem um id (`World1:stage:3`) e um tipo; um lugar novo é
um tipo novo em `Destinations` e no `Teleporting` (onde chega), sem mexer no
painel nem no remote. Remotes: `TeleportCatalog { worlds }` ao entrar e
`Teleport(id)`. O visual do painel é uma primeira versão, a melhorar depois.

### Ferramentas de teste (`server/features/TestTools`)

Definem o Power ou os Rebirths na hora, para testar Stages altos. Só funcionam
na experiência de teste (`Entitlements`: `testTools`). **Nunca salvam**
(decidido em 08/12/2026): o primeiro uso congela a sessão do jogador
(`PlayerSessions.freeze`), que continua renovando a trava mas não grava mais
dados; o registro guardado fica como estava, e tudo o que acontecer depois
nessa sessão se perde ao sair.

Durante o Play, na Command Bar do lado do **servidor**:

```lua
game.Players:GetPlayers()[1]:SetAttribute("TestPower", "4e5")
game.Players:GetPlayers()[1]:SetAttribute("TestRebirths", 8)
game.Players:GetPlayers()[1]:SetAttribute("TestHighestStage", 6)
game.Players:GetPlayers()[1]:SetAttribute("TestTrophies", "1e6")
game.Players:GetPlayers()[1]:SetAttribute("TestUpgrade", "damage=5, moveSpeed=12")  -- "id=level", vários separados por vírgula
-- Cada atributo UMA vez por comando: o Roblox avisa a mudança depois que o comando termina,
-- então o mesmo atributo duas vezes no mesmo comando só aplica o último valor.
```

### Ciclo de dia e noite (`shared/world/DayCycle`, `client/world/DayNight`)

**Puramente cosmético.** Nenhum sistema pode ler o ciclo para decidir
progressão, recompensas, dificuldade, movimento, spawn ou disponibilidade.

- `DayCycle` tem só funções puras: `clockAt(serverTime)` dá a hora do jogo e
  `sample(clock)` a iluminação (mistura suave de noite, amanhecer, meio-dia e
  entardecer). O ciclo dura 24 min reais: 3 de amanhecer, 13 de dia, 3 de
  entardecer e 5 de noite.
- `DayNight` (cliente) aplica a luz no `Lighting` local a cada 0,1 s, usando
  `workspace:GetServerTimeNow()`; por isso todos veem o mesmo céu, sem rede.
- Dentro de uma sala com o tag `StageRoom` (corredor de entrada incluído), a
  luz vai em 1,5 s para um ajuste fixo (`DayCycle.stage()`, o meio-dia às 14h)
  e volta ao ciclo ao sair.
- Durante esse fade o Sol percorre o céu **sempre para frente no tempo**
  (`DayCycle.sweepClock`): entrar de noite é um nascer do Sol em time-lapse e
  sair é um pôr do Sol, em vez de o relógio correr para trás. A transição de
  cores continua em 1,5 s. Exceção deliberada: se o destino está só um pouco
  atrás (até `MAX_RETREAT` = 6 h, por exemplo plaza às 15h indo para as 14h), o
  Sol recua esse pouco, porque ir "para frente" seria girar quase um dia em 1,5 s.
  Entrada e saída têm arcos próprios; se o jogador inverter o sentido no meio do
  fade, a posição do Sol salta para o arco do novo sentido (as cores seguem
  contínuas).
- O meio-dia é igual à luz salva no mapa pelo `tools/mapbuild/blockout.luau`.
  Se mudar um, mude o outro. A prévia no Studio (`tools/mapbuild/previews.luau`)
  repete esses valores.
- Os rótulos das placas usam `LightInfluence = 0` (legíveis a qualquer hora);
  a tela de estática do smartphone usa `LightInfluence = 1` de propósito, para
  não brilhar à noite. A noite tem um piso de luz ambiente e exposição;
  `DayCycle_Test` confere esse piso, a continuidade, a periodicidade do relógio
  e a diferença mínima entre dois relógios de servidor próximos.
- A lógica do `DayNight` que não depende de Instâncias fica no `DayCycle` e é
  testada lá: `stepWeight(peso, alvo, dt, duração)` calcula o fade da sala
  (duração, limites, simetria) e `insideBox(cframe, metade, posição)` diz se o
  jogador está dentro da caixa de um `StageRoom` (bordas incluídas). O que
  continua sem teste automatizado é a ligação com o Roblox: escrita em
  `Lighting`, criação dos efeitos, cadência do Heartbeat, `StreamingEnabled` e
  a aparência. Isso se confere em Play.

### Return Pads no mapa (`tools/mapbuild/blockout.luau`)

Desenho aprovado em 02/12/2026, igual nos três pads de cada Stage (30 no mapa):

- **Face:** SmoothPlastic de 7 studs. Gratuito `#FFC21C`, 2x magenta, 10x ciano.
  Não usar Neon: o brilho desloca o dourado para limão.
- **Anel e moldura:** anel fino `#2A2430` entre a face e a moldura clara, que
  tem 0,25 stud.
- **Luz:** uma `PointLight` fraca (alcance 5, brilho 1,5, branco quente, sem
  sombras) a 2 studs acima do pad, num `Attachment`. Mantém o ouro dourado na
  sombra da parede sem tingir as paredes (com alcance maior e luz colorida a
  parede ficava esverdeada).
- **Texto:** `BillboardGui` flutuando a **8,5 studs** acima do pad, sempre de
  frente para a câmera. Tamanho fixo no mundo (8 x 2,2 studs), fora de
  `AlwaysOnTop` (as paredes o ocultam), com `LightInfluence = 0` e `MaxDistance`
  120. Texto branco em GothamBlack com contorno `UIStroke` `#2A2430` (4 px,
  opaco) e um halo na cor do pad, feito de três `TextLabel` atrás com
  `UIStroke` de 26, 18 e 10 px e transparência 0,9, 0,8 e 0,62.
- **Por que flutuante:** o pad fica deitado e é visto de cerca de 11°, o que
  achata um texto na superfície a poucos pixels (esticar o texto ajudou de
  perto, mas não de longe). O `BillboardGui` lê a ~40 studs.
- **Altura (03/12/2026):** 8,5 studs deixa o texto acima da cabeça de um avatar
  padrão sobre o pad (~5,9 studs); 5,6 cobria a cabeça. Revisar quando o tamanho
  dos Brainrots estiver definido: o mapa reserva até 8 studs de altura para eles.

Alterações feitas no mapa à mão (sem regenerar) devem ser espelhadas no
gerador, e vice-versa. O gerador não foi reexecutado para este desenho: a
conferência foi feita no mapa aberto (30 pads, propriedade por propriedade).

## Dados dos jogadores (`server/platform/PlayerData`)

| Módulo | Responsabilidade |
|---|---|
| `Schema` | Formato dos dados, validação e migrações |
| `SessionStore` | Trava de sessão e escrita atômica; não repete nem espera |
| `PlayerSessions` | Estados, tentativas, autosave e saída do jogador |
| `PlayerDataRuntime` | Lógica do serviço (jogadores, remotes, desligamento, `UpdateAsync`), com dependências injetadas |
| `PlayerDataService` | API para o jogo; só liga o runtime ao Roblox. **Único módulo que alcança DataStores** |
| `StateSender` | Decide **quando** o estado (`PlayerState`) vai ao cliente; não toca em persistência, trava, pausa ou save |
| `Config` | Todos os prazos, com verificação das relações entre eles |

Para outras partes do servidor: `get(player)` retorna dados somente leitura, ou
`nil` quando o progresso está bloqueado. `update(player, mutator)` é a única
forma de alterar progresso: retorna `false` sem executar o `mutator` fora do
estado `ready`, e não altera nada se ele falhar, fizer yield ou gerar dados
inválidos. **Toda ação que mude progresso (ou cobre algo) deve passar por ela
e tratar o retorno `false`.**

**Envio do estado ao cliente (`StateSender`).** Mudança de status ou de motivo
(carregando, pronto, pausado, falha) e pedidos explícitos (`RequestSync`,
"Tentar novamente" recusado) saem **na hora**. Mudança só nos dados sai na
hora se o último envio tiver pelo menos `Config.replicationInterval` (0,1 s);
senão é agrupada num único envio no fim desse intervalo. O intervalo é um
espaçamento **mínimo**, não uma promessa de N envios por segundo. Cada envio lê
o estado **atual** no momento em que sai, então nunca é mais antigo que o
anterior e a última mudança sempre chega. Quando o jogador sai, o que estava
agendado para ele é descartado; numa nova entrada ele é outro objeto `Player`,
que um agendamento antigo nunca alcança. Medido em 04/12/2026 na experiência de
teste: 20 cliques/s geraram ~9 envios/s; cliques espaçados chegaram com a
latência base (~0,05 s); com cliques rápidos, a espera extra ficou dentro da
janela de 0,1 s.

Regras de integridade:

- Não existe perfil temporário. Perfil padrão só nasce de uma leitura bem
  sucedida que não encontrou nada.
- Registro corrompido, de versão mais nova ou com migração falha não é escrito.
- Só a sessão dona da trava escreve.
- Uma escrita que retorna erro pode ter sido gravada; o código considera isso.

Estados: `loading` (até 5 tentativas), `ready`, `paused` (240 s sem confirmar
um save) e `failed` (nova rodada só a pedido do jogador, após 30 s). Autosave a
cada 60 s.

### Pausa por falha ao salvar

- O prazo de 240 s conta a partir do **início** do último save confirmado, e é
  conferido em toda leitura e alteração, não só no laço periódico.
- Pausado, o servidor mantém os dados em memória e tenta salvar a cada 15 a
  20 s, sem limite de tentativas enquanto o jogador permanecer. (O limite de
  tentativas vale para o carregamento e para o save final na saída.)
- A liberação exige um save confirmado que seja **recente** (iniciado há menos
  de 240 s) e **completo** (com exatamente os dados em memória). Uma requisição
  que retorna erro não conta, mesmo que tenha sido gravada.
- Só há uma requisição por jogador por vez. Enquanto uma não retorna, não há
  nova tentativa, e o jogador continua pausado.
- Se outro servidor tiver assumido a trava, o estado vira `failed` e a cópia em
  memória é descartada **sem ser gravada**.
- Se o jogador sair pausado, há até 5 tentativas de save final. Se todas
  falharem, as alterações desde o último save confirmado são perdidas.

### Limitação conhecida: trava de 300 s

Se um servidor cair sem liberar a trava, o jogador fica **bloqueado por até
300 s**. As tentativas automáticas duram cerca de 30 s, então ele pode precisar
usar "Tentar novamente" várias vezes. A escolha prioriza evitar duas sessões
simultâneas.

O prazo é `lockTimeout` em `PlayerData/Config.luau`. O servidor não inicia se
ele não superar `leaseTimeout` em pelo menos 60 s. Aumentar é seguro. Antes de
reduzir, considere que servidores antigos continuam com os valores antigos
durante uma atualização: o novo `lockTimeout` precisa superar em 60 s o
`leaseTimeout` de **todas as versões ainda ativas**.

A comparação da trava usa `os.time()` de servidores diferentes; a margem de
60 s também cobre pequenas diferenças entre esses relógios.

Ao mudar o formato, aumente `Schema.VERSION` e adicione a migração. Não troque
o nome do DataStore.

**Formato atual: versão 4.**

| Campo | Conteúdo |
|---|---|
| `meta.createdAt` | Quando o perfil foi criado (Unix) |
| `meta.sessionCount` | Sessões abertas até agora |
| `stats.power` | O Power, como texto do `BigNum` (`"0e0"` é zero). O Level é calculado dele, nunca guardado |
| `stats.rebirths` | Rebirths feitos até agora (número inteiro) |
| `stats.trophies` | Troféus, como texto do `BigNum` |
| `stats.highestStageCleared` | Maior Stage já concluído (0 = nenhum) |

A migração 1 → 2 só acrescenta `stats.power = "0e0"` e mantém o resto. Um
registro v1 que já tenha `stats` é recusado e fica intocado. Validada em
04/12/2026 contra o DataStore real na experiência de teste: o registro v1
virou v2 no primeiro Play, com `createdAt` e `sessionCount` preservados.

A migração 2 → 3 só acrescenta `stats.rebirths = 0` e mantém o Power e o
resto. Um registro v2 que já tenha `rebirths` é recusado e fica intocado.
Validada em 05/12/2026 na experiência de teste: o registro v2 (Power 313)
virou v3 no primeiro Play, com o Power preservado.

A migração 3 → 4 só acrescenta `stats.trophies = "0e0"` e
`stats.highestStageCleared = 0` e mantém o resto. Um registro v3 que já tenha
um desses campos é recusado e fica intocado. Ainda não rodou contra o
registro real da Dev Test: isso acontece no primeiro Play com este código.

Nos testes, dados "válidos" nascem de `Schema.default` (versão atual); só os
testes de migração semeiam versões antigas de propósito.

Em um place não publicado, ou sem acesso do Studio à API, o jogo fica
bloqueado na tela de falha. Isso é intencional.

### Teste de persistência real: **aprovado (6 de 6 cenários)**

Executado em 03/12/2026 no Studio, na experiência de teste `Brainrot - Dev
Test` (privada, separada), com o código atual sincronizado pelo Rojo e um
DataStore **real**. Ficaram confirmados: carregar, salvar (autosave), o retorno
do `UpdateAsync`, liberar a trava no Stop (o `BindToClose` faz o save final), a
expiração da trava de 300 s e o bloqueio de um registro inválido sem gravar por
cima.

| # | Resultado |
|---|---|
| 1 | Aprovado. Sem registro anterior; o primeiro Play criou `session`, `schemaVersion` 1, `createdAt`; tela de bloqueio desligada; nenhum aviso |
| 2 | Aprovado. Após ~2 min, `session.updatedAt` avançou e `sessionCount` passou a 1 |
| 3 | Aprovado (04/12/2026). Código publicado na experiência de teste; 4 entradas pelo cliente do Roblox, saindo e entrando logo em seguida: nenhuma tela de erro, `sessionCount` subiu exatamente 4 (de 4 para 8), `createdAt` igual, trava liberada ao sair. O `JobId` não fica no registro, então não se sabe se o Roblox usou servidores diferentes |
| 4 | Aprovado. O Stop liberou a trava (`session` ausente, dados preservados); o novo Play carregou sem aviso, nova sessão, `createdAt` igual, `sessionCount` 2 no primeiro autosave |
| 5 | Aprovado. 5 tentativas com `locked` e a tela "aberto em outro servidor"; após os 300 s, "Tentar novamente" assumiu a trava com os mesmos dados |
| 6 | Aprovado. Uma única tentativa (`corrupt unrecognized record`), tela de bloqueio, registro intacto também após o Stop; restaurado, carregou normalmente |

Teste extra (04/12/2026), saída com o servidor ativo: em Play, o jogador foi
expulso pelo servidor (`Kick`) enquanto o servidor continuava rodando. A trava
foi liberada em cerca de 2 s pela saída do jogador (não pelo desligamento),
com os dados intactos; o Stop seguinte, sem jogadores, não gravou nada.

Estado final do registro de teste: sem trava, `schemaVersion` 1, `sessionCount` 10.

Observação: o `sessionCount` incrementado ao abrir só chega ao DataStore no
primeiro save da sessão (autosave ou saída), não no carregamento.

Com os seis cenários aprovados, a fase 2 está liberada.

> Com o acesso à API habilitado, **qualquer Play grava dados reais**, mesmo um
> Play feito para outra coisa. Use somente a experiência de teste.

#### Preparação

Use uma **experiência separada**: places de uma mesma experiência compartilham
DataStores. Se ela já estiver publicada, confira os itens 3 a 5 e **publique a
versão atual** (*File → Publish to Roblox*): a versão publicada não acompanha o
Rojo sozinha.

A experiência de teste `Brainrot - Dev Test` já existe (privada): abra o place
dela da nuvem no Studio e siga a partir do item 3. Para criar outra:

1. Faça uma cópia de `map/brainrot-world.rbxl` **fora do repositório** e abra a cópia.
2. *File → Publish to Roblox As*, criando uma experiência nova e privada.
3. Habilite *Game Settings → Security → Enable Studio Access to API Services*.
4. Rode `rojo serve`, conecte o plugin e confira o código no Explorer. Para o
   jogo publicado (cenário 3), publique **depois** dessa conferência.
5. Não salve o place de teste por cima de nenhum `.rbxl` do repositório.

#### Como ler o resultado

Um carregamento bem-sucedido **não gera log**. O sinal é a tela de bloqueio
sumir, sem avisos `[PlayerData]` no Output. Cada tentativa que falha gera
`[PlayerData] load N/5 ... failed: <motivo>`.

Para ver o registro, durante o Play, no contexto do **servidor** (aguarde 5 s
após uma escrita, por causa do cache de leitura):

```lua
local store = game:GetService("DataStoreService"):GetDataStore("PlayerData")
local record = store:GetAsync("player_" .. game.Players:GetPlayers()[1].UserId)
print(game:GetService("HttpService"):JSONEncode(record))
```

`session` presente significa trava ativa; ausente, trava liberada.

#### Cenários

| # | Passos | Passa se |
|---|---|---|
| 1 | Play pela primeira vez; ver o registro | Tela some; há `session`; `schemaVersion` é 1 |
| 2 | Ficar mais de 70 s em Play; ver o registro | `data.meta.sessionCount` aparece atualizado e `session.updatedAt` avança (autosave) |
| 3 | No jogo publicado, no cliente do Roblox, sair e entrar imediatamente, várias vezes | Sempre carrega (no máximo após novas tentativas); `createdAt` não muda; `sessionCount` não volta atrás |
| 4 | Stop e novo Play | Carrega sem aviso `[PlayerData] load`; `createdAt` igual; `sessionCount` +1 |
| 5 | Trava abandonada (abaixo) | Bloqueado com `locked`; carrega após 300 s com os mesmos dados |
| 6 | Registro inválido (abaixo) | Uma única tentativa com `corrupt`; registro intacto; carrega após restaurar |

O cenário 3 não garante que o Roblox use outro servidor. Para confirmar, compare
`game.JobId` entre as entradas.

#### Cenários 5 e 6: editar o registro de teste

Rode **somente na experiência de teste, com o Play parado**, na Command Bar, e
**uma vez só** (se rodar de novo, a verificação recusa, o que é esperado). Os
comandos recusam agir fora do estado esperado; foram usados contra o DataStore
real em 03/12/2026. Pelo MCP do Studio a escrita é recusada (`Access forbidden`)
enquanto a permissão *Save & load data → `universe-datastores.objects:update`*
estiver desligada; a Command Bar não depende dela.

`edit` avisa se nada mudou: quando a verificação recusa, o `UpdateAsync` não
grava e retorna `nil`.

```lua
local store = game:GetService("DataStoreService"):GetDataStore("PlayerData")
local key = "player_" .. game:GetService("StudioService"):GetUserId()

local function edit(change)
	local result = store:UpdateAsync(key, function(record, info)
		change(record)
		return record, info:GetUserIds(), info:GetMetadata()
	end)
	print(if result then "alterado" else "NADA FOI ALTERADO")
end

-- Cenário 5: imita a trava deixada por um servidor que caiu.
edit(function(record)
	assert(record and record.session == nil, "trava ativa ou registro inexistente")
	record.session = { id = "teste-abandonada", updatedAt = os.time() }
end)
```

Depois entre em Play. Não há o que restaurar: após 300 s, "Tentar novamente"
assume a trava. Isso testa a expiração, mas não simula a perda de dados desde o
último autosave em uma queda real.

Para o cenário 6, use a mesma preparação (`store`, `key`, `edit`) e:

```lua
edit(function(record)
	assert(record and record.session == nil and record.schemaVersion == 3, "estado inesperado")
	record.schemaVersion = "teste-corrompido"
end)
```

Entre em Play, confira o bloqueio e que o registro não mudou, pare o Play e
**restaure**:

```lua
edit(function(record)
	assert(record and record.schemaVersion == "teste-corrompido", "nada a restaurar")
	record.schemaVersion = 3
end)
```

(`3` é o `Schema.VERSION` atual; ajuste se ele tiver mudado.)

A pausa por falha ao salvar não tem roteiro real: não há forma confiável de
provocar a indisponibilidade do DataStore. Ela está coberta só por simulação.

## Testes

Os testes não usam DataStore. Novos casos vão em
`tests/Cases/<Modulo>_Test.luau`. O filtro opcional escolhe pelo nome do módulo
de teste, por exemplo `("BigNum")`.

**Em modo de edição, sem Play (recomendado):** os scripts do jogo não rodam,
então nada é salvo. Na Command Bar:

```lua
require(game.ServerStorage.UnitTest.RunIsolated)()
```

O `RunIsolated` compila o código **atual** de cada módulo a cada execução. Não
use o `RunUnitTest` direto em modo de edição: ali o `require` guarda módulos
entre execuções e a suíte pode aprovar código antigo. A exceção é o próprio
`RunIsolated`: se ele mudar, reabra o place.

**Em Play, no contexto do servidor:**
`require(game.ServerStorage.UnitTest.RunUnitTest)()`. O jogo também roda; com o
acesso à API habilitado, isso **grava dados reais**.

Confira no total se os casos novos foram executados, e no Explorer se o Rojo
entregou as mudanças.

**Tempo e pausas.** O limite padrão é de 60 s por caso (o
`PausedSaving_Test` simula horas de relógio falso, um quadro por passo, e leva
~15 s). Laços longos **pausam** (`task.wait()`) a cada 10.000 repetições: sem
pausa, o Studio fica congelado e, quando a suíte roda pelo MCP do Studio, a
conexão cai ("Target is not reachable"). Isso aconteceu em 04/12/2026 com os
laços de 100.000, 20.000 (dois) e 200.000 repetições do `BigNum_Test` e do
`NumberFormat_Test`; a pausa não muda o que os testes verificam. Ao escrever um
teste com laço longo, faça o mesmo. Depois da correção, a suíte completa passou
na janela da experiência de teste aberta da nuvem: **159 de 159 em 47 s**.

### Integração dos dados do jogador

`PlayerDataIntegration_Test` executa o `PlayerDataRuntime` de produção, iniciado
pelo `Bootstrap`, com jogadores, remotes, desligamento, relógio e DataStore
falsos (os valores passam pelo JSON do Roblox). Cobre entrar, carregar, alterar,
salvar, sair, voltar em outro servidor, trava, falhas, pausa e desligamento.

**Não cobre:** o DataStore real, os eventos reais de `Players` e `BindToClose`,
os `RemoteEvent` reais, o cliente, nem as poucas linhas de ligação em
`PlayerDataService` (conferidas só pela análise de tipos).

### Análise de tipos

A referência é o **novo verificador** (`LuauSolverV2`), no qual `src` passa sem
diagnósticos (`luau-lsp` 1.70.1). Os arquivos de `tests` não são `--!strict` e
não são analisados.

```bash
rojo sourcemap default.project.json --include-non-scripts --output sourcemap.json
luau-lsp analyze --flag:LuauSolverV2=true --sourcemap=sourcemap.json --definitions=<globalTypes.d.luau> src
```

O verificador **antigo não passa**: ele não entende o modificador `read`, usado
para declarar campos somente leitura, e a partir daí deixa de reconhecer os
tipos inteiros. Um editor configurado com ele mostrará muitos erros que o novo
não aponta; habilite o novo verificador no editor.

`Main.server` e `Main.client` ainda usam `:: any` ao montar a lista do
`Bootstrap`, então a análise não confere essas ligações.

O Roblox trata números subnormais (abaixo de cerca de `2.2e-308`) como zero.
