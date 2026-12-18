# Phase 11 — polimento: de "projeto" para "jogo terminado"

Plano de 17/12/2026, aprovado pelo usuário. Ler antes:
[CONTINUIDADE.md](CONTINUIDADE.md), a
[especificação](brainrot_evolution_scope.txt) (seção 26, identidade visual e
experiência sensorial) e as capturas em `captures/` (só locais).

**Objetivo (usuário, 17/12/2026):** quem entra no Brainrot Evolution sente um
jogo terminado. O desenho do mapa fica; mudam textura, luz, céu, som e
acabamento. Regras e números não mudam (isso é da fase final de números).

Cada etapa: canvas primeiro quando for interface, um passo por vez, o teste do
usuário com capturas de antes e depois, commit só com autorização.

## 1. Decisões (17/12/2026)

- **Os botões "+[QTD] Power"** (os 3 de baixo da HUD) eram da monetização e
  passaram despercebidos na Phase 9. **Ficam para depois da Phase 11**, numa
  correção própria; a Phase 11 não mexe neles.
- **Arte da HUD:** imagens PNG (fundo transparente) desenhadas pelo usuário em
  `art/hud/`, **versionadas no git**; enviadas ao Roblox e usadas por id no
  `Theme`. A lista de cada imagem está na seção 3.
- **`captures/`:** capturas de trabalho, **fora do git** (como `references/`).
- **Referências:** por enquanto nenhuma em `references/`; o ponto de partida é
  o próprio mapa.
- **Modelos 3D** (Brainrots, ovos, inimigos, pets): pela geração 3D do próprio
  Roblox no Studio (um pedido curto por modelo), cada um aprovado pelo usuário.
  Blender pela API fica de fora (gasta tokens demais). Alternativas se o
  resultado não agradar: Creator Store (conferir licença) ou um artista.
- **Som:** identidade sonora própria: música e SFX da biblioteca de áudio
  licenciada do Roblox, escolhidos pelo usuário a partir de uma lista minha;
  tudo na Audio API.
- **Opinião registrada:** objetivo viável; o que mais rende é luz, céu e
  atmosfera, tirar o que é provisório e os bugs, e o som; o mais caro são os
  modelos 3D. Cuidado com desempenho no celular (o Low Detail Mode desliga o
  que pesar).

## 2. Lista única, por etapa

Origem entre parênteses.

### Etapa 1: bugs e provisórios à vista
1. **Z-fighting** na entrada dos Stages: duas peças no mesmo plano na parede
   (`visual_glitch.png`). Corrigir no gerador e **varrer o mapa inteiro** por
   código atrás de peças coplanares sobrepostas.
2. **Expositores 4 e 5** (ovos pagos) fora da base verde e em cima do Pet Fuser
   (`eggs.png`): lugar próprio, com base.
3. **Placa "STAGE 1"** grande da entrada, cortada atrás da HUD ao olhar para
   trás (`in_stage.png`).
4. As placas "STAGE N" viram texto 2D "STAGE X - Recommended Power: Y"
   (10/12); barreira vermelha da saída mais visível na luta (10/12).

### Etapa 2: luz e céu
5. Iluminação Future, Atmosphere, céu próprio, correção de cor, bloom leve,
   raios de sol; dia e noite com cara própria (hoje: luz chapada, céu padrão,
   sombras duras).
6. O pad em que o jogador está emitindo luz de verdade, bonito à noite (Phase 3).
7. Low Detail Mode passa a desligar os efeitos pesados (Phase 8).

### Etapa 3: texturas e materiais
8. Chão com variação (hoje uma pedra repetida com emendas); caminhos com borda.
9. Muros de caixas pastel lisas: material, topo, profundidade (fachadas da
   "Piazza in festa"); terreno e horizonte atrás dos muros.
10. Chão dos Stages também repete (`in_stage.png`).

### Etapa 4: bolhas dos Training Pads (usuário, 17/12)
11. Bolha com brilho, reflexo e leve balanço; ao estourar, animação curta (a
    bolha estica, estoura em gotas e faíscas da cor do multiplicador, o "+N"
    salta), com o lugar pronto para o som. Fade in e fade out (08/12).
    Canvas primeiro.

### Etapa 5: objetos e modelos
12. Postes, placas, pedestais, expositores e totens com acabamento.
13. Brainrots nos pedestais (hoje estátuas cinzas), ovos (brancos), inimigos
    (cubo e bola) e pets (a bola branca nas costas): modelos gerados e
    aprovados um a um.
14. Rastro das trails mais visível (12/12).

### Etapa 6: interface
15. Ícones de verdade no lugar dos emoji (seção 3) e o **ícone do Robux** no
    lugar de "R$" (16/12).
16. Painel de pets menos "iniciante" (`pets_panel.png`): ícone do pet,
    raridade no cartão, ordenar e filtrar, menos espaço vazio, detalhe mais
    rico.
17. SHOP e cartão do ovo pago mais bonitos (17/12); painéis de ranking (a
    tela deitada, 17/12); painel TELEPORT (só a primeira versão, 10/12);
    faixa "STAGE N CLEAR!" mais bonita (10/12); animação do roll de títulos
    (12/12); efeitos do auto-clicker menos poluídos.

### Etapa 7: identidade sonora
18. Música da praça e dos Stages; SFX novos (clique, compra, ovo, Rebirth,
    Stage concluído com som (10/12), boss, estouro de bolha, UI).
19. Audio API no lugar de `Sound`, com Music e SFX dos Settings funcionando
    (Phase 8, revisão 10.5 P5).

### Junto, quando tocar no código de entrada
20. Clique e golpes no Input Action System; detecção de toque pelo
    `PreferredInput` (revisão 10.5, P5).

### Etapa 8: fechamento
21. Capturas finais, documentos, tag e push com autorização.

**Fora da Phase 11:** os botões "+[QTD] Power" (depois dela); o bug da volta a
um Stage anterior depois de teleportar (espera a ideia do usuário para os
Return Pads); Server Authority (perto do lançamento); avaliação da qualidade
do feedback (fase própria); números (fase final).

## 3. Arte da HUD para o usuário desenhar (`art/hud/`)

PNG com fundo transparente, **256 × 256** (o jogo reduz), estilo da HUD
(contorno escuro grosso, cores chapadas). Nome do arquivo = o nome abaixo.
Hoje cada um é um emoji.

**HUD principal**
- `rebirths.png` (contador e botão Rebirth: 🔄), `trophies.png` (🏆),
  `rewards.png` (🎁), `quests.png` (📜), `settings.png` (⚙️),
  `upgrades.png` (📈), `titles.png` (👑), `pets.png` (🐾), `trails.png` (✨),
  `shop.png` (🛒), `teleport.png` (🌀), `op_auto.png` (⚡),
  `auto_click.png` (👆), `robux.png` (o ícone do Robux, no lugar de "R$").

**Upgrades**
- `upgrade_damage.png` (⚔️), `upgrade_attack_speed.png` (⚡),
  `upgrade_max_health.png` (❤️), `upgrade_move_speed.png` (👟),
  `upgrade_trophy_bonus.png` (🏆), `upgrade_pet_slots.png` (🐾),
  `upgrade_pet_luck.png` (🍀), `upgrade_title_luck.png` (👑),
  `upgrade_global_multiplier.png` (🌐).

**Poções e Friend Boost**
- `potion_power.png` (⚡), `potion_trophy.png` (🏆), `potion_luck.png` (🍀),
  `friend_boost.png` (👥).

**Missões** (podem repetir os de cima quando o tema é o mesmo)
- `quest_enemies.png` (⚔️), `quest_stages.png` (🚩), `quest_bosses.png` (👹),
  `quest_eggs.png` (🥚), `quest_clicks.png` (👆), `quest_fusions.png` (🌀),
  `quest_playtime.png` (⏰), `quest_brainrots.png` (🧠).

**SHOP (Game Passes)**
- `pass_power_x2.png` (💪), `pass_trophies_x2.png` (🏆),
  `pass_return_pad_2x.png` (💰), `pass_return_pad_10x.png` (💎),
  `pass_auto_rebirth.png` (🔁), `egg.png` (🥚). Os outros passes usam os
  ícones da HUD (OP Auto, Auto Hatch = ovo, slots = pets).

Prioridade, se quiser desenhar aos poucos: HUD principal → poções → SHOP →
Upgrades → missões.

## 5. Histórico

### Etapa 0 aprovada (17/12/2026)
- Este documento; `captures/` no `.gitignore`.

### Etapa 1 (17/12/2026): bugs e provisórios à vista
- **Decisão do usuário:** as mudanças do mapa vão num **script de polimento
  versionado**, `tools/mapbuild/polish.luau`, que ajusta o mapa do Dev Test
  sem apagar nada e pode rodar de novo; o usuário salva (Ctrl+S). O gerador
  antigo (`blockout.luau`) fica como histórico: o Dev Test tem mudanças feitas
  à mão que ele não conhece.
- **Z-fighting:** a varredura achou 335 pares de faces no mesmo plano (quase
  todos repetidos nos 30 Stages: molduras e paredes de entrada; também o
  portal contra o Stage 1, os Training Pads, pedestais, caminhos e a base do
  celular). O script aumenta 0,04 stud a peça menor de cada par (310 peças).
  Os 159 pares que sobram não são visíveis (faces de baixo apoiadas no chão,
  pontas dentro das paredes; o par das duas bases de ovos é falso alarme da
  varredura, por estarem giradas).
- **Ovos pagos:** **decisão do usuário: base própria premium.** `PremiumCarton`
  dourada e roxa com "PREMIUM", na mesma linha da base verde, com os
  expositores 4 e 5 em cima; o Pet Fuser fica livre.
- **Placas "STAGE N":** **decisão do usuário: texto flutuando na porta.** As
  placas físicas ficam escondidas (a peça vira só o ponto de referência) e o
  cliente desenha sobre cada porta "STAGE N" e "Recommended Power: Y", sempre
  de frente para a câmera, só de perto, no meio da porta (pedido do usuário)
  (`RouteVisuals`, `Theme.journey`,
  `Labels.journey`).
- **Barreira da saída:** Neon com contorno claro e brilho vermelho, para ler
  de longe (`Theme.journey.gate*`).

### Etapa 2 (17/12/2026): luz e céu
- **Céu escolhido pelo usuário** (capturas locais `sky_*`): partindo das nuvens
  3D do próprio Roblox (`Clouds`), o usuário pediu um céu menos "dia azul
  genérico", mais ousado e "de outro mundo" (referência só de clima:
  `references/doom_sky.png`), depois um rosa "mais adulto", o sol mais
  amarelado e um pouco menos de nuvens. Resultado (sky_7 e sky_8): **nuvens
  malva**, **brilho dourado do sol**, horizonte rosado suave. A sky_4 ficou
  guardada (seção 6).
- **Noite** (pedido do usuário): **estrelada e sem nuvens**, brilho violeta
  baixo no horizonte, 5000 estrelas.
- Tudo no ciclo de dia e noite (`Shared.world.DayCycle`, novo grupo `clouds`
  em cada momento do dia): amanhecer com nuvens rosadas, dia malva e dourado,
  pôr do sol pêssego, noite limpa. Ao meio-dia as nuvens levam o malva na
  própria cor (com o sol alto a luz não as tinge).
- A luz salva no mapa (modo Edit) é a do dia do ciclo (passo `sky` do
  `polish.luau`).
- **Pad ativo:** uma luz de verdade (`PointLight`) ao redor do pad em que o
  jogador está (`Theme.pad.glow*`).
- **Low Detail Mode** (Settings) passa a desligar nuvens, bloom, raios de sol
  e sombras (`DayNight.setLowDetail`).
- **Para testar:** atributo `PreviewClock` no Workspace (0 a 24) fixa a hora
  do céu, só no visual.

### Etapa 3 (17/12/2026): texturas e acabamento
- Testes com capturas (`chao_*`, `fachadas_*`): trocar só o material do chão
  muda pouco na distância do jogador; o que mais pesava eram os caminhos
  lisos sem borda e as caixas lisas em volta.
- **Decisões do usuário:** o chão **fica como estava** (a pedra de hoje); os
  caminhos ganham **meio-fio roxo** e ficam **lilás** (mármore claro); as
  **fachadas** com janelas, peitoris, venezianas coloridas, porta, cornija e
  base foram **aceitas provisoriamente** (o usuário pode mudar); as paredes
  das salas dos Stages ganham rodapé escuro e acabamento claro no topo.
- **Reversível:** cada parte do passo fica numa pasta `Polish_<passo>` e
  cada propriedade trocada guarda a original em atributos
  `Polish_Original_<propriedade>`; para desfazer, pôr o passo em `REVERT`
  no `polish.luau` e rodar (ex.: `{ "facades" }`).
- Aplicado: 12 meios-fios, 49 prédios (193 janelas e uma porta cada), 70
  paredes de Stage.

### Etapa 4 (17/12/2026): bolhas dos Training Pads
- **Decisão do usuário:** sem canvas (economia de tokens); programado direto
  e testado no pad.
- Bolha de sabão: degradê do branco para a cor, aro de brilho interno, dois
  reflexos, ondulação de gelatina; surge crescendo ("pop" de entrada) e, ao
  acabar o tempo, encolhe e some.
- Estouro: a bolha estica e some, clarão branco, anel, gotas da cor da bolha
  que caem com gravidade, faíscas, e o "+N" salta antes de subir. O som toca
  no estouro (`Theme.sounds.bubblePop`, a trocar na etapa 7).
- Números em `Theme.bubbles` (wobble, appear*, vanishDuration, popDrops,
  dropFall...).
- Pedido do usuário: bolhas um quinto maiores, com sombra suave, sombreado
  embaixo e um segundo reflexo (meia-lua de luz rebatida). Aprovado
  ("ficaram lindas").

### Arte da HUD: formato (17/12/2026)
- As imagens ficam em **`art/`**: `art/hud/` (as prontas, **no git**) e
  `art/source_images/` (as fontes geradas, **fora do git**, no
  `.gitignore`).
- **Decisão do usuário:** cada imagem é **só o ícone, com fundo
  transparente**; o jogo continua desenhando o quadrado colorido, a borda, o
  texto (TextLabel), a animação e o selo vermelho. Primeiro rascunho:
  `shop.png` (carrinho com estrela). Observações: deixar a faixa de baixo
  livre não é mais preciso (o texto é do jogo, abaixo do ícone), engrossar
  um pouco as linhas para o tamanho real (~100 px), e o verde ficaria igual
  ao botão Pets ao lado (o Shop é vermelho-tomate).

### Etapa 5 (17/12/2026): modelos dos Brainrots (em andamento)
- Testes: geração só por texto (rejeitada: "tem que ser parecido com o
  original"); modelos da Creator Store (um fiel, mas de origem incerta e com
  scripts; outros simples demais). **Decisão do usuário:** gerar **a partir
  da imagem de referência** (`references/<nome>.jpg`) e eu faço o acabamento;
  o símbolo da bandana do Cappuccino pode aparecer (decisão do usuário).
- **Animáveis:** cada modelo é gerado **em partes com nome** (Body, LeftArm,
  RightArm, Left/RightKatana, Left/RightLeg, HeadbandTails...);
  `client/world/BrainrotIdle` os anima por código perto do jogador
  (respiração, braços, pés, pontas ao vento; `Theme.brainrotIdle`).
- **Decisão do usuário:** o Brainrot aparece **inteiro e colorido** antes de
  comprar (o preço continua embaixo).
- O modelo entra no pedestal pelo passo `brainrotModels` do `polish.luau`
  (reversível): `Preview_brainrotNN` vira o `BrainrotModel` do pedestal NN e a
  estátua cinza é escondida.
- Feito: **Cappuccino Assassino** (pedestal 14). Os traços saem um pouco
  tortos (limite da geração); quando todos existirem, os piores podem ser
  gerados de novo.
- 18/12/2026: referências em `references/brainrots/` (6 eram WebP com
  extensão .png; o gerador só aceita PNG/JPG de verdade: converter cópias).
  **Gerar um por vez** (12 em paralelo falharam e deram "Rate limit").
  **Moderação:** imagens com cigarro (Espressona), bomba (Bombardiro) ou a do
  Bombombini são barradas; precisam de outra referência. Conferir a imagem
  antes de gerar.
- Feitos e aplicados nos pedestais (12): 1, 3, 4, 5, 6, 7, 8, 10, 11, 12,
  13, 14. Gerados de novo a pedido do usuário: Trippi (olhos), Cacto (um pé
  só: os dois pés vieram no mesmo lugar e foram separados à mão), Glorbo e
  Girafa (rosto), Tric Trac (olhos). As versões anteriores ficam em
  `ServerStorage.PreviewArchive` (só no lugar do Studio).
- **Decisões do usuário (18/12/2026):**
  - **Bombombini Gusini (2) sai** (as bombas são a essência dele) e entra o
    **Ecco Cavallo Virtuoso** (referência a confirmar em `references/`).
  - **Espressona Signora (9) sai** e entra a **Ballerina Cappuccina**.
    Motivo: a geração a partir da referência da Espressona (decote, meia
    arrastão) derrubou o Studio duas vezes e **rendeu ao usuário um
    banimento de 7 dias no Roblox**.
  - As trocas mudam os nomes no jogo (`Labels.brainrot02` e `brainrot09`)
    e qualquer texto que cite os antigos: fazer no código quando os modelos
    novos existirem.
- **Regra de moderação (obrigatória):** antes de gerar, olhar a imagem e
  **não enviar** nada com cigarro, armas, bombas, sangue, **roupa
  insinuante, decote, lingerie, meia arrastão ou pose sensual**. Na dúvida,
  não mandar a imagem: gerar só por texto, descrevendo um visual infantil e
  comportado, ou pedir outra referência. Uma recusa da moderação **não é
  para tentar de novo**: parar e falar com o usuário.
- Bombardiro (15): a referência v2 ainda tem bombinhas sob a asa; não gerar
  sem antes recortá-las ou ter outra imagem.
- Faltam: Ecco Cavallo Virtuoso (2), Ballerina Cappuccina (9), Bombardiro
  (15). Depois: corrigir os "glitchezinhos" visuais dos modelos prontos
  (pedido do usuário).

## 6. Designs guardados (para não esquecer)

### Céu "outro mundo denso" (sky_4, 17/12/2026)
O usuário achou que tem um charme próprio; não é o escolhido para o dia, mas
fica guardado (para um evento, um mundo novo, uma área especial ou uma noite
diferente). Captura local: `captures/sky_4_outro_mundo_denso.jpg`. Tudo
envolto numa névoa rosa leitosa, sol âmbar atrás de nuvens fechadas; o mapa
fica desbotado e sonhador. Valores (Lighting do Roblox):
- `ClockTime` 17.2 (sol baixo).
- `Atmosphere`: Color `FFB36B`, Decay `7A3A8C`, Density 0.42, Offset 0.45,
  Haze 2.6, Glare 2.2.
- `Clouds` (em `Terrain`): Cover 0.78, Density 0.85, Color `FFC9A8`.
- `SunRaysEffect`: Intensity 0.22, Spread 0.75.
- `BloomEffect`: Intensity 0.6, Size 30, Threshold 1.3.

## 4. Etapas

| Etapa | Entrega | O usuário confere |
|---|---|---|
| 0 | Esta lista e as decisões | o documento |
| 1 | Bugs e provisórios à vista | capturas |
| 2 | Luz e céu | capturas antes e depois |
| 3 | Texturas e materiais | capturas |
| 4 | Bolhas (canvas, depois o jogo) | jogar |
| 5 | Objetos e modelos 3D | cada modelo |
| 6 | Interface (canvas primeiro) | jogar |
| 7 | Identidade sonora | ouvir e escolher |
| 8 | Fechamento | revisar |
