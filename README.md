# Brainrot Evolution

Jogo de progressão para Roblox. A especificação preliminar está em
[brainrot_evolution_scope.txt](brainrot_evolution_scope.txt); ela distingue
decisões tomadas, ideias provisórias e pontos em aberto.

## Como trabalhar

1. Instale as ferramentas com `rokit install` (Rojo 7.7.1).
2. Abra `brainrot-map.rbxl` no Roblox Studio. O mapa vive nesse arquivo.
3. Rode `rojo serve` na raiz do projeto e clique em **Connect** no plugin.

`rojo build` gera um place só com o que está em `default.project.json`, **sem o
mapa**. Não substitua `brainrot-map.rbxl` pelo resultado.

### Problemas conhecidos do Rojo

- **O `rojo serve` fecha com erro em `change_processor.rs`** (visto na 7.7.1,
  "arquivo não encontrado"). Rode-o de novo e reconecte o plugin. A causa
  provável, não confirmada, são ferramentas que gravam por arquivo temporário.
- **Um serviço novo adicionado ao `default.project.json` não aparece** no
  Studio: desconecte e conecte o plugin novamente.

Antes de testar, confira no Explorer se a mudança chegou ao Studio. Um teste
pode passar rodando uma versão antiga ou sem os arquivos novos.

## Estrutura

| Caminho | No Studio |
|---|---|
| `src/shared` | `ReplicatedStorage.Shared` |
| `src/server` | `ServerScriptService.Server` |
| `src/client` | `StarterPlayerScripts.Client` |
| `tests` | `ServerStorage.UnitTest` |

A arquitetura é um monólito modular. O servidor decide os resultados; o cliente
envia intenções e cuida da apresentação.

- `shared` não depende de `server` nem de `client`.
- `src/server/Main.server.luau` e `src/client/Main.client.luau` listam os
  módulos explicitamente. O `Bootstrap` chama todos os `init` e depois todos os
  `start`; nenhum deles pode fazer yield.
- Pastas e sistemas são criados somente na fase em que forem necessários.

### BigNum (`shared/core/BigNum`)

Valor não negativo `m * 10^e`, em tabela imutável sem metatable.

- Mantissa com 15 dígitos significativos; inteiros abaixo de 10^15 são exatos.
- `e` é um `number` inteiro limitado a ±(2^53 − 1).
- Para gastar, verifique com `gte` antes de `sub`, que recusa resultado negativo.
- Para salvar, use `serialize` / `deserialize`. `NumberFormat.short` serve só
  para exibição, trunca em vez de arredondar e usa sufixos **provisórios**.

## Dados dos jogadores (`server/platform/PlayerData`)

| Módulo | Responsabilidade |
|---|---|
| `Schema` | Formato dos dados, validação e migrações |
| `SessionStore` | Trava de sessão e escrita atômica; não repete nem espera |
| `PlayerSessions` | Estados, tentativas, autosave e saída do jogador |
| `PlayerDataService` | API para o jogo e ligação com o Roblox |
| `Config` | Todos os prazos, com verificação das relações entre eles |

Para outras partes do servidor: `get(player)` retorna dados somente leitura, ou
`nil` quando o progresso está bloqueado. `update(player, mutator)` é a única
forma de alterar progresso: retorna `false` sem executar o `mutator` fora do
estado `ready`, e não altera nada se ele falhar, fizer yield ou gerar dados
inválidos. **Toda ação que mude progresso (ou cobre algo) deve passar por ela
e tratar o retorno `false`.**

Regras de integridade:

- Não existe perfil temporário. Perfil padrão só nasce de uma leitura bem
  sucedida que não encontrou nada.
- Registro corrompido, de versão mais nova ou com migração falha não é escrito.
- Só a sessão dona da trava escreve.
- Uma escrita que retorna erro pode ter sido gravada; o código considera isso.

Estados: `loading` (até 5 tentativas), `ready`, `paused` (240 s sem confirmar
um save) e `failed` (nova rodada só a pedido do jogador, após 30 s). Autosave a
cada 60 s.

### Pausa por falha ao salvar

- O prazo de 240 s conta a partir do **início** do último save confirmado, e é
  conferido em toda leitura e alteração, não só no laço periódico.
- Pausado, o servidor mantém os dados em memória e tenta salvar a cada 15 a
  20 s, sem limite de tentativas enquanto o jogador permanecer. (O limite de
  tentativas vale para o carregamento e para o save final na saída.)
- A liberação exige um save confirmado que seja **recente** (iniciado há menos
  de 240 s) e **completo** (com exatamente os dados em memória). Uma requisição
  que retorna erro não conta, mesmo que tenha sido gravada.
- Só há uma requisição por jogador por vez. Enquanto uma não retorna, não há
  nova tentativa, e o jogador continua pausado.
- Se outro servidor tiver assumido a trava, o estado vira `failed` e a cópia em
  memória é descartada **sem ser gravada**.
- Se o jogador sair pausado, há até 5 tentativas de save final. Se todas
  falharem, as alterações desde o último save confirmado são perdidas.

### Limitação conhecida: trava de 300 s

Se um servidor cair sem liberar a trava, o jogador fica **bloqueado por até
300 s**. As tentativas automáticas duram cerca de 30 s, então ele pode precisar
usar "Tentar novamente" várias vezes. A escolha prioriza evitar duas sessões
simultâneas.

O prazo é `lockTimeout` em `PlayerData/Config.luau`. O servidor não inicia se
ele não superar `leaseTimeout` em pelo menos 60 s. Aumentar é seguro. Antes de
reduzir, considere que servidores antigos continuam com os valores antigos
durante uma atualização: o novo `lockTimeout` precisa superar em 60 s o
`leaseTimeout` de **todas as versões ainda ativas**.

A comparação da trava usa `os.time()` de servidores diferentes; a margem de
60 s também cobre pequenas diferenças entre esses relógios.

Ao mudar o formato, aumente `Schema.VERSION` e adicione a migração. Não troque
o nome do DataStore.

Em um place não publicado, ou sem acesso do Studio à API, o jogo fica
bloqueado na tela de falha. Isso é intencional.

### Teste de persistência real (pendente)

Publique como uma **experiência separada**, não como outro place da mesma
experiência: places de uma mesma experiência compartilham DataStores.

1. Faça uma cópia de `brainrot-map.rbxl` **fora do repositório** e abra a cópia,
   para que o arquivo original não seja salvo nem associado ao place de teste.
2. Com `rojo serve` rodando, conecte o plugin e confira o código no Explorer
   **antes de publicar**: o place publicado leva o que está no Studio.
3. *File → Publish to Roblox As*, criando uma experiência nova e privada.
4. Habilite *Game Settings → Security → Enable Studio Access to API Services*.

Para ver o registro gravado, rode no contexto do servidor, durante o Play:

```lua
local store = game:GetService("DataStoreService"):GetDataStore("PlayerData")
local record = store:GetAsync("player_" .. game.Players:GetPlayers()[1].UserId)
print(game:GetService("HttpService"):JSONEncode(record))
```

Verifique:

1. Entrar, sair e entrar de novo mantém `data.meta.createdAt`. A contagem
   `data.meta.sessionCount` sobe 1 por entrada; ela só aparece no registro após
   o autosave (60 s) ou o save de saída.
2. Parar o Play grava e libera a trava: o próximo Play carrega sem espera.
3. Reentrar rapidamente em outro servidor, no jogo publicado.
4. Encerrar o processo sem salvar: o jogador fica bloqueado até a trava expirar
   e depois recupera o último save.
5. Um registro alterado manualmente para um formato inválido bloqueia o jogador
   e permanece intacto.

## Testes

Com o Rojo sincronizado, entre em Play e rode no contexto do **servidor**:

```lua
require(game.ServerStorage.UnitTest.RunUnitTest)()
```

O primeiro argumento opcional filtra pelo nome do módulo de teste, por exemplo
`("BigNum")`. Novos casos vão em `tests/Cases/<Modulo>_Test.luau`.

O Roblox trata números subnormais (abaixo de cerca de `2.2e-308`) como zero.
