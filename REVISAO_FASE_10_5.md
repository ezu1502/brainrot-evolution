# Phase 10.5 — revisão geral e integridade

Pedida pelo usuário em 17/12/2026, antes do polimento (Phase 11): revisar o
projeto inteiro, achar bugs, avaliar a integridade e corrigir o que o
usuário escolher. Cada correção vem com um teste que mostra o problema, e o
commit só com autorização.

Gravidades: **crítico** (perde dados ou dinheiro, ou deixa trapacear fácil),
**importante** (pode dar errado em uso normal ou quebra uma regra do Roblox),
**pequeno** (raro, cosmético ou só de manutenção).

**Concluída em 17/12/2026** (734 de 734). Corrigidos: I1, I2, I3 (opção b),
P1 a P4, D1 e D2. Adiados: I4 (Server Authority, perto do lançamento), P5
(APIs novas, Phase 11), P6 (avaliação do feedback, fase própria).

## 1. O que foi revisado

- **Etapa 0, inventário:** 42 arquivos do servidor (9 mil linhas), 79 do
  cliente (14 mil), 34 compartilhados (7 mil) e 65 de testes (14 mil).
  Checagem de tipos sem erros, com os avisos de lint ligados; suíte 727 de
  727. Nenhum `loadstring`, RemoteFunction, `wait()` solto ou require por id.
- **Etapa 1, servidor e dados:** porta de entrada das mensagens (Net,
  InboundGate, Contract: limite de ritmo e validação em todas), sessões de
  dados (PlayerSessions: trava, salvamentos, pausa, seções), compras
  (Purchases, Entitlements), e os recursos com economia: ovos e pets (venda,
  fusão, Auto Hatch), Rebirth e Auto Rebirth, Return Pads, códigos, Skip
  Stage, poções da loja, rankings, amigos e feedback.
- **Etapa 2, cliente:** busca por padrões de risco e as APIs que o Roblox
  recomenda hoje.
- **Etapa 4, documentos:** especificação, README e CONTINUIDADE contra o
  código.
- **Etapa 3, jogar de verdade:** ainda falta; precisa do usuário no Studio
  (ver o fim).

**Ponto forte:** a camada de dados está muito bem feita. Toda mudança passa
por `update` (tudo ou nada, só nas seções declaradas, validada); o salvamento
confirma o que gravou; a compra só é confirmada ao Roblox depois de salva;
nenhum valor do cliente vira número sem checagem. Não achei nenhum problema
**crítico**.

## 2. Achados

### Importantes

**I1. Game Pass não reconhecido a sessão inteira se o Roblox falhar na entrada**
- Onde: `src/server/platform/Entitlements.luau` (`load`).
- O que acontece: ao entrar, o servidor pergunta ao Roblox, uma vez por passe,
  se o jogador o tem. Se essa pergunta falhar (uma instabilidade do Roblox),
  o passe conta como **não comprado até o jogador sair e voltar**. Quem pagou
  fica sem o que comprou.
- Correção proposta: tentar de novo os passes que falharam (algumas vezes,
  com espera crescente), sem nunca tirar um passe já confirmado.
- **Corrigido (17/12/2026):** `Entitlements.load` pergunta de novo, após 2, 5,
  15 e 30 s (`RETRY_WAITS`), só os passes sem resposta; para se o jogador
  sair; anota quando desiste. Testes em `Review_Test`.

**I2. Loops de todos os jogadores sem proteção por jogador**
- Onde: as contagens que rodam a cada poucos segundos para todos: poções
  (`Boosting.countdown`), recompensas por tempo (`Rewarding.count`), missões
  (`Questing.flush`), Auto Roll (`Titling`), Auto Rebirth (`Rebirth`), Auto
  Hatch (`Petting`), a cópia dos passes (`Main`), as trails dos passes
  (`Trailing`) e as pontuações (`Ranking.tick`).
- O que acontece: se um erro inesperado acontecer com **um** jogador (um
  dado estranho, um bug futuro), o laço para ali e os jogadores seguintes
  ficam sem aquela contagem; como o erro se repete, isso dura enquanto
  aquele jogador estiver no servidor. Hoje não conheço um caso que dispare
  isso, mas é uma falha em cadeia esperando um bug.
- Correção proposta: usar em todos esses laços a proteção que o auto-clicker
  e os pads já usam (`PerPlayer`): o erro de um jogador fica só com ele e é
  registrado uma vez.
- **Corrigido (17/12/2026):** todos os laços listados usam `PerPlayer`
  (também os que publicam a aparência de pets, títulos e trails). Testes em
  `Review_Test` (poções, Auto Rebirth, rankings).

**I3. Ovo pago comprado por fora do botão do jogo ignora o PolicyService**
- Onde: `src/server/Main.server.luau` (compra dos ovos pagos) e
  `Petting.grantEgg`.
- O que acontece: o jogo só abre a compra do ovo depois de conferir que o
  jogador pode comprar itens aleatórios pagos. Mas um trapaceiro pode abrir
  a janela de compra do produto sozinho (os ids são públicos); aí o servidor
  entrega os pets mesmo onde a regra do Roblox proíbe. A regra pede o
  bloqueio no servidor.
- **Decisão do usuário (17/12/2026): opção (b)**, guardar como crédito até
  a política permitir.
- Correção proposta (precisa da sua decisão): onde é proibido, não entregar
  e devolver ao Roblox "ainda não processado" (o Roblox tenta de novo e não
  confirma a venda), ou transformar a compra em crédito guardado até a
  política permitir. Vou confirmar na documentação do Roblox o que acontece
  com uma compra nunca confirmada antes de implementar.
- **Corrigido (opção b):** `Petting.grantEgg` guarda a compra inteira como
  crédito onde a política proíbe (nada é sorteado) e `useEggCredit` só abre
  ovos guardados onde é permitido. Teste em `Pets_Test`.

**I4. Posição do personagem vem do cliente (trapaça de teleporte)**
- Onde: Return Pads, combate, expositores e totens (`positionOf`).
- O que acontece: o Roblox deixa o cliente mover o próprio personagem; um
  trapaceiro pode se teleportar para perto dos inimigos ou de um pad. O
  servidor já exige a ordem dos Stages e que a horda tenha caído, então o
  ganho é limitado (não dá para pular Stages nem pegar troféus de graça),
  mas acelera.
- Correção proposta: não agora. O Roblox tem o **Server Authority** (o
  servidor controla o movimento) para isso; é uma mudança grande, para
  avaliar numa fase própria, perto do lançamento.

### Pequenos

**P1. Últimos 2 segundos de missões perdidos ao sair**
- `Questing` guarda as contagens e grava a cada 2 s; ao sair, os dados já
  estão fechando quando ele tenta gravar, então o que contou nos últimos
  ~2 s se perde. Correção: gravar antes do fechamento dos dados.
- **Corrigido:** o serviço de dados ganhou `beforeClose` (chamado ao sair e
  ao desligar, antes do último salvamento); as missões gravam por ele. Teste
  em `PlayerDataIntegration_Test`.

**P2. Robux de um passe não somados se os dados não estiverem prontos**
- Comprar um passe no exato momento em que os dados estão pausados (salvamento
  falhando) não soma ao ranking Robux Spent, sem nova tentativa. Correção:
  tentar de novo por alguns segundos.
- **Corrigido:** tenta de novo a cada 5 s por até 1 minuto, enquanto o
  jogador estiver no jogo (`Main`, sem teste automático: depende do Roblox).

**P3. Pontuações dos rankings ao desligar o servidor**
- Quando o servidor desliga, a última gravação das pontuações pode não
  terminar (o desligamento não espera por ela). Perde no máximo o último
  minuto do ranking, nunca os dados do jogador. Correção: esperar essas
  gravações no `BindToClose`.
- **Corrigido:** ao desligar, as pontuações de quem ainda está são gravadas e
  o servidor espera as gravações em andamento (até 15 s; `Main`).

**P4. Mensagem para quem já saiu**
- Se a checagem de passes (que espera o Roblox) terminar depois que o
  jogador saiu, o servidor tenta mandar a lista de passes para ele.
  Correção: conferir que ele ainda está no jogo antes de mandar.
- **Corrigido (17/12/2026)** junto com o I1 (`sendPasses` confere).

**P5. APIs que o Roblox recomenda trocar** (para a Phase 11)
- `UserInputService.InputBegan` no clique e nos golpes → Input Action
  System.
- `Sound` no clique e nas bolhas → a nova Audio API (`AudioPlayer`).
- `TouchEnabled` no combate → `UserInputService.PreferredInput`.

**P6. Feedback: só tamanho e palavras**
- Já sabido: "asdf qwer zxcv uiop" passa. A avaliação da qualidade fica para
  a fase própria combinada.

### Documentos

**D1. A especificação não tem as decisões da Phase 10**
- As seções 19 e 20 não registram: rankings Power (o maior já alcançado),
  Rebirths e Robux Spent (sem Stage e sem troféus), Tab com Power e
  Rebirths, Friend Boost implementado, feedback com poção 1 vez por dia, a
  oferta ao sair adiada. Correção: acrescentar as "Decisão (17/12/2026)".
- **Corrigido:** a seção 8 ganhou as decisões da Phase 9 (também faltavam),
  a seção 19 as da Phase 10, a 20 a oferta adiada e a 29 a Phase 10.5;
  README e CONTINUIDADE registram a Phase 10.5.

**D2. "Pedidos para depois" do CONTINUIDADE desatualizados**
- Ainda lista como pendentes coisas já feitas na Phase 9 (ovos e Auto Hatch
  por Robux, slots 6 e 7, recuperar a sequência do login com Robux) e o nome
  Margaret (virou Lady Margaret). Correção: limpar a lista.
- **Corrigido:** a lista tirou o que já foi feito e ganhou os itens adiados
  da Phase 10.5 (APIs novas na Phase 11, Server Authority perto do
  lançamento); a linha do GitHub foi atualizada.

## 3. Etapa 3 (falta): jogar de verdade

Precisa do usuário no Studio:
1. Um passeio por todos os fluxos (clique, Rebirth, Stages, morte, pets,
   títulos, trails, loja, recompensas, missões, rankings, feedback), olhando
   o Output por erros.
2. Um teste com **2 jogadores** (Test > Server & Clients, 2 jogadores): os
   avisos para todos, os rankings e quem entra e sai.

**Feita (17/12/2026):** o usuário passou por todos os fluxos (teste A) e jogou
com 2 jogadores no Server & Clients (teste B): tudo funcionou, sem erros.

## 4. Ordem sugerida das correções

1. I2 (proteção dos laços): simples e evita falhas em cadeia.
2. I1 (passes que falham na entrada): protege quem pagou.
3. I3 (ovo pago por fora): depois da sua decisão.
4. P1 a P4 juntos (pequenos, no servidor).
5. D1 e D2 (documentos).
6. P5 fica para a Phase 11; I4 para uma fase perto do lançamento.
