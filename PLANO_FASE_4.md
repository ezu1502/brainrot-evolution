# Phase 4 — estágios e combate

Plano de 08/12/2026, com as respostas do usuário. **Nada foi implementado.**
Ler antes: [CONTINUIDADE.md](CONTINUIDADE.md) (estado e forma de trabalho) e a
[especificação](brainrot_evolution_scope.txt), seções 3, 4, 24, 25 e 27.

Cada etapa só começa com autorização, é testada, apresentada e só então vai para
um commit, também autorizado. Os números são provisórios e ficam em
`shared/config/Balance`, fáceis de alterar.

## 1. Decidido

### Golpes
- Em área, como um golpe corpo a corpo.
- **Leve** (botão esquerdo): 0,7 s de espera. Deve poder ficar bem mais rápido
  com Upgrades.
- **Pesado** (botão direito, sem travar a câmera): espera sempre **3×** a do
  leve (2,1 s hoje) e **3,2×** o dano. Os dois fatores são configuráveis; a
  espera é derivada da do leve, então o Upgrade acelera os dois.
- Dano = Power × Damage Multiplier, sem mínimo.
- O golpe do jogador sai sempre que ele mandar, mesmo no vazio. O do
  auto-clicker só sai com um inimigo ao alcance.
- Clicar dentro do Stage também dá Power. Opção nas Settings para desligar:
  só documentada.

### Vida
- 0,7 × Power, com **mínimo de 50**. Max Health será um Upgrade.
- Recupera 15% por segundo, a partir de **1,5 s** sem golpear (configurável).
  **Todo golpe efetuado interrompe**, mesmo no vazio. Como o auto-clicker não
  golpeia sem alvo, ele não impede a recuperação.

### Inimigos
- 5 a 8 por Stage, privados de cada jogador. Perseguem dentro da sala e não saem.
- Alguns atacam de perto, outros atiram. Projéteis são desviáveis; o corpo a
  corpo é um pouco mais difícil de desviar.
- Formas provisórias agora; Brainrots no polimento. Nomes: só documentado.

### Stages
- Mundo 1 terá **35**. Bosses em 10, 20 e 30 **com horda**; o 35 **sozinho**.
- O combate é construído nas **10 salas atuais**, com código para qualquer
  quantidade; o mapa é ampliado no fim da fase.
- Power recomendado: 100 no Stage 1, ×2,5 por Stage. Com ele, um inimigo comum
  cai em uns 5 golpes leves e o jogador aguenta uns 10 golpes.
- Troféus: 10 no Stage 1, ×1,6 por Stage. Haverá um Upgrade de troféus.

### Jornada
- Só se avança vencendo todos os inimigos. Horda vencida só volta na próxima
  jornada.
- Fugir para o Stage anterior reinicia a horda abandonada; fora da sala não há
  dano. O Return Pad da sala não funciona com a horda viva.
- **Não existem troféus pendentes** (mudou em 08/12). Vencer o Stage N só
  desbloqueia o N+1 e libera os Return Pads da sala. O Return Pad do Stage N dá
  a recompensa do Stage N (× multiplicador do pad) e leva ao spawn. Morrer,
  fugir ou desconectar não tira troféus; só encerra a jornada.
- **Morte:** tela "You Died!" com Return (grátis, volta ao spawn), Revive (pago)
  e Clear this Stage (pago). **Revive:** volta no mesmo lugar com a vida cheia;
  os inimigos continuam como estavam. **Clear this Stage:** vence os inimigos
  que faltam; o Stage conta como concluído e os pads se liberam. Na Dev Test os
  dois são grátis até a monetização (aprovado em 08/12).
- Desenhos da etapa 0 aprovados em 08/12 (canvas, quadros 9 a 13).
- Rebirth e o botão STAGES ficam bloqueados durante a jornada.
- Teleporte gratuito para qualquer Stage anterior ao último concluído.
- Return Pads 2× e 10× liberados só na Dev Test até a monetização.

### Documentado para depois (não implementar)
Habilidade de cada Brainrot na tecla R; nomes dos inimigos; opção de Power no
Stage nas Settings; trocar o botão STAGES por um botão de menu "Teleport".

### Respondido em 08/12/2026
- **Clique e espera:** o clique dá Power como sempre; a espera vale só para o
  golpe. Clique durante a espera não golpeia e o golpe **não fica guardado**.
- **Leve e pesado:** esperas separadas, mas não dá para dar os dois ao mesmo
  tempo.
- **Área do golpe:** em volta do jogador, em todas as direções, sem mirar. O
  golpe do auto-clicker sai quando há inimigo dentro dessa área.
- **Botão direito:** clique curto sem mover o mouse é o golpe pesado; arrastar
  gira a câmera. No celular, botão na tela.
- **Comando de teste:** define o Power (ou os Rebirths) na hora, só na Dev Test,
  e **não é salvo**: vale só naquela sessão.

### Bosses (decidido em 10/12/2026)
- O boss aparece **depois que a horda cai**. O Stage só conclui com o boss
  vencido.
- Recompensa: o Stage de boss segue a curva normal e o Return Pad paga
  normal. **Vencer o boss dá na hora 50% da recompensa base (pad x1) daquele
  Stage**, sem mandar o jogador de volta; assim um Stage de boss rende 50% a
  mais.
- Proposta aprovada, com números provisórios e fáceis de mudar: forma
  provisória 3x maior; cai em uns 20 golpes leves com o Power recomendado;
  dano 2x o de um comum; dois ataques com aviso (pancada em área com círculo
  no chão por ~1,2 s; leque de 3 a 5 tiros a cada ~5 s); anda devagar e fica
  mais rápido abaixo de 50% da vida.
- Também decidido (10/12): CLEAR THIS STAGE num Stage de boss conclui o
  Stage mas não paga o bônus do boss; o boss nasce na altura dos outros
  inimigos, como forma provisória (o tamanho real vem com o Brainrot).
- Ordem: 5a desenho no canvas (barra do boss, aviso da pancada), 5b comando
  de teste de Power, 5c boss no servidor, 5d boss na tela e teste.

### Teleporte (decidido em 10/12/2026)
- O botão STAGES vira **TELEPORT**: um painel com os mundos (hoje só o
  World 1) e os Stages de cada um. Mais tarde também vai levar entre mundos.
- Só mundos e Stages por enquanto; o código deve permitir acrescentar outros
  destinos depois sem grande refatoração.
- Regra mantida: teleporte grátis para qualquer Stage **anterior** ao último
  concluído. Mostra todos os Stages que existem no mapa.
- Durante a jornada o botão TELEPORT fica **invisível** (não só bloqueado).
- Futuro: com o mundo 2, o maior Stage concluído passa a ser por mundo
  (migração de dados nessa hora).

## 2. A confirmar antes da etapa em que importa

| Proposta | Etapa |
|---|---|
| Tamanho da área do golpe (proposta na etapa 2, o usuário testa) | 2 |
| Intervalo mínimo entre um leve e um pesado (para não sairem juntos) | 2 |

## 3. Etapas

| Etapa | Entrega | O usuário confere |
|---|---|---|
| 0 | Tela de combate no canvas: vida, barras dos inimigos, golpe pesado, Stage concluído, "You Died!", resgate (quadros 9 a 13) | o desenho |
| 1 | Regras puras e números em `Balance`; dados v4 (troféus, maior Stage concluído) com migração | testes |
| 2 | Golpes leve e pesado em inimigos parados no Stage 1 | bater |
| 3 | Inimigos que perseguem, atacam e atiram; vida, recuperação e morte | lutar |
| 4 | Jornada: avançar, fugir, Return Pads, troféus, bloqueios da HUD | o ciclo completo |
| 5 | Bosses (o do Stage 10, com horda) | o boss |
| 6 | Teleporte pelo botão STAGES | teleportar |
| 7 | Mapa com 35 Stages (gerador, backup, publicar a cópia na Dev Test) | o mapa |
| 8 | Validação no mapa real, com atraso de rede simulado | jogar |

## 4. Notas técnicas

- **Servidor decide tudo:** golpe, alvos, dano, vida, morte, conclusão e
  troféus. O cliente envia a intenção e desenha os próprios inimigos.
- **Vida própria** em BigNum, sem depender de `Humanoid.Health` (o Power passa
  dos limites práticos); o Humanoid só é zerado na morte.
- **Posição do personagem não é confiável:** o servidor confere a ordem dos
  Stages, para teletransporte não render troféus.
- **Atraso de rede:** folga a favor do jogador no acerto de projéteis; testar
  com latência simulada.
- **O que já existe no mapa:** salas com a tag `StageRoom` (`StageIndex`,
  `IsBossRoom`), âncoras `Arrival`, `RoomVolume`, `ExitGate`, `EnemySpawn_1..8`
  e `BossSpawn`; Return Pads com a tag `ReturnPad` (`Multiplier`, `Paid`,
  `PadZone`). Salas são modelos `Atomic`. Há objetos grandes nas salas 2, 5 e 8.
- **Gerador** (`tools/mapbuild/blockout.luau`): hoje `stageCount = 10` e só a
  última sala é de boss (`k == P.stageCount`); os trechos visuais cobrem 10.
- **Reaproveitar:** `Stats` (valor do clique), `Pacer`, `PerPlayer`,
  `Entitlements`, `Contract` (remote novo entra no `InboundGate_Test`; atenção ao
  limite que descarta mensagens em silêncio, ver `input/LatestSender`).
- **Balanceamento:** só com Rebirth e pads, o Power do Stage 10 leva uns 17 min,
  o do 15 umas 5 h, o do 20 uns 7 dias. É esperado: titles, Brainrots, upgrades
  e pets ainda vão multiplicar o Power.
