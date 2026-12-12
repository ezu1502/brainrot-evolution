# Catálogo de conteúdo

Listas concretas do jogo (Brainrots, e depois pets, títulos, trails, loja...),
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
