# Ferramentas de construção do mapa

Scripts Luau executados no Roblox Studio (Command Bar ou MCP), **somente** na
cópia de construção `map/brainrot-world.rbxl`. Ficam fora das pastas do Rojo e
não são sincronizados com o jogo.

| Arquivo | O que faz |
|---|---|
| `blockout.luau` | Reconstrói `Workspace.Map` do zero com a identidade aprovada I1 "Piazza in festa" e a luz de dia. Todos os números ajustáveis estão na tabela `P`. |
| `palettes.luau` | Histórico do estudo de paletas (A–C, H1–H3, I1–I3). Só funciona sobre um mapa com as cores de trabalho da E1; a I1 já é aplicada pelo gerador. |
| `previews.luau` | Só na sessão: `setTime(hora)` mistura os momentos de luz do ciclo de dia e noite; `setTime(13.5)` volta à luz salva. |
| `validate.luau` | Somente leitura. Confere capacidade, estrutura dos módulos, espaçamentos, distâncias, salas, fechamento do perímetro, linhas de visão e orçamento de peças. |

## Segurança

- O gerador recusa rodar sem o atributo `BrainrotMapWorkingCopy` no Workspace
  ou em um place publicado. Não remova essas verificações.
- Regenerar **apaga** `Workspace.Map`. Depois que houver edições manuais no
  mapa, não regenere sem antes combinar o que será preservado.
- Antes de salvar a cópia, confirme que o Rojo está desconectado nessa janela e
  que o place não tem scripts. Abrir o arquivo com `rojo serve` rodando pode
  conectar o plugin automaticamente e sincronizar os scripts do projeto.
- Backups ficam em `Documentos\brainrot-backups\mapa\<data>_<etapa>\`, com
  `MANIFEST.txt`. Não sobrescreva backups.

## Estrutura de cada módulo

`Root` (PrimaryPart invisível), `Collision` (peças invisíveis que colidem),
`Visual` (aparência, sem colisão, substituível) e `Anchors` (marcadores para os
sistemas futuros). Módulos têm o tag `MapModule` e atributos como `ModuleType`,
`PadId`, `StageIndex` e `WorldId`.

Coordenadas: `L` à direita de quem sai do spawn, `F` para a frente;
posição no mundo = `Vector3.new(L, y, -F)`.
