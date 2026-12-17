# Phase 9 — monetização (Game Passes, compras avulsas, ovos pagos, loja)

Plano de 15/12/2026, em discussão com o usuário. Ler antes:
[CONTINUIDADE.md](CONTINUIDADE.md), a
[especificação](brainrot_evolution_scope.txt) (seções 3, 8, 16, 17) e o
[catálogo](CATALOGO.md).

Cada etapa só começa com autorização. Preços provisórios numa tabela fácil de
mudar.

## 1. Decidido (15/12/2026)

### O que se vende
| Item | Tipo | Onde aparece | R$ provisório |
|---|---|---|---|
| OP Auto | Game Pass | botão da HUD | 249 |
| Auto Hatch | Game Pass | cartão do ovo | 149 |
| Return Pad 2× | Game Pass | pads dos Stages | 99 |
| Return Pad 10× | Game Pass | pads dos Stages | 399 |
| Auto Rebirth | Game Pass | painel Rebirth | 199 |
| Slot de pet 6 / 7 | Game Pass (um cada) | PETS, Upgrades | 149 / 249 |
| ×2 Power / ×2 Troféus (poções permanentes) | Game Pass (um cada) | loja | 299 / 249 |
| Skip Rebirth | compra avulsa | painel Rebirth | 49 |
| REVIVE | compra avulsa | "You Died!" | 15 |
| CLEAR THIS STAGE | compra avulsa | "You Died!" | 25 |
| Recuperar a sequência do login | compra avulsa | painel Rewards | 29 |
| Skip Stage | compra avulsa | TELEPORT | 35 |
| Ovo pago 1 / 2 (por ovo) | compra avulsa, item aleatório pago | loja / expositor | 49 / 99 |
| Trails exclusivas | compra avulsa (uma vez cada) | loja | 149 a 499 |

### Decisões do usuário
- **Não se vendem troféus por Robux:** pela regra do Roblox, isso tornaria os
  ovos normais e as rolagens de título "itens aleatórios pagos" (chances do
  Secret à mostra, bloqueio em alguns países). A loja vende o que acelera os
  troféus (passe ×2, poção, pads 2× e 10×).
- **Sem VIP Teleport** (estragaria a progressão: "é como zerar o jogo sem
  fazer nada").
- **Skip Stage** (compra avulsa): leva ao próximo Stage ainda não desbloqueado
  (o que vem depois do próximo a vencer) e começa a jornada ali; ainda é
  preciso lutar; o Stage pulado não conta como vencido nem paga Return Pad;
  morrer gasta a compra.
- **Ovos pagos:** 2 ovos, cada um com **pets exclusivos** e **pets que voltam**
  dos ovos normais com chances melhores. Nomes dos exclusivos: o usuário manda
  ou Claude sugere no mesmo estilo.
- **Loja (botão Shop):** duas partes separadas **de forma orgânica, sem
  títulos** como "ROBUX" ou "TROPHIES": a de Robux (Game Passes, trails
  exclusivas, ovos pagos) e a de troféus, **só com poções** por enquanto
  (Power, Trophy, Luck de 10 min, preço proporcional ao maior Stage), feita
  para receber mais itens depois.
- Preços provisórios aprovados.

### Segurança e regras do Roblox
- Compra avulsa: o servidor entrega e **salva** antes de confirmar ao Roblox;
  cada recibo fica nos dados, para nunca entregar duas vezes.
- Game Pass: o servidor confere com o Roblox; o `Entitlements` deixa de liberar
  tudo e passa a perguntar de verdade.
- Ovos pagos: PolicyService por jogador (onde é proibido, o ovo fica
  escondido); todas as chances em %, com o Secret e a Luck, antes da compra; o
  usuário declara no questionário de classificação e testa no Player
  Emulator.
- Testes: no Studio as compras são de teste. Na Dev Test tudo continua
  liberado de graça, com uma ferramenta de teste para desligar e experimentar
  o fluxo de compra.
- Os produtos são criados pela API do Roblox (o usuário autorizou); os ids
  ficam numa tabela por jogo (Dev Test e jogo público são separados).

### Etapa 0 aprovada (15/12/2026)
- Canvas: quadros 26 (painel Shop: em cima, sem título, a parte de Robux;
  embaixo, separada por um fundo mais escuro, a de troféus com as poções) e 27
  (ovo pago com todas as chances); o resto em texto na nota n14 (Skip Stage no
  TELEPORT, Restore streak no Rewards, preços nos botões que já existem).
- **O ovo pago mostra tudo, inclusive nome e chance do Secret** (decisão do
  usuário, 15/12/2026): é a regra do Roblox para itens aleatórios pagos. Os
  ovos de troféus e os títulos continuam com o Secret escondido.

### Etapa 1 pronta (15/12/2026): a base das compras no servidor
- `Shared/config/Products`: os Game Passes e as compras avulsas com nome e
  preço provisório, e os ids por jogo (vazios até a etapa 2).
- `Entitlements`: um Game Pass é do jogador quando o Roblox diz
  (`UserOwnsGamePassAsync`, perguntado ao entrar e guardado na sessão;
  concedido na hora ao comprar). Na Dev Test o que já era grátis continua
  grátis, a não ser que o testador ligue o atributo `TestPaid`, para ver o jogo
  pago e testar as compras.
- `platform/Purchases`: responde ao `ProcessReceipt` do Roblox; dá a compra,
  **salva e só então confirma** (`PlayerSessions.commit`, novo: salvar agora e
  saber se deu certo); cada recibo fica nos dados (dados v17: seção
  `purchases`, os 100 mais novos), então uma compra reenviada nunca é dada
  duas vezes, e uma que não salvou é tentada de novo pelo Roblox.

### Decisão (15/12/2026): não criar produtos na Dev Test
- Os produtos do Roblox pertencem a um jogo só e não podem ser apagados:
  criados na Dev Test, não serviriam no jogo público e ficariam sobrando. O
  jogo público **ainda não existe**.
- Então (opção b, escolhida pelo usuário): uma ferramenta de teste
  **`TestBuy`** simula a compra no servidor pelo mesmo caminho do Roblox
  (recibo, entrega, salvar antes de confirmar; Game Pass liberado na hora), e
  todos os efeitos são testados no jogo assim. Os produtos de verdade são
  criados **uma vez, direto no jogo público**, quando ele existir; aí se
  testa a janela de compra real antes de abrir aos jogadores.
- Para criar pela API, o usuário precisará ligar em Assistant Settings → MCP
  Permissions → Money & monetization: `game-pass:write` e
  `developer-product:write` (as de leitura já estão ligadas).
- A etapa 2 passa a ser: `TestBuy` e ligar os Game Passes que já têm botão.

### Etapa 2 pronta (16/12/2026): TestBuy e os Game Passes com botão
- `Purchases.grantKey`: o mesmo caminho do recibo do Roblox, a partir da chave
  do produto; o `processReceipt` passa por ele.
- Ferramenta de teste **`TestBuy`** ("opAuto", "revive"...): um Game Pass é
  liberado na hora; uma compra avulsa vai pelo `grantKey` (entrega, salva,
  confirma). Junto com **`TestPaid`** (true), que desliga o grátis da Dev
  Test para aquele jogador, dá para testar o jogo pago inteiro.
- O servidor avisa o cliente dos passes que ele tem (`Passes`), ao entrar, ao
  comprar e quando o `TestPaid` muda (`Entitlements.owned`, `onChange`).
- Cliente: `platform/Store` (preço da tabela, o que é seu, a janela de compra
  do Roblox; sem produto criado, um aviso "Purchases open when the game
  launches"). O OP Auto e o Auto Hatch mostram o preço de verdade e abrem a
  compra; ao comprar, passam a funcionar na hora.
- Os Return Pads 2× e 10× já respeitavam o passe no servidor; a compra deles
  fica na loja (etapa 5).
- O verificador de tipos foi atualizado (1.71.0) e ficou mais rigoroso: uma
  anotação de tipo corrigida no `Combat.luau` (Phase 4), sem mudar nada.
- Correção após o teste do usuário: o `TestPaid` desligava também a permissão
  das ferramentas de teste, e o `TestBuy` era recusado; agora as ferramentas
  continuam ligadas com o `TestPaid`.
- Testado no jogo pelo usuário (16/12/2026): `TestPaid` mostra os preços,
  `TestBuy` libera o OP Auto na hora; funcionou.
- **Para a fase visual (usuário, 16/12/2026):** trocar o "R$" dos preços pelo
  ícone do Robux, para não confundir com reais (o texto vem de
  `Labels.store.price`).

### Etapa 3a pronta (16/12/2026): as compras avulsas no servidor
- **Créditos** (`purchases.credits` nos dados, `Stats.creditsOf / addCredit /
  useCredit`): uma compra que depende do momento vira um crédito usado na hora
  quando dá, ou guardado para depois; nenhuma compra se perde.
- **Skip Rebirth:** +1 Rebirth em todos os sentidos (multiplicador, contagem,
  pads), sem zerar nada (especificação, seção 17).
- **REVIVE e CLEAR THIS STAGE:** na tela de morte, o servidor aceita o acesso
  grátis (Dev Test), senão um crédito; sem nenhum dos dois, pede ao cliente que
  abra a compra (`BuyPrompt`). Comprado morto: usado na hora; comprado depois de
  sair da tela: guardado para a próxima morte.
- **Restore Streak:** só quando uma sequência foi perdida (um dia sem pegar
  depois do dia 1); gasta o crédito e devolve a sequência na mesma mudança de
  dados (`Rewards.canRestore / restore`).
- **Skip Stage:** leva ao Stage `maior concluído + 2` (o próximo ainda não
  desbloqueado), se existir no mapa, fora de jornada e vivo; começa a jornada
  ali; o crédito volta se a jornada não puder começar.
- `UseCredit` (pedido do cliente para usar um crédito guardado: Skip Stage,
  Restore Streak) e `Purchased` (aviso de compra entregue).
- Todas testáveis com `TestBuy` ("skipRebirth", "revive", "clearStage",
  "restoreStreak", "skipStage").
- Testado no jogo pelo usuário (16/12/2026) com `TestPaid` e `TestBuy`:
  funcionou.

### Etapa 3b pronta (16/12/2026): as compras avulsas na tela
- Tela "You Died!": REVIVE e CLEAR THIS STAGE com o preço da tabela; sem
  acesso nem crédito, o servidor pede (`BuyPrompt`) e o cliente abre a
  compra (`Store.buy`).
- Painel Rebirth: **Skip Rebirth** com o preço, abre a compra (o Auto Rebirth
  só mostra o preço até a etapa 5).
- Painel Rewards: a linha **"Restore your day N streak"** com **RESTORE** e o
  preço, só quando uma sequência foi perdida; com um crédito guardado mostra
  "USE (n)" e usa o crédito (`UseCredit`).
- Painel TELEPORT: o botão **"Skip to Stage N"** (o próximo ainda não
  desbloqueado, se existe no mapa) com o preço ou "USE (n)".
- Aviso curto "Nome - thank you!" quando uma compra é entregue (`Purchased`).
- Os textos provisórios "R$ [price]" saíram do `Labels`.
- Testado e aprovado pelo usuário (16/12/2026).

### Etapa 4 pronta (16/12/2026): os ovos pagos
- **Decisão (16/12/2026), nomes do usuário e minha proposta aprovada:**
  - **Royal Egg** (Open 1 R$ 49, Open 3 R$ 129): Quick Fox 40%, Disco Frog
    25%, ★ Velvet Panther (Epic ×14) 15%, Thunder Goat 10%, ★ Crowned Peacock
    (Legendary ×20) 6%, Cosmic Jellyfish 3%, ★ Diamond Swan (Mythic ×36) 1%.
  - **Celestial Egg** (Open 1 R$ 99, Open 3 R$ 259): Grumpy Turtle 40%,
    Jonathan 30%, Neon Snake 15%, ★ Platinum Dragon (Legendary ×64) 9%,
    Curious Fairy 4%, ★ Eternal Phoenix (Mythic ×120) 1,9%, ★ **Lady
    Margaret** (Secret ×200) 0,1%. A Margaret guardada virou a Lady Margaret.
  - Chances **fixas** (a Pet Luck e a Luck Potion não mexem): o cartão mostra
    sempre a chance exata, Secret incluído, somando 100%.
  - Pets de ovo pago ficam **marcados** (`p` nos dados) e vendem por **0
    troféus**, também depois de fundidos: Robux nunca vira troféus.
  - Sem espaço no inventário o botão não abre a compra; se encher na hora da
    entrega, os ovos que não couberam viram crédito ("USE (n)" no cartão).
  - **PolicyService** no servidor; onde é proibido, o expositor some na tela
    do jogador e o servidor recusa. A compra é aberta **pelo servidor**
    (`OpenEgg` no expositor pago), depois de checar tudo.
  - Auto Hatch nunca roda em ovo pago.
- Tudo fácil de mudar: ovos, chances e pets em `Balance.pets` (linhas com
  `products` no lugar de `price`), preços em `config/Products`, nomes em
  `Labels`, cores em `Theme.pets.eggHeaders`.
- Expositores 4 e 5 (`EggStand_04/05`, `Index` 4 e 5) colocados no mapa da
  Dev Test na linha dos ovos.
- Testado e aprovado pelo usuário (16/12/2026). O visual do cartão pago fica
  para a fase visual.
- **Decisão (16/12/2026): sem passe Luck x2.** Recomendação aceita pelo
  usuário: nada pago mexe nos sorteios de troféus (ovos normais e títulos),
  como na decisão de não vender troféus; a Luck vem só das poções ganhas no
  jogo. Os únicos sorteios pagos são os dois ovos pagos. Motivo abaixo.
- **Descoberta (regra oficial do Roblox):** o passe **Luck x2**
  é um "modificador de chance pago": precisa explicar o efeito em números
  antes da compra, e os cartões dos ovos de troféus e dos títulos precisam
  mostrar as chances já com ele (já mostram com a Pet Luck); onde itens
  aleatórios pagos são proibidos, o passe deve sumir.

### Etapa 5a pronta (16/12/2026): o efeito dos passes
- **Decisão (16/12/2026):** etapa 5 dividida em 5a (efeitos dos passes) e 5b
  (painel SHOP); trails exclusivas aprovadas: **Royal Velvet** (149),
  **Golden Comet** (299), **Aurora Crown** (499).
- Os passes com efeito nos números ficam **copiados nos dados**
  (`purchases.passes`), escritos só pelo servidor a partir do Roblox (a cada
  segundo confere): as regras compartilhadas e a previsão do cliente veem o
  passe sem confiar no cliente.
- **×2 Power** e **×2 Troféus:** multiplicam como uma poção que nunca acaba;
  somam com as poções ganhas. **Slots 6 e 7:** +1 slot cada, além do
  Upgrade. Efeitos em `Balance.passes.effects` (fácil de mudar).
- **Auto Rebirth:** botão no painel Rebirth: sem o passe abre a compra; com
  ele, ON / OFF. O servidor faz o Rebirth sozinho quando dá (a cada
  `autoRebirthEvery` s), nunca durante uma jornada; desliga ao entrar no jogo
  e se o passe sumir.
- **Return Pad 2× / 10×:** pisar num pad pago sem o passe abre a compra do
  passe (no máximo a cada 8 s).

### Etapa 5b pronta (17/12/2026): o painel SHOP
- **Decisão (16/12/2026):** as trails exclusivas dão **só Power** (Title Luck
  ×1: sorte comprada com Robux tornaria os títulos itens aleatórios pagos):
  Royal Velvet ×5 (149), Golden Comet ×7 (299), Aurora Crown ×10 (499).
  São **Game Passes** (o Roblox impede comprar duas vezes); o servidor dá a
  trail e a equipa quando o passe aparece (`Balance.trails` `pass`).
- **Decisão (16/12/2026):** poções por troféus de 10 min, preço = **3×** o que
  paga o Return Pad do maior Stage (`Balance.shop.potions`, fácil de
  aumentar); somam tempo como as poções ganhas.
- Painel SHOP (botão Shop do HUD): em cima, sem título, a lista de Robux que
  rola (passes na ordem de `Products.shelf`, trails exclusivas, ovos pagos;
  OWNED esmaecido no que já tem); embaixo, numa faixa mais escura, as
  poções com preço em troféus.
- Ovo pago na loja: abre o cartão com todas as chances no meio da tela
  (regra do Roblox: chances antes de comprar); Open pede `BuyPaidEgg`, o
  servidor confere o PolicyService (sem exigir estar perto do expositor) e
  abre a compra. Onde é proibido, os ovos nem aparecem na loja.

### Etapa 6 e fechamento (17/12/2026)
- CATALOGO.md: ovos pagos com todas as chances, trails exclusivas e a seção
  "Loja e Robux" (passes, compras avulsas, poções por troféus).
- Fase concluída com 701 de 701. Fica para o lançamento: criar os produtos
  no jogo público e pôr os ids em `Products.ids`; questionário de
  classificação; testar no Player Emulator um país onde itens aleatórios
  pagos são proibidos.

## 2. Etapas (proposta)

| Etapa | Entrega | O usuário confere |
|---|---|---|
| 0 | Canvas: o painel Shop (duas partes sem títulos) e o cartão do ovo pago com as chances; o resto em texto | o desenho |
| 1 | Base no servidor: tabela de produtos e preços, Game Passes no `Entitlements`, compras avulsas com recibo salvo, testes | testes |
| 2 | Criar os produtos na Dev Test (API) e ligar os Game Passes que já têm botão | jogar |
| 3 | Compras avulsas: Skip Rebirth, REVIVE, CLEAR THIS STAGE, recuperar a sequência, Skip Stage | jogar |
| 4 | Ovos pagos: PolicyService, chances, pets novos | jogar |
| 5 | Painel Shop, poções permanentes, trails exclusivas e poções por troféus | jogar |
| 6 | Catálogo e fechamento | revisar |
