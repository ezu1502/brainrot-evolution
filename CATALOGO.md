# Catálogo de conteúdo

Listas concretas do jogo (Brainrots, pets, títulos, trails, retenção, loja, rankings e social),
como pede a seção 29 da [especificação](brainrot_evolution_scope.txt): aqui
ficam os itens, nomes e números de cada um; as regras ficam na especificação.
Começado em 11/12/2026 (Phase 6), com só o que cada fase precisa.

**Onde cada coisa vive no código** (este documento é o resumo para ler; o
código é a fonte):

| O quê | Onde |
|---|---|
| Ordem, id, base e preço | `src/shared/config/Balance.luau` (`brainrots`) |
| Nome mostrado | `src/shared/content/Labels.luau` (`brainrots.names`) |
| Cor provisória (até os modelos 3D) | `src/shared/content/BrainrotLooks.luau` |

## Brainrots (Mundo 1)

Nomes da lista do usuário (11/12/2026), na ordem dos pedestais. Bases e preços
**provisórios**: os definitivos saem da fase final de números. O preço é o que
o Return Pad do Stage indicado paga; cada um custa cerca de 3× o anterior.

| # | id (permanente) | Nome | Base (por clique) | Preço (troféus) | Preço = Stage | Cor provisória |
|---|---|---|---|---|---|---|
| — | (nenhum) | — | +1 | — | — | aparência normal |
| 1 | `brainrot01` | Trippi Troppi | +2 | 16 | 2 | #2FBF71 |
| 2 | `brainrot02` | Bombombini Gusini | +5 | 41 | 4 | #16A9E0 |
| 3 | `brainrot03` | Pot Hotspot | +12 | 105 | 6 | #FF8A2A |
| 4 | `brainrot04` | Blueberrini Octopussini | +30 | 429 | 9 | #E5338C |
| 5 | `brainrot05` | Cacto Hipopotamo | +75 | 1,1 mil | 11 | #8A5CF6 |
| 6 | `brainrot06` | Zibra Zubra Zibralini | +180 | 2,81 mil | 13 | #FFC21C |
| 7 | `brainrot07` | Cocofanto Elefanto | +450 | 11,5 mil | 16 | #E0472E |
| 8 | `brainrot08` | Glorbo Fruttodrillo | +1,1 mil | 29,5 mil | 18 | #00C2B8 |
| 9 | `brainrot09` | Espressona Signora | +2,7 mil | 75,5 mil | 20 | #C7F25A |
| 10 | `brainrot10` | Orangutini Ananasini | +6,5 mil | 309 mil | 23 | #FF5FA2 |
| 11 | `brainrot11` | Girafa Celeste | +16 mil | 792 mil | 25 | #3D5AFE |
| 12 | `brainrot12` | Burbaloni Luliloli | +40 mil | 2,02 mi | 27 | #FF7043 |
| 13 | `brainrot13` | Tric Trac Baraboom | +100 mil | 8,3 mi | 30 | #B388FF |
| 14 | `brainrot14` | Cappuccino Assassino | +250 mil | 21,2 mi | 32 | #FFD600 |
| 15 | `brainrot15` | Bombardiro Crocodillo | +600 mil | 87,1 mi | 35 | #FF1744 |

**Regras de manutenção**
- O **id nunca muda** depois que algum jogador tem o Brainrot: é o que fica
  salvo. Trocar o nome é só editar `Labels`.
- A linha N da tabela é o pedestal com `Index` N no mapa.
- Os modelos 3D (fase posterior) substituem a cor provisória.

## Ovos e pets (Mundo 1)

Phase 7. Nomes da lista do usuário (14/12/2026); onde faltou, completei no
mesmo estilo (marcados com \*). Nome de gente (Jonathan, Charles) é o humor
absurdo do usuário e fica **raro**. Números **provisórios**.

| O quê | Onde |
|---|---|
| Ovos, pets, chances, multiplicadores, inventário, fusão | `src/shared/config/Balance.luau` (`pets`) |
| Raridades e fator de venda | `src/shared/config/Balance.luau` (`rarities`) |
| Nomes | `src/shared/content/Labels.luau` (`pets.names`, `pets.eggs`) |
| Cores das raridades | `src/client/ui/Theme.luau` (`rarities`) |

- Cada ovo tem **2 Common** (dividindo os 60% de Common: 30% e 30%) e um pet
  de cada raridade acima (decidido em 14/12/2026). A Pet Luck multiplica
  as chances de Rare a Mythic; **Secret nunca muda** e não aparece no cartão
  do ovo.
- **Requiem** = 5 pets iguais (×3); **Galaxy** = 5 Requiems iguais (×12),
  no totem Pet Fuser. Os pets equipados **somam**.
- **Venda** = preço do ovo × fator da raridade (Common 0,1 · Rare 0,2 · Epic
  0,35 · Legendary 0,5 · Mythic 0,75 · Secret 1); Requiem ×5, Galaxy ×25.

### Egg 1 (`egg1`): 26 troféus (Return Pad do Stage 3)

| id (permanente) | Nome | Raridade | Chance base | Power | Requiem | Galaxy | Venda (troféus) |
|---|---|---|---|---|---|---|---|
| `pet01` | Tiny Ladybug | Common | 30% | ×1,2 | ×3,6 | ×14,4 | 2 |
| `pet19` | Cockroach | Common | 30% | ×1,1 | ×3,3 | ×13,2 | 2 |
| `pet02` | Sleepy Owl | Rare | 25% | ×1,5 | ×4,5 | ×18 | 5 |
| `pet03` | Crazy Squirrel | Epic | 10% | ×2 | ×6 | ×24 | 9 |
| `pet04` | Golden Hamster\* | Legendary | 4% | ×3 | ×9 | ×36 | 13 |
| `pet05` | Wise Unicorn\* | Mythic | 0,99% | ×5 | ×15 | ×60 | 19 |
| `pet06` | Glitched Duck\* | Secret | 0,01% | ×8 | ×24 | ×96 | 26 |

### Egg 2 (`egg2`): 4,5 mil troféus (Return Pad do Stage 14)

| id (permanente) | Nome | Raridade | Chance base | Power | Requiem | Galaxy | Venda (troféus) |
|---|---|---|---|---|---|---|---|
| `pet07` | Lazy Dog | Common | 30% | ×4,8 | ×14,4 | ×57,6 | 450 |
| `pet20` | Noisy Beetle | Common | 30% | ×4,4 | ×13,2 | ×52,8 | 450 |
| `pet08` | Quick Fox | Rare | 25% | ×6 | ×18 | ×72 | 900 |
| `pet09` | Disco Frog\* | Epic | 10% | ×8 | ×24 | ×96 | 1,58 mil |
| `pet10` | Thunder Goat\* | Legendary | 4% | ×12 | ×36 | ×144 | 2,25 mil |
| `pet11` | Cosmic Jellyfish\* | Mythic | 0,99% | ×20 | ×60 | ×240 | 3,38 mil |
| `pet12` | Void Penguin\* | Secret | 0,01% | ×32 | ×96 | ×384 | 4,5 mil |

### Egg 3 (`egg3`): 1,27 mi troféus (Return Pad do Stage 26)

| id (permanente) | Nome | Raridade | Chance base | Power | Requiem | Galaxy | Venda (troféus) |
|---|---|---|---|---|---|---|---|
| `pet13` | Happy Lizard | Common | 30% | ×19,2 | ×57,6 | ×230,4 | 127 mil |
| `pet21` | Furious Pigeon | Common | 30% | ×17,6 | ×52,8 | ×211,2 | 127 mil |
| `pet14` | Grumpy Turtle\* | Rare | 25% | ×24 | ×72 | ×288 | 254 mil |
| `pet15` | Jonathan | Epic | 10% | ×32 | ×96 | ×384 | 444 mil |
| `pet16` | Neon Snake | Legendary | 4% | ×48 | ×144 | ×576 | 634 mil |
| `pet17` | Curious Fairy | Mythic | 0,99% | ×80 | ×240 | ×960 | 951 mil |
| `pet18` | Charles | Secret | 0,01% | ×128 | ×384 | ×1536 | 1,27 mi |

### Ovos pagos (Robux, Phase 9, decidido em 16/12/2026)

Itens aleatórios pagos (regra do Roblox): **chances fixas** (a Pet Luck e a
Luck Potion não mexem), **todas mostradas** antes da compra, Secret incluído;
onde o PolicyService proíbe, o ovo some (expositor e loja). Os pets vindos
deles **vendem por 0** (Robux nunca vira troféus). Pets exclusivos com nomes
"premium" sugeridos por mim e escolhidos pelo usuário. Os outros voltam dos
ovos de troféus com chance melhor. Preços em `Products.products`.

**Royal Egg** (`royalEgg`, índice 4): R$ 49 (1) · R$ 129 (3)

| id (permanente) | Nome | Raridade | Chance | Power | Requiem | Galaxy |
|---|---|---|---|---|---|---|
| `pet08` | Quick Fox | Rare | 40% | ×6 | ×18 | ×72 |
| `pet09` | Disco Frog | Epic | 25% | ×8 | ×24 | ×96 |
| `pet22` | **Velvet Panther** (exclusivo) | Epic | 15% | ×14 | ×42 | ×168 |
| `pet10` | Thunder Goat | Legendary | 10% | ×12 | ×36 | ×144 |
| `pet23` | **Crowned Peacock** (exclusivo) | Legendary | 6% | ×20 | ×60 | ×240 |
| `pet11` | Cosmic Jellyfish | Mythic | 3% | ×20 | ×60 | ×240 |
| `pet24` | **Diamond Swan** (exclusivo) | Mythic | 1% | ×36 | ×108 | ×432 |

**Celestial Egg** (`celestialEgg`, índice 5): R$ 99 (1) · R$ 259 (3)

| id (permanente) | Nome | Raridade | Chance | Power | Requiem | Galaxy |
|---|---|---|---|---|---|---|
| `pet14` | Grumpy Turtle | Rare | 40% | ×24 | ×72 | ×288 |
| `pet15` | Jonathan | Epic | 30% | ×32 | ×96 | ×384 |
| `pet16` | Neon Snake | Legendary | 15% | ×48 | ×144 | ×576 |
| `pet25` | **Platinum Dragon** (exclusivo) | Legendary | 9% | ×64 | ×192 | ×768 |
| `pet17` | Curious Fairy | Mythic | 4% | ×80 | ×240 | ×960 |
| `pet26` | **Eternal Phoenix** (exclusivo) | Mythic | 1,9% | ×120 | ×360 | ×1440 |
| `pet27` | **Lady Margaret** (exclusivo) | Secret | 0,1% | ×200 | ×600 | ×2400 |

**Guardados para depois:** o nome **Gerald** (pet de nome próprio, para um
mundo futuro ou um evento; **Margaret** virou a Lady Margaret). **Ideia futura:** trocas de pets
entre jogadores (Trading).

## Títulos

Phase 7. Sugestões escolhidas pelo usuário (14/12/2026); com † os nomes dele.
Rolagem: **16 troféus** (Return Pad do Stage 2), preço fixo; Auto Roll
a cada 0,8 s. Sem repetidos: tirar um título que já é seu só gasta a
rolagem. Um título novo melhor que todos os seus é equipado na hora. Números
**provisórios**.

| O quê | Onde |
|---|---|
| Títulos, chances por raridade, preço, Auto Roll | `src/shared/config/Balance.luau` (`titles`) |
| Nomes | `src/shared/content/Labels.luau` (`titles.names`) |

- A chance de cada raridade é dividida igualmente entre os títulos dela. A
  Title Luck (Upgrade × trail) multiplica Rare a Mythic; **Secret nunca muda**
  e fica escondido no painel até o jogador ter.
- Na lista, a ordem é a do painel (raridade por raridade, do mais fraco ao
  mais forte); os ids são permanentes, e os títulos acrescentados depois
  recebem o próximo número (title31 a title37 foram as reservas).

| id (permanente) | Nome | Raridade | Chance base | Power |
|---|---|---|---|---|
| `title01` | Rookie | Common | 7% | ×1,05 |
| `title02` | NPC | Common | 7% | ×1,1 |
| `title03` | Clicker | Common | 7% | ×1,15 |
| `title04` | Speedster † | Common | 7% | ×1,2 |
| `title05` | Button Masher | Common | 7% | ×1,25 |
| `title06` | Try Hard | Common | 7% | ×1,3 |
| `title07` | Grinder | Common | 7% | ×1,35 |
| `title08` | Snack Goblin | Common | 7% | ×1,4 |
| `title09` | Fast Fingers | Common | 7% | ×1,45 |
| `title10` | Main Character | Common | 7% | ×1,5 |
| `title11` | Sigma | Rare | 2% | ×1,6 |
| `title12` | Aura Farmer | Rare | 2% | ×1,7 |
| `title13` | Rizzler | Rare | 2% | ×1,8 |
| `title14` | Big Brain | Rare | 2% | ×1,9 |
| `title15` | Combo King | Rare | 2% | ×2 |
| `title16` | Trophy Hunter | Rare | 2% | ×2,1 |
| `title17` | Stage Crusher | Rare | 2% | ×2,2 |
| `title18` | Brainrot Fan | Rare | 2% | ×2,3 |
| `title31` | Lowkey Cracked | Rare | 2% | ×2,4 |
| `title32` | Built Different | Rare | 2% | ×2,45 |
| `title19` | Boss Slayer | Epic | 0,778% | ×2,5 |
| `title33` | Absolute Cinema | Epic | 0,778% | ×2,75 |
| `title20` | Pet Whisperer | Epic | 0,778% | ×3 |
| `title34` | Trippi Tropper | Epic | 0,778% | ×3,25 |
| `title21` | Mewing Master | Epic | 0,778% | ×3,5 |
| `title35` | Lord of the Pads | Epic | 0,778% | ×3,75 |
| `title22` | Ohio Survivor | Epic | 0,778% | ×4 |
| `title23` | Chaos Maker | Epic | 0,778% | ×4,5 |
| `title24` | Unstoppable | Epic | 0,778% | ×5 |
| `title25` | Sahur Legend † | Legendary | 0,5% | ×6 |
| `title36` | Certified Goat | Legendary | 0,5% | ×7 |
| `title26` | Crocodillo Pilot | Legendary | 0,5% | ×8 |
| `title37` | Patapim Prodigy | Legendary | 0,5% | ×9 |
| `title27` | Brainrot Royalty | Legendary | 0,5% | ×10 |
| `title28` | Infinite Aura | Mythic | 0,245% | ×15 |
| `title29` | Final Boss | Mythic | 0,245% | ×20 |
| `title30` | Charles's Best Friend | Secret | 0,01% | ×50 |

## Trails

Phase 7 (decidido em 12/12/2026): **sem raridade**; uma escada de **5 por
mundo**, compradas com troféus em qualquer ordem (o preço faz o ritmo: cada
uma custa o que paga o Return Pad de um Stage de referência, uma a cada cerca
de 7 Stages). A comprada já fica equipada; uma por vez. Nomes escolhidos pelo
usuário (14/12/2026): no Mundo 1, materiais e elementos simples; com \* os
que sugeri. Números **provisórios**.

| O quê | Onde |
|---|---|
| Escada, preços, bônus | `src/shared/config/Balance.luau` (`trails`) |
| Nomes | `src/shared/content/Labels.luau` (`trails.names`) |
| Cores do rastro e do cartão | `src/client/ui/Theme.luau` (`trails.colors`) |

| Degrau | id (permanente) | Nome | Preço (troféus) | Preço = Stage | Power | Title Luck |
|---|---|---|---|---|---|---|
| 1 | `trail01` | Wooden | 168 | 7 | ×1,2 | ×1,05 |
| 2 | `trail02` | Marble | 4,5 mil | 14 | ×1,5 | ×1,12 |
| 3 | `trail03` | Wind | 121 mil | 21 | ×2 | ×1,25 |
| 4 | `trail04` | Mysterious Green | 3,25 mi | 28 | ×3 | ×1,4 |
| 5 | `trail05` | Ember\* | 87,1 mi | 35 | ×4,5 | ×1,6 |
| especial | `special01` | Prism\* | não se vende | — | ×5 | ×2 |
| exclusiva | `royalVelvet` | Royal Velvet | R$ 149 (Game Pass) | — | ×5 | ×1 |
| exclusiva | `goldenComet` | Golden Comet | R$ 299 (Game Pass) | — | ×7 | ×1 |
| exclusiva | `auroraCrown` | Aurora Crown | R$ 499 (Game Pass) | — | ×10 | ×1 |

- **Prism**, a especial: não se vende, fica escondida até o jogador ter;
  virá por roleta ou Robux em outra fase.
- **Exclusivas** (Phase 9, 16/12/2026): vendidas na loja como Game Pass
  (`trailRoyalVelvet`, `trailGoldenComet`, `trailAuroraCrown`); o servidor dá
  a trail e a equipa quando o passe aparece. Dão **só Power**: Title Luck
  comprada com Robux tornaria os títulos itens aleatórios pagos.
- **Nomes guardados para os mundos futuros**, do mais fraco ao mais forte:
  Ice Crystal, Thunderstorm, Lava, Golden, Diamond, Aurora, Plasma, Comet,
  Void e, por último, **Supernova**.

**Regras de manutenção (pets, títulos e trails)**
- O **id nunca muda** depois que algum jogador tem o item: é o que fica
  salvo. Trocar o nome é só editar `Labels`.
- Um item novo é uma linha nova no `Balance` (com um id novo) e o nome dele
  em `Labels`; os testes conferem que todo item tem nome.

## Retenção (Phase 8)

Números **provisórios** (14 e 15/12/2026). Em toda recompensa, **"×N Return
Pad"** quer dizer N vezes o que paga o Return Pad do **maior Stage concluído**
pelo jogador (Stage 1 se nenhum), sem Trophy Bonus nem poção de troféus em
cima: assim a recompensa nunca fica pequena com o progresso.

| O quê | Onde |
|---|---|
| Poções, login, recompensas por tempo, AFK, missões | `src/shared/config/Balance.luau` (`potions`, `rewards`, `quests`) |
| Textos das missões e dos painéis | `src/shared/content/Labels.luau` (`quests`, `rewards`, `settings`, `potions`) |
| Códigos (**só no servidor**) | `src/server/config/Codes.luau` |

### Poções

| id (permanente) | Nome | Efeito enquanto ativa |
|---|---|---|
| `power` | Power Potion | ×2 no clique |
| `trophy` | Trophy Potion | ×2 nos troféus de Stages e bosses (junto com a Trophy Bonus) |
| `luck` | Luck Potion | ×2 na Pet Luck e na Title Luck (o Secret nunca muda) |

Não são guardáveis: valem ao receber. A mesma poção soma tempo, sem empilhar
o efeito. O tempo só corre enquanto o jogador joga.

### Login diário (ciclo de 7 dias)

Perder um dia volta ao dia 1; o dia vira à meia-noite UTC (21h no Brasil).

| Dia | Recompensa |
|---|---|
| 1 | ×1 Return Pad |
| 2 | poção Power 5 min |
| 3 | ×2 Return Pad |
| 4 | poção Luck 10 min |
| 5 | ×3 Return Pad |
| 6 | poção Trophy 15 min |
| 7 | ×10 Return Pad + poção Power 10 min + poção Trophy 10 min + poção Luck 10 min |

### Recompensas por tempo de jogo

Cronômetros independentes; um pronto espera o CLAIM e depois recomeça. **AFK**
(10 minutos sem ação do próprio jogador; o auto-clicker não conta): os
cronômetros andam a 25%.

| id (permanente) | A cada | Recompensa |
|---|---|---|
| `every5` | 5 min | ×1 Return Pad |
| `every15` | 15 min | ×2 Return Pad + poção Luck 5 min |
| `every60` | 60 min | ×6 Return Pad + poção Power 15 min |

### Missões

Todo dia (UTC) são sorteadas **4 diárias** e toda segunda-feira **10 semanais**,
as mesmas para todos; as **históricas** são marcos em ordem, 3 abertas por vez.
O que conta: inimigos derrotados, Stages concluídos, bosses, Return Pads,
ovos abertos, títulos rolados, **cliques à mão** (o auto-clicker não conta),
fusões de pets e recompensas por tempo pegas.

**Diárias (lista; 4 sorteadas por dia)**

| id (permanente) | Missão | Recompensa |
|---|---|---|
| `d_enemies1` | Defeat 50 enemies | ×1 Return Pad |
| `d_enemies2` | Defeat 100 enemies | ×2 Return Pad |
| `d_stages1` | Clear 3 Stages | ×2 Return Pad |
| `d_stages2` | Clear 5 Stages | ×3 Return Pad |
| `d_bosses` | Defeat 1 bosses | ×3 Return Pad |
| `d_pads` | Collect 3 Return Pad rewards | ×1 Return Pad + poção Trophy 5 min |
| `d_eggs1` | Open 10 eggs | ×1 Return Pad |
| `d_eggs2` | Open 25 eggs | ×2 Return Pad |
| `d_titles1` | Roll 25 titles | ×1 Return Pad + poção Luck 5 min |
| `d_titles2` | Roll 50 titles | ×2 Return Pad |
| `d_clicks` | Click 500 times | ×1 Return Pad + poção Power 5 min |
| `d_playtime` | Claim 2 playtime rewards | ×2 Return Pad |

**Semanais (lista; 10 sorteadas por semana)**

| id (permanente) | Missão | Recompensa |
|---|---|---|
| `w_enemies1` | Defeat 500 enemies | ×5 Return Pad |
| `w_enemies2` | Defeat 1.000 enemies | ×8 Return Pad |
| `w_enemies3` | Defeat 2.000 enemies | ×12 Return Pad |
| `w_stages1` | Clear 20 Stages | ×6 Return Pad |
| `w_stages2` | Clear 40 Stages | ×10 Return Pad |
| `w_stages3` | Clear 60 Stages | ×14 Return Pad |
| `w_bosses1` | Defeat 5 bosses | ×8 Return Pad |
| `w_bosses2` | Defeat 10 bosses | ×12 Return Pad |
| `w_pads1` | Collect 20 Return Pad rewards | ×5 Return Pad + poção Trophy 15 min |
| `w_pads2` | Collect 40 Return Pad rewards | ×8 Return Pad |
| `w_eggs1` | Open 100 eggs | ×5 Return Pad |
| `w_eggs2` | Open 250 eggs | ×8 Return Pad + poção Luck 15 min |
| `w_titles1` | Roll 250 titles | ×5 Return Pad |
| `w_titles2` | Roll 500 titles | ×8 Return Pad + poção Luck 15 min |
| `w_clicks1` | Click 5.000 times | ×5 Return Pad + poção Power 15 min |
| `w_clicks2` | Click 10.000 times | ×8 Return Pad |
| `w_fusions1` | Fuse pets 5 times | ×6 Return Pad |
| `w_fusions2` | Fuse pets 10 times | ×10 Return Pad |
| `w_playtime1` | Claim 15 playtime rewards | ×6 Return Pad |
| `w_playtime2` | Claim 30 playtime rewards | ×10 Return Pad |

**Históricas (em ordem; 3 abertas por vez)**

| # | id (permanente) | Marco | Recompensa |
|---|---|---|---|
| 1 | `h_rebirth1` | Rebirth 1 times | ×3 Return Pad |
| 2 | `h_stage5` | Clear Stage 5 | ×3 Return Pad |
| 3 | `h_brainrot1` | Own 1 Brainrots | ×3 Return Pad |
| 4 | `h_pets3` | Own 3 pets | ×3 Return Pad + poção Luck 10 min |
| 5 | `h_titles5` | Own 5 titles | ×4 Return Pad |
| 6 | `h_trail1` | Own 1 trails | ×5 Return Pad |
| 7 | `h_stage10` | Clear Stage 10 | ×6 Return Pad |
| 8 | `h_rebirth5` | Rebirth 5 times | ×6 Return Pad |
| 9 | `h_brainrot5` | Own 5 Brainrots | ×8 Return Pad |
| 10 | `h_stage20` | Clear Stage 20 | ×10 Return Pad |
| 11 | `h_upgrades25` | Buy 25 Upgrade levels | ×10 Return Pad + poção Power 15 min |
| 12 | `h_titles15` | Own 15 titles | ×12 Return Pad |
| 13 | `h_rebirth20` | Rebirth 20 times | ×15 Return Pad |
| 14 | `h_trail3` | Own 3 trails | ×15 Return Pad |
| 15 | `h_stage35` | Clear Stage 35 | ×20 Return Pad |

### Códigos

Ficam em `src/server/config/Codes.luau`, **só no servidor**, e de propósito
**não são listados aqui** (este documento vai para o GitHub). Cada código vale
uma vez por jogador, sem ligar para maiúsculas e espaços, e pode ter data de
fim. Os que existem hoje são provisórios, para teste.

**Regras de manutenção (Phase 8)**
- O **id nunca muda** (missões, cronômetros, poções): é o que fica salvo.
- Missão nova é uma linha na lista do `Balance`; o texto sai do contador ou
  do marco (`Labels.quests`). Um contador ou marco novo precisa de código.
- Código novo é uma linha em `Codes.luau`; nunca mudar um código já lançado.

## Loja e Robux (Phase 9)

Decidido em 15 e 16/12/2026. Preços **provisórios**: o preço que vale é o
cadastrado no Roblox (manter iguais). **Nada de troféus por Robux**, sem VIP
Teleport e sem passe de Luck (deixaria os ovos de troféus e os títulos
regulados como itens aleatórios pagos).

| O quê | Onde |
|---|---|
| Passes, produtos, preços, ordem na loja, ids por jogo | `src/shared/config/Products.luau` |
| Efeito dos passes, poções da loja | `src/shared/config/Balance.luau` (`passes`, `shop`) |
| Textos | `src/shared/content/Labels.luau` (`shop`, `store`) |
| Ícones e cores da loja | `src/client/ui/Theme.luau` (`shop`) |

### Game Passes (uma vez, para sempre)

| key | Nome | Preço | O que faz |
|---|---|---|---|
| `powerX2` | x2 Power | R$ 299 | ×2 no clique, como uma poção que nunca acaba |
| `trophiesX2` | x2 Trophies | R$ 249 | ×2 nos troféus das recompensas |
| `opAuto` | OP Auto | R$ 249 | auto-clicker de 20 cliques por segundo |
| `autoHatch` | Auto Hatch | R$ 149 | abre ovos um atrás do outro |
| `autoRebirth` | Auto Rebirth | R$ 199 | faz o Rebirth sozinho (ON/OFF no painel Rebirth) |
| `petSlot6` / `petSlot7` | Pet Slot 6 / 7 | R$ 149 / 249 | +1 pet equipado cada |
| `returnPad2x` / `returnPad10x` | Return Pad 2x / 10x | R$ 99 / 399 | libera o Return Pad que paga 2× / 10× |
| `trail...` | as 3 trails exclusivas | R$ 149 / 299 / 499 | ver Trails |

### Compras avulsas (Developer Products)

| key | Nome | Preço | O que faz |
|---|---|---|---|
| `skipRebirth` | Skip Rebirth | R$ 49 | +1 Rebirth sem o reset |
| `revive` | Revive | R$ 15 | volta no lugar ao morrer |
| `clearStage` | Clear This Stage | R$ 25 | derrota o resto da horda ao morrer |
| `restoreStreak` | Restore Streak | R$ 29 | recupera a sequência do login diário |
| `skipStage` | Skip Stage | R$ 35 | começa a jornada no Stage depois do próximo |
| `royalEgg` / `royalEgg3` | 1 / 3 Royal Eggs | R$ 49 / 129 | ver Ovos pagos |
| `celestialEgg` / `celestialEgg3` | 1 / 3 Celestial Eggs | R$ 99 / 259 | ver Ovos pagos |

Uma compra que não pode ser usada na hora vira um **crédito guardado**
(USE (n)): nunca se perde.

### Poções por troféus (parte de baixo da loja)

| Poção | Duração | Preço |
|---|---|---|
| Power Potion | 10 min | ×3 Return Pad |
| Trophy Potion | 10 min | ×3 Return Pad |
| Luck Potion | 10 min | ×3 Return Pad |

"×3 Return Pad" = 3 vezes o que paga o Return Pad do maior Stage concluído
(Stage 1 se nenhum). Somam tempo como as poções ganhas. Itens novos por
troféus são linhas novas em `Balance.shop`.

## Rankings e social (Phase 10)

Decidido em 17/12/2026. Números **provisórios**.

| O quê | Onde |
|---|---|
| Painéis, ritmo, Top N | `src/shared/config/Balance.luau` (`rankings`) |
| Friend Boost | `src/shared/config/Balance.luau` (`friends`) |
| Totem de feedback | `src/shared/config/Balance.luau` (`feedback`) |
| Textos | `src/shared/content/Labels.luau` (`ranking`, `friends`, `feedback`) |
| Visual | `src/client/ui/Theme.luau` (`ranking`, `feedback`) |

### Painéis de ranking (parede de TVs, da esquerda para a direita)

| Index | id (no nome da loja: nunca mudar) | Título | O que conta |
|---|---|---|---|
| 1 | `power` | TOP POWER | o **maior Power já alcançado** (o Rebirth não diminui) |
| 2 | `rebirths` | TOP REBIRTHS | Rebirths |
| 3 | `robux` | TOP ROBUX SPENT | Robux gastos no jogo (recibos; passes comprados no jogo; o `TestBuy` não conta) |

- Lojas `Rank_<id>_all` (todos os tempos). Um ranking semanal é uma linha com
  `period = "week"` (loja `Rank_<id>_w<semana>`, nova a cada segunda, UTC).
- Top **50**, lido a cada **2 min**; pontuações gravadas a cada **60 s** se
  mudaram e ao sair. A faixa YOU mostra a posição no Top 50 ou "50+".
- Tab do Roblox: **Power** e **Rebirths**. Abas Friends e Global: **Rebirths**
  (registrar no Creator Hub no lançamento).

### Friend Boost

| Amigos no servidor | 0 | 1 | 2 | 5 | 20 |
|---|---|---|---|---|---|
| Power | ×1 | ×1,2 | ×1,4 | ×2 | ×5 |

+0,2 por amigo (somado, sem limite), em todo ganho de Power. Pílula "x1.4
Friend Boost" no HUD.

### Totem de feedback

- 20 a 500 caracteres, pelo menos 4 palavras, **uma mensagem por dia** (UTC).
- Recompensa: **Luck Potion de 10 min**. A avaliação da qualidade (prêmio
  maior para o que for útil) fica para depois.
