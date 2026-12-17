# Phase 10 — rankings e social

Plano de 17/12/2026, aprovado pelo usuário. Ler antes:
[CONTINUIDADE.md](CONTINUIDADE.md), a
[especificação](brainrot_evolution_scope.txt) (seções 14 e 19, e a nota
"leaderboards pra incentivar competição") e o [catálogo](CATALOGO.md).

Cada etapa só começa com autorização. O servidor é a fonte da verdade; os
números ficam em `Balance`, fáceis de mudar. O polimento ficou para a Phase 11
(decisão de 17/12/2026).

## 1. Decidido (17/12/2026)

### Rankings
- **Painéis no mapa (3, com rolagem, Top 50):** Power, Rebirths e Robux
  Spent. Relidos a cada ~2 min; a sua posição aparece embaixo, mesmo fora do
  Top 50.
- **Lista de jogadores do Roblox (Tab):** aba Here só com Power e Rebirths
  (`leaderstats`). Abas Friends e Global: Rebirths (o usuário registra e
  ativa a loja no Creator Hub quando o jogo for lançado).
- **Sem Stage e sem Troféus** (Troféus é moeda: o saldo cai ao gastar).
- **Power no ranking = o maior Power já alcançado** (o Rebirth zera o
  atual): um campo novo nos dados, que só cresce; para quem já joga, começa no
  Power atual.
- **Robux Spent:** um campo novo nos dados. Compras avulsas somam o
  `CurrencySpent` do recibo, gravado junto com o recibo; Game Passes somam o
  preço do passe, só quando comprados dentro do jogo; o `TestBuy` não soma.
- Rankings permanentes em **OrderedDataStore** (chave `UserId`), gravados pelo
  servidor a cada ~60 s se mudaram e ao sair. O Power (BigNum) é gravado como
  um inteiro codificado que ordena certo.
- **Só "todos os tempos" por enquanto**, mas o período faz parte do nome da
  loja (`Power_all`; um semanal seria `Power_w2026-51`), para um ranking
  semanal depois ser só configuração.

### Social
- **Bônus de amigos (seção 19):** M = 1 + 0,2 × amigos no mesmo servidor,
  multiplicando o Power; só da sessão (não salvo); selo "Friends x1.4" no HUD.
- **Totem de feedback (seção 19):** caixa de texto (mínimo de conteúdo,
  limite de tamanho), guardada pelo servidor num DataStore com o UserId e a
  data; recompensa fixa (uma poção), uma vez por dia. O usuário lê os textos
  depois. A avaliação da qualidade fica para uma fase própria.
- **Grupo oficial:** ainda não existe; a recompensa do grupo fica para perto
  do lançamento.
- **Oferta ao sair (seção 20):** fica de fora, talvez num update. O jogo só
  detecta a abertura do menu do Roblox (`GuiService.MenuOpened`); não mostra
  nada por cima dele nem segura a saída.

### Etapa 0 aprovada (17/12/2026)
- Canvas: quadros 28 (Leaderboards) e 29 (Feedback) e a nota n16.

### Etapa 1 pronta (17/12/2026): o servidor dos rankings
- **Dados v18:** `stats.bestPower` (o maior Power já alcançado; `setPower`
  só o sobe) e `purchases.robuxSpent`. Na migração, o melhor Power começa no
  Power atual e os Robux gastos em 0.
- **Robux Spent:** produtos somam o `CurrencySpent` do recibo dentro da mesma
  gravação do recibo (nunca duas vezes); passes somam o preço consultado no
  Roblox (`GetProductInfoAsync`; se falhar, o preço da tabela) quando a compra
  termina dentro do jogo. `TestBuy` não soma.
- **Lojas:** `Rank_<id>_all` (um semanal seria `Rank_<id>_w<semana>`); chave =
  UserId; só pontuações acima de 0; o Power é gravado codificado (expoente e 9
  dígitos), `Rankings.decodePower` volta ao número.
- **Ritmo:** pontuações lidas a cada 1 s, gravadas a cada 60 s só se mudaram
  e ao sair; o Top 50 de cada painel lido a cada 120 s e enviado a todos
  (`Rankings`), e a quem entra. Uma loja inacessível só gera um aviso.
- **Tab:** `leaderstats` com Power (texto curto) e Rebirths.
- **Decisão técnica (17/12/2026):** o OrderedDataStore não informa a posição
  de quem está fora da lista lida; a faixa "YOU" mostra a posição no Top 50
  ou "50+", sempre com o seu valor (etapa 2).

### Etapa 2 pronta (17/12/2026): os painéis no mapa
- O gerador já tinha a parede de TVs (`LeaderboardPanel_01` a `03`, tag
  `Leaderboard`, `Index` 1 a 3, tela `Anchors.Screen` de 12,5 × 8,5 studs):
  **nenhuma mudança no mapa**. Index 1, 2 e 3 = Power, Rebirths e Robux Spent
  (a ordem de `Balance.rankings`).
- A tela é **deitada** (o quadro 28 era em pé): a mesma composição, com cerca
  de 9 linhas à vista e rolagem até o 50º; o resto fica para a Phase 11.
- Cada painel é um SurfaceGui só deste jogador (no PlayerGui, para a rolagem
  funcionar): cabeçalho com a cor do painel, linhas com posição, foto do
  avatar, nome e valor, 1º a 3º em ouro, prata e bronze, a sua linha em
  amarelo, a faixa YOU (posição ou "50+", com o seu valor ao vivo) e o
  rodapé "Top 50 - updates every 2 min".
- Textos em `Labels.ranking`, visual em `Theme.ranking`.

### Etapa 3 pronta (17/12/2026): o bônus de amigos
- `Balance.friends.perFriend` (0,2); `Stats.friendsFactorOf(n)` = 1 + 0,2 × n
  multiplica o clique, como o pad: as funções do Power recebem `friends`
  depois de `pad`. Vale para clique, auto-clicker, Training Pad e bolhas.
- O servidor (`features/Friends`) pergunta ao Roblox (`IsFriendsWithAsync`,
  uma vez por par) quando alguém entra, conta só quem está no servidor e
  publica no atributo `FriendsHere`; sem resposta do Roblox conta como não
  amigo. Nada é salvo.
- O cliente usa a contagem na previsão do clique, no multiplicador do HUD,
  no "+N/s" do pad e na pílula "x1.4 Friend Boost" ao lado das poções (some com 0; nome do usuário, 17/12/2026).
- Ferramenta `TestFriends` (Dev Test; a sessão não é salva): os jogadores de
  teste do Studio não são amigos de ninguém.

### Etapa 4 pronta (17/12/2026): o totem de feedback
- O totem já estava no mapa (`Feedback`, tag `FeedbackTotem`); o botão E do
  Roblox é criado no cliente, em `Anchors.Prompt`, e abre a janela FEEDBACK
  (quadro 29). Nenhuma mudança no mapa.
- Regras em `Balance.feedback`: 20 a 500 caracteres, pelo menos 4 palavras,
  uma mensagem por dia UTC, recompensa fixa (Luck Potion de 10 min).
- O servidor limpa o texto, confere, **guarda primeiro** (DataStore
  `Feedback_v1`, chave `<dia>_<UserId>`, com o UserId informado ao Roblox
  para apagar a pedido) e só então marca o dia e dá a poção (dados v19:
  `feedback.last`). Se não conseguir guardar, nada é dado e dá para tentar
  de novo. O texto nunca aparece para outros jogadores.
- **Para ler as mensagens** (acesso à API ligado; Command Bar do Studio):
  `require(game.ServerScriptService.Server.platform.FeedbackInbox).print(7)`
  (hoje e os 7 dias anteriores).
- Ferramenta `TestFeedback` = "reset" (Dev Test; a sessão não é salva) para
  enviar de novo no mesmo dia.

### Etapa 5 e fechamento (17/12/2026)
- CATALOGO.md (seção "Rankings e social"), README e CONTINUIDADE.
- Fase concluída com 727 de 727. Fica para o lançamento: registrar a loja
  `Rank_rebirths_all` no Creator Hub (abas Friends e Global) e o grupo
  oficial; para um update: a oferta ao sair e a avaliação do feedback.

## 2. Etapas

| Etapa | Entrega | O usuário confere |
|---|---|---|
| 0 | Canvas: quadros 28 (painéis de ranking) e 29 (totem de feedback); o resto em texto (nota n16) | o desenho |
| 1 | Servidor dos rankings: campos novos, `leaderstats`, codificação do Power, gravação e leitura com limite de ritmo, testes | testes e Tab |
| 2 | Os 3 painéis no mapa (gerador) e o cliente | jogar |
| 3 | Bônus de amigos (com `TestFriends`) | jogar |
| 4 | Totem de feedback | jogar |
| 5 | Catálogo e fechamento | revisar |

Testes reais do OrderedDataStore precisam do acesso à API ligado no Dev Test.
