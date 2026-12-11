# Phase 5 — economia de troféus

Plano de 10/12/2026, com as respostas do usuário. Ler antes:
[CONTINUIDADE.md](CONTINUIDADE.md) (forma de trabalho) e a
[especificação](brainrot_evolution_scope.txt), seções 2 (troféus), 4
(atributos), 22 (Rebirth) e 24 (troféus por Stage).

Cada etapa só começa com autorização, é testada, apresentada e só então vai para
um commit, também autorizado. Os números são provisórios e ficam em
`shared/config/Balance`, fáceis de alterar.

## 1. Decidido

### Upgrades
- O menu **Upgrades** da HUD abre um painel com uma linha por Upgrade: nível,
  efeito "antes → depois", preço em troféus e um botão de comprar. Cada compra
  sobe um nível; o preço cresce a cada nível.
- Lista desta fase (só sistemas que já existem): **Damage**, **Attack
  Speed**, **Max Health**, **Movement Speed**, **Trophy Bonus** e **Global
  Multiplier**. A lista deve ser fácil de aumentar ou diminuir depois (um
  Upgrade novo é uma entrada de dados mais o lugar onde o efeito é usado).
- Pet Slots, Title Luck e Pet Luck ficam para as fases de pets e títulos.
- **Todos sobrevivem ao Rebirth** (o Rebirth continua zerando só o Power).
- Efeito mostrado como multiplicador: Damage, Max Health e Trophy Bonus
  **somam** 0,1 por nível e aparecem como "1.0x → 1.1x" (não em %). O Global
  Multiplier é **multiplicativo** e caríssimo.
- Attack Speed: a espera do golpe leve diminui por nível até um mínimo (o
  pesado continua 3× o leve). Movement Speed: um pouco mais rápido por nível,
  com teto.
- Decisão (11/12/2026): o teto do Movement Speed é bem mais rápido, 50 (de
  16, +2 por nível, 17 níveis): "é meio paia ficar demorando pra se
  locomover". Testado e aprovado no jogo.

### Documentado para depois
Trails (compradas com troféus) entram junto com as coleções (pets e
títulos).

### Etapa 5: números provisórios (decidido em 11/12/2026)
- **Os números definitivos ficam para uma fase final de números**, depois que
  todos os mecanismos do jogo existirem. Até lá, tudo é provisório e fácil de
  mudar em `Balance.upgrades`.
- **Cada Upgrade é uma faixa:** `levels`, o efeito `from → to` e os **pontos
  de preço** (`at` = valor, `stage` = Stage): o nível que leva o valor até
  `at` custa o que o Return Pad daquele Stage paga. Mudar só a quantidade de
  níveis mantém o começo, o fim e os preços das pontas; um ponto no meio
  entorta a curva.
- **Muitos níveis**, para acompanhar o jogador a progressão inteira:

| Upgrade | Níveis | Efeito | Preço (Stage cujo pad paga) |
|---|---|---|---|
| Movement Speed | 44 (+1) | 16 → 60 | Stage 2 → 15 até o 50; mais íngreme de 50 a 60 (Stage 25) |
| Attack Speed | 45 (−0,01 s) | 0,70 s → 0,25 s | Stage 3 → 20 |
| Damage | 100 (+0,1x) | 1.0x → 11.0x | Stage 2 → 35 |
| Max Health | 100 (+0,1x) | 1.0x → 11.0x | Stage 1 → 33 |
| Trophy Bonus | 100 (+0,1x) | 1.0x → 11.0x | Stage 4 → 37 |
| Global Multiplier | 40 (x2) | x1 → x2⁴⁰ | Stage 12 → 60 (meta para mundos futuros) |

## 2. Etapas

| Etapa | Entrega | O usuário confere |
|---|---|---|
| 0 | Painel de Upgrades no canvas | o desenho |
| 1 | Regras puras (preço e efeito por nível) em `Balance`; dados v5 com os níveis | testes |
| 2 | Compra no servidor (confere troféus e limite) | testes |
| 3 | Efeitos ligados ao jogo (dano, espera, vida, velocidade, troféus, Global) | jogar |
| 4 | Painel na tela | comprar e sentir |
| 5 | Balanceamento com números reais | os números |
