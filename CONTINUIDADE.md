# Brainrot Evolution — relatório de continuidade

Escrito em 08/12/2026 para uma nova sessão de trabalho. Resume o que foi feito,
como trabalhamos e onde paramos. O detalhe de cada sistema está no
[README.md](README.md); as regras do jogo, na
[especificação](brainrot_evolution_scope.txt).

---

## 1. O projeto

Jogo de progressão/clicker no Roblox, temática Brainrot. Luau com `--!strict`,
sincronizado por Rojo 7.7.1 (via `rokit`).

| Item | Valor |
|---|---|
| Branch de trabalho | `fases-0-1` (a `main` ainda está no primeiro commit) |
| Experiência de teste | `Brainrot - Dev Test` (universo `10780131646`, privada) |
| Mapa aprovado | `map/brainrot-world.rbxl` (12 Training Pads, sem scripts) |
| Arquivo antigo | `brainrot-map.rbxl`: **não usar, não restaurar, não commitar** (aparece sempre como modificado; SHA-256 começa com `77421ac3`) |

Desde 08/12 a Dev Test tem uma **cópia do mapa publicada nela**. A cópia não
acompanha o arquivo: se o mapa mudar, é preciso publicar de novo.

## 2. Onde paramos

Atualizado em 17/12/2026.

- **Phase 10.5 (revisão geral) em andamento** (pedida em 17/12/2026, antes do
  polimento): relatório em [REVISAO_FASE_10_5.md](REVISAO_FASE_10_5.md).
  Nada crítico. Corrigidos: proteção por jogador nos laços, novas tentativas
  na checagem dos Game Passes, ovo pago guardado como crédito onde a regra
  proíbe, missões gravadas antes de fechar os dados, Robux de passe e
  rankings ao desligar, documentos. **Falta:** jogar de verdade com o
  usuário (fluxos e teste com 2 jogadores), depois tag e push.
  **Depois:** preparar e documentar a Phase 11 para a sessão seguinte.
- **Phase 10 (rankings e social) concluída em 17/12/2026** (727 de 727):
  três painéis de ranking na parede de TVs (maior Power já alcançado,
  Rebirths, Robux Spent; Top 50 com rolagem, sua posição ou "50+"), o Tab com
  Power e Rebirths, o Friend Boost (+0,2 por amigo no servidor) e o totem de
  feedback (uma mensagem por dia, Luck Potion; ler com
  `require(game.ServerScriptService.Server.platform.FeedbackInbox).print(7)`).
  Dados v19. **Antes do lançamento**, além da lista da Phase 9: registrar e
  ativar no Creator Hub a loja `Rank_rebirths_all` para as abas Friends e
  Global do Tab; criar o grupo oficial e a recompensa dele. **Para um
  update:** a oferta ao sair (seção 20) e a avaliação da qualidade do
  feedback. **Próximo:** Phase 11 (polimento, visual incluído).
- **Phase 9 (monetização) concluída em 17/12/2026** (701 de 701): Game
  Passes com efeito (×2 Power, ×2 Trophies, slots 6 e 7, Auto Rebirth,
  Return Pads pagos), compras avulsas (Skip Rebirth, Revive, Clear This
  Stage, Restore Streak, Skip Stage) com recibo salvo e créditos guardados,
  2 ovos pagos (PolicyService, todas as chances, pets exclusivos que vendem
  por 0), 3 trails exclusivas (Game Pass, só Power) e o painel SHOP (Robux em
  cima, poções por troféus embaixo). Sem passe de Luck, sem troféus por
  Robux, sem VIP Teleport. Na Dev Test nada é vendido de verdade: testar com
  `TestPaid` e `TestBuy`. **Antes do lançamento:** criar os passes e
  produtos no jogo público (o usuário libera `game-pass:write` e
  `developer-product:write`; não dá para apagar depois), pôr os ids em
  `Products.ids` e responder o questionário de classificação (itens
  aleatórios pagos). **Ainda não vamos lançar** (usuário, 17/12/2026).
- **Fases 0 a 8 concluídas** (a Phase 8 terminou em 15/12/2026; tag
  `phase-8-completed` no GitHub). Planos, decisões e histórico
  em [PLANO_FASE_7.md](PLANO_FASE_7.md) e [PLANO_FASE_8.md](PLANO_FASE_8.md);
  nomes e números em [CATALOGO.md](CATALOGO.md). A Phase 8 trouxe poções,
  login diário, recompensas de 5, 15 e 60 minutos (com AFK), missões e o
  painel Settings (Music, SFX, Low Detail, avisos e códigos).
- **Retoques visuais (usuário, 15/12/2026):** ficam para uma **fase própria de
  visual**; o usuário vai passar os detalhes. Junta-se a ela a lista de
  polimento abaixo. **Decisão (17/12/2026):** essa fase é a **Phase 11
  (polimento)**, separada da Phase 10. Já anotado para ela: trocar o "R$" dos preços em Robux
  pelo ícone do Robux (16/12/2026); o cartão do ovo pago e o painel SHOP
  mais bonitos (17/12/2026).
- **Pedidos para depois** (revisados na Phase 10.5, 17/12/2026):
  - da Phase 7: animação do roll de títulos; rastro das trails mais visível;
    desconto no Open 3 e Open 10 (fase de números); Trading (ideia futura);
    o nome Gerald guardado (Margaret virou a Lady Margaret);
  - da Phase 8: o pad mais lento em AFK; Music e Low Detail Mode fazerem
    efeito; os códigos de verdade (perto do lançamento); o Roblox desconectar
    quem fica 20 minutos parado (especificação, seção 16);
  - da Phase 10.5: trocar as APIs antigas (entrada do clique e dos golpes,
    som, detecção de toque) pelas recomendadas (Phase 11); avaliar o Server
    Authority do Roblox contra trapaça de teleporte (perto do lançamento).
- **GitHub:** tudo até o fechamento da Phase 8 e a tag `phase-8-completed`
  foram enviados em 15/12; as Phases 9 e 10 e as tags `phase-9-completed` e
  `phase-10-completed` em 17/12. Os commits da Phase 10.5 ficam só locais
  até ela terminar (decisão do usuário, 17/12).
- Suíte: **734 de 734** em 17/12 (Phase 10.5).
- Ferramentas de teste (só na Dev Test, nada é salvo): `TestPower`,
  `TestRebirths`, `TestHighestStage`, `TestTrophies`, `TestUpgrade`,
  `TestPotion` ("luck=300"), `TestBuy`, `TestPaid`, `TestFriends` (3),
  `TestFeedback` ("reset"), `TestReward` ("every60=3590",
  "login=yesterday", "login=missed") e `TestQuest` ("enemies=50"). Rodar com a
  Command Bar no lado do **servidor**.
- **Mapa:** mudar o mapa é pelo gerador (`tools/mapbuild`, Rojo temporário na
  porta 34873, com o Rojo do jogo desligado); o usuário salva e publica na Dev
  Test. Backups em `brainrot-backups/mapa`.
- **Números:** todos provisórios até a fase final de números.

## 3. Como o usuário quer trabalhar

Estas regras vieram do próprio usuário ao longo do trabalho.

- **Perguntar antes de todo commit**, inclusive local. **Push e tag** precisam
  de autorização própria e explícita.
- **Uma etapa por vez:** implementar, testar, apresentar o resultado e esperar
  aprovação. Não começar fase ou etapa sem autorização.
- Antes de uma etapa nova, ele costuma pedir **o plano explicado**, sem mudar
  nada. "Analisa, não implementa" significa só analisar.
- **Interface:** desenhar no canvas, aprovar e só então implementar. Escrever de
  forma que dê para mudar e polir depois sem grande refatoração.
- **Polimento visual só depois que a lógica inteira do jogo estiver pronta**
  (decidido em 08/12/2026).
- Textos do jogo **em inglês**; conversa em **português**.
- **Documentar** decisões e pendências (README e especificação, marcadas
  "Decisão (data)").
- Se o Studio dele estiver em Play, **pedir para apertar Stop**, não parar por
  conta própria.
- **Nunca** usar `save_place`; mapas ele salva com Ctrl+S. Nunca salvar scripts
  sincronizados pelo Rojo dentro de um arquivo de mapa.
- `references/` é só inspiração e **nunca é versionada**.
- Testes com dados reais só na Dev Test.

## 4. Como retomar e testar

1. Rodar o Rojo na raiz: `~/.rokit/bin/rojo.exe serve default.project.json --port 34872`
   (estava desligado ao fim da última sessão).
2. O usuário abre a Dev Test no Studio, conecta o plugin e clica em **Accept**.
3. Suíte, em modo de edição: `require(game.ServerStorage.UnitTest.RunIsolated)()`
   (cerca de 40 s).
4. Análise de tipos: `luau-lsp analyze` com `--flag:LuauSolverV2=true`, as
   definições do Roblox e um sourcemap gerado por
   `rojo sourcemap default.project.json --include-non-scripts` (num arquivo
   temporário). O README (seção Testes) detalha.

Comandos úteis (Command Bar do Studio):

```lua
-- Pads de teste, só em place SEM o mapa, durante o Play, lado do servidor:
require(game.ServerStorage.UnitTest.Fixtures.TrainingPads).run()

-- Zerar os próprios dados na Dev Test, com o Play PARADO:
assert(game.GameId == 10780131646, "wrong experience")
assert(not game:GetService("RunService"):IsRunning(), "stop Play first")
local key = "player_" .. game:GetService("StudioService"):GetUserId()
game:GetService("DataStoreService"):GetDataStore("PlayerData"):RemoveAsync(key)
print("data reset:", key)
```

## 5. O que foi feito

### Antes desta sessão
- **Fases 0 e 1** (30/11 a 04/12): base, dados do jogador com trava de sessão,
  pausa quando não salva, migrações, rede com limites. Persistência real
  validada na Dev Test (6 cenários).
- **Mapa e identidade visual:** praça, 12 Training Pads, Return Pads, ciclo de
  dia e noite.

### Phase 2: clique, Stats e feedback (04 a 05/12)
| Commit | Entrega |
|---|---|
| `cec0a67`, `16df903` | Curva de Level (base 65, +15%/Level); Level é só leitura do Power |
| `4c3f497` | Dados v2 com `stats.power` |
| `478bee5` | Clique no servidor, limite de 20/s |
| `2ff88fd` | Envio do estado ao cliente em ritmo controlado |
| `8c5bf12`, `fb082ca` | Clique no cliente com previsão, efeitos, Level discreto |
| `f87cde4` | HUD completa (botões sem função ainda) — tag `phase-2-completed` |

### Phase 3: Rebirth, auto-clickers, pads e bolhas (05 a 08/12)
| Commit | Entrega |
|---|---|
| `95982aa` | Três avisos de tipos nos testes |
| `5634c4f` | Rebirth no servidor, `k` explícito, dados v3 |
| `3db49c3` | Painel de Rebirth e valores reais na HUD |
| `a9707ba` | Auto-clickers (gratuito e OP), rodados pelo servidor |
| `e99de0f` | Training Pads no servidor, com Power passivo |
| `b72627c` | Segurança: erro de um jogador não para os outros; OP grátis só na Dev Test |
| `d926be0` | Visual dos pads (texto flutuante, pulso, faíscas, "+N/s") |
| `1bde8e6` | Bolhas: regras e servidor; estado do cliente em `PlayerStats` |
| `817f4ab` | Bolhas na tela |
| `ea6519f` | Validação no mapa real; melhor pad dourado com BEST; textos sobrepostos apagam — tag `phase-3-completed` |
| `b5e1059` | README: Phase 3 concluída (**sem push**) |

## 6. Como o jogo funciona hoje (números em `Balance`)

- **Level:** do 0 em diante; o primeiro custa 65 Power, cada um 15% a mais.
- **Rebirth:** o n-ésimo exige Level 5n; zera o Power; multiplicador
  `(n + 1)^k` com `k = 1`; um por vez. Painel de confirmação na HUD.
- **Clique:** 1 Power × Rebirth × Pad. Limite de 20/s (pico de 25).
- **Auto-clickers:** gratuito 4/s, OP 20/s; somam com o clique à mão; um por vez;
  voltam para OFF ao entrar.
- **Training Pads:** 12, de 2 Rebirths (x3) a 500 Rebirths (x1M). O servidor
  decide pela posição. Em cima, **3 ganhos passivos por segundo**.
- **Visual dos pads:** "X3 POWER" / "2 Rebirths" (brilho verde ou vermelho);
  melhor pad liberado dourado com **BEST**; texto de trás apaga quando se
  sobrepõe; pulso e faíscas no pad ativo.
- **Bolhas** (só em pad): sorteio a cada 1 s (x2 10%, x3 5%, x5 2,5%, x10 1%),
  máximo 3, duram 5,5 s, ao menos uma a cada 10 s; estouram no clique. O
  auto-clicker não as estoura.

## 7. Mapa do código

```
shared/  config/Balance (só números)   content/Labels (textos)
         core/ BigNum NumberFormat Bootstrap Pacer
         net/Contract (todos os remotes)
         rules/ Curves Progression Rebirth Stats Pads Bubbles
         world/DayCycle
server/  platform/ Net InboundGate PlayerData/* WorldPads PerPlayer Entitlements
         features/ Click Rebirth AutoClick TrainingPads Bubbles
client/  platform/ Net Replica          input/ ClickInput ClickLimiter LatestSender
         state/ PlayerStats ClickPrediction ShownState LevelTracker
                RebirthView PadView
         features/ Clicking AutoClicking Rebirthing StatsHud Bubbling
         ui/ Theme Widgets HudLayout Hud PowerHud ClickFeedback PanelHost
             RebirthPanel BubbleLayer DataGate
         world/ DayNight PadVisuals
```

**Princípios:**
- O servidor decide tudo; o cliente só manda intenções e prevê o resultado.
- Quanto vale um clique mora só em `Stats` (`clickMultiplier`, `addClicks`).
- Features do servidor recebem dependências injetadas (testáveis sem o jogo).
- No cliente, só `PlayerStats` publica o `ShownState`; as telas leem dele.
- Aparência no `Theme`, peças no `Widgets`, disposição no `HudLayout`.
- Um menu novo abre pelo `PanelHost`; um botão da HUD se acha por
  `Hud.button(id)`.

**Dados (versão 3):** `meta.createdAt`, `meta.sessionCount`, `stats.power`
(texto do BigNum), `stats.rebirths`. Campo novo: subir `Schema.VERSION` e
escrever a migração.

**Remotes:** do cliente: `RequestSync`, `RetryLoad`, `Click`, `Rebirth`,
`SetAutoClick(modo)`, `CollectBubble(id)`. Do servidor: `PlayerState`,
`AutoClickState`, `PadState`, `BubbleSpawned`, `BubblesCleared`. Remote novo
também entra na lista do `InboundGate_Test`.

## 8. Pendências

**Para o polimento (depois da lógica pronta):**
- Pad em que o jogador está emitindo **luz de verdade**, bonito à noite.
- **Fade in e fade out** das bolhas.
- Ícones em emoji, sons provisórios, estilo da HUD.
- Efeitos dos auto-clicks poluem um pouco a tela (aceito por ora).
- Faixa "STAGE N CLEAR!": melhorar o visual e tocar um som ao concluir um Stage
  (pedido em 10/12/2026).
- Barreira da saída mais visível durante a luta; placas físicas "STAGE N" viram
  texto 2D "STAGE X - Recommended Power: Y" (pedido em 10/12/2026).
- Painel do TELEPORT: só a primeira versão do visual (pedido em 10/12/2026).
- Rastro das trails quase invisível: deixar mais visível (largura, brilho,
  transparência, duração em `Theme.trails`), sem pressa (pedido em 12/12/2026).
- Animação para o roll de títulos (pedido em 12/12/2026).
- Ideias não aplicadas: STAGES e Rewards/Quests/Settings na barra do topo (há um
  rascunho do STAGES em `brainrot-backups/codigo/2026-12-07_ideia-stages-na-barra`,
  na pasta de documentos do OneDrive; nunca rodou no jogo).

**A decidir:**
- **Bug (achado em 12/12/2026), não corrigir ainda:** depois de teleportar para
  um Stage (por exemplo o 3), não dá para voltar ao anterior (o 2): a barreira
  vermelha local continua, porque a jornada que começou no 3 não concluiu o 2.
  Cuidado ao corrigir: liberar a volta não pode deixar o jogador receber o
  Return Pad de um Stage que não concluiu nesta jornada (teleportar ao 30 e
  voltar ao pad do 29).
  **TODO:** o usuário tem outra ideia para os Return Pads nesse caso; combinar
  com ele antes de mexer (as opções que propus não eram o que ele quer).
- **Atraso do cursor no Play do Studio (notado em 12/12/2026), ver depois:** ao
  arrastar o mouse, a seta do jogo anda um pouco atrás. Provavelmente normal (o
  Roblox desenha o próprio cursor a cada frame, e o Studio roda servidor e
  cliente juntos); o código do cliente por frame é leve. Para conferir: FPS com
  Shift+F5 e a Dev Test pelo app do Roblox; se continuar, medir com o
  MicroProfiler.
- Como estourar bolhas no controle (combinação de botões ou R3). Não implementar
  ainda.
- Super Rebirth: `(n + m)^k`, cada um aumenta `m` (TODO em `rules/Rebirth`);
  falta quanto `m` sobe, o requisito e o que reseta.

**Não conferido na tela:** a regra "o BEST ganha" quando o texto dele e o do pad
atual se sobrepõem (passa nos testes; o texto da frente fica 55% visível e pode
ainda encobrir um pouco).

**Por fase futura:**
- OP Auto é grátis **só na Dev Test**; virar compra real (Phase 8).
- Skip Rebirth e Auto Rebirth: botões sem ação (Phase 8).
- O Roblox desconecta após 20 min sem entrada, mesmo com auto-click (Phase 7/8).

## 9. Riscos conhecidos (da revisão de 07/12)

| Risco | Quando resolver |
|---|---|
| Cada mudança copia, valida e reenvia **todos** os dados. Medido: com 100 pets, 349 ms de CPU por segundo (30 jogadores); com 500, inviável | **Primeira etapa da Phase 6** (antes dos pets, Phase 7) |
| O clique à mão aceita 20/s, o mesmo do OP: um script teria o OP de graça | Antes de vender o OP |
| Compra com Robux precisa confirmar o salvamento antes de aceitar | Phase 8 |
| A posição do personagem não é confiável (teletransporte) | **Phase 4** (troféus e combate) |
| Nada testado no celular | Antes de publicar |

## 10. Armadilhas já descobertas

- **Pastas arrastadas sem querer no editor** quebram o projeto (em 08/12 `ui`
  foi parar em `world/`): confira `git status` ao começar uma sessão.
- Ferramenta de mouse do Studio e `AbsolutePosition` usam coordenadas **abaixo
  da barra do topo**: não somar os 58 px.
- `require` pela ferramenta de execução cria **outra cópia** do módulo: não dá
  para ler o estado vivo assim (use remotes, HUD ou DataStore).
- Escrita no DataStore pela ferramenta é recusada: o usuário roda na Command Bar.
- Capturas de tela não pegam animações rápidas e às vezes não desenham
  `BillboardGui`.
- `ExtentsOffsetWorldSpace` é em frações da peça; para studs use
  `StudsOffsetWorldSpace`.
- A espessura de `UIStroke` é fixa em pixels (não encolhe com a distância).
- A fonte Gotham não tem setas (`▸ ◀ →`): aparecem como quadrados.
- Publicar por cima de um place aberto em outra janela falha (sessão de Team
  Create): feche a janela antes.
- Testes de tempo: usar passos exatos em binário (1/64 s); loops longos precisam
  de `task.wait()`.
- **Toda mudança de dados declara suas seções** (Phase 6): um recurso que só
  usa `Stats` chama `playerData.update(player, mutator, Stats.SECTIONS)`. Uma
  coleção nova (pets...) ganha uma seção própria no topo dos dados, e quem a
  altera declara essa seção. Sem declaração tudo é copiado: correto, mas caro.

## 11. Referências

- Canvas dos desenhos (privado):
  https://claude.ai/artifact/7ZfRmgonaM6yTNhbF8n1wp — quadros 1–3 clique, 4 HUD,
  5–6 painel de Rebirth, 7–8 bolhas. Reler os arquivos do canvas antes de editar.
- `references/` (só no computador): imagens de inspiração da interface.
- Especificação para a Phase 4: seções **3** (estágios, combate e resgate),
  **24** (troféus por estágio) e **25** (inimigos, bosses e mundos).
- Plano de fases (atualizado e aprovado em 11/12/2026): 0–1 fundação, dados e
  rede; 2 clique; 3 Rebirth, pads e bolhas; 4 estágios e combate; 5 economia de
  troféus (Upgrades); **6 Brainrots** (personagens comprados com troféus, base
  do Power; começa pela etapa de dados que precede as coleções); **7 coleções
  aleatórias** (pets, títulos, trails, poções e os Upgrades Pet Slots, Pet Luck
  e Title Luck); **8 retenção** (recompensas por tempo, AFK, missões, códigos);
  **9 monetização**; **10 rankings, social e polimento**; e uma **fase final de
  números**. **Decisão (17/12/2026):** o polimento sai da Phase 10: **10
  rankings e social**, **11 polimento** (visual incluído), depois a fase de
  números. Fora do plano: roleta, eventos, mundos extras. Super Rebirth a
  decidir. O documento de catálogos começa na Phase 6, só com o que cada fase
  precisa; os modelos 3D dos Brainrots ficam para uma fase posterior.
