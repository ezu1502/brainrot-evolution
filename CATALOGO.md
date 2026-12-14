# Catálogo de conteúdo

Listas concretas do jogo (Brainrots, pets, títulos, trails e depois loja...),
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

**Guardados para depois:** os nomes **Gerald** e **Margaret** (pets de nome
próprio, para um mundo futuro ou um evento). **Ideia futura:** trocas de pets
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

- **Prism**, a especial: não se vende, fica escondida até o jogador ter;
  virá por roleta ou Robux em outra fase.
- **Nomes guardados para os mundos futuros**, do mais fraco ao mais forte:
  Ice Crystal, Thunderstorm, Lava, Golden, Diamond, Aurora, Plasma, Comet,
  Void e, por último, **Supernova**.

**Regras de manutenção (pets, títulos e trails)**
- O **id nunca muda** depois que algum jogador tem o item: é o que fica
  salvo. Trocar o nome é só editar `Labels`.
- Um item novo é uma linha nova no `Balance` (com um id novo) e o nome dele
  em `Labels`; os testes conferem que todo item tem nome.
