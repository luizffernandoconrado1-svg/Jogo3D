# Noru · Pacote do Apoiador · 01_Personagens · v1.0

**PT** · Pixel art top-down de fantasia sombria, do jogo **Noru** (canal Carlos Wendell). Personagens e mobs com animações
em 8 direções, tiles e mapa pronto para o Tiled. Instalar com IA? Abra o projeto do seu jogo no seu assistente
(Claude Code, Codex, Cursor…) e cole o conteúdo de `PROMPT_IA.txt`. O `AGENTS.md` explica tudo para a IA.

**EN** · Dark fantasy top-down pixel art from the game **Noru**. Characters and mobs animated in 8 directions, tiles and a
ready Tiled map. Using an AI coding assistant? Paste `PROMPT_IA.txt` into it; `AGENTS.md` explains the pack to the AI.

## Conteúdo / Contents
- `01_Personagens`: 9 personagens jogáveis (iniciais e veteranos) com folhas e quadros por direção, magias,
  retratos e os fontes originais (Aseprite/PixelLab).
- `02_Mobs`: 102 mobs. 70 com Idle, Walking/Running e Attack em 8 direções (22 feitos para este pacote),
  os mobs do jogo e os extras da PixelLab; vitrines por bioma.
- `03_Personagens_Extras`: 53 personagens e variações da PixelLab (alguns só com as 8 rotações).
- `04_Mundo_e_Biomas`: o mundo inteiro no Tiled (`Mapa/Novo_Mapa_Novo_Estilo.tmx`), 11 biomas + transições,
  tilesets (.tsx), atlas e prévias, City_v3.
- `05_Cidade`: a cidade nova (V3) com expansões, lojas e serviços.
- `06_Interface_HUD`: HUD autoral, menus, inventário, criação de personagem.
- `07_Itens_Armas`: ícones de itens, armas e projéteis.
- `08_Magias_VFX_Objetos`: magias, efeitos, tochas, portões e objetos animados.

## Formato / Format
- `<pasta>/<nome>/sheets/<animacao>.png`: linhas = direções na ordem **S, SE, E, NE, N, NW, W, SW** (as que existirem,
  listadas no json); colunas = quadros. / rows = directions, columns = frames.
- `<pasta>/<nome>/frames/<animacao>/<direcao>/NN.png`: os mesmos quadros soltos. / the same frames as single files.
- `<pasta>/<nome>/<nome>.json`: tamanho do quadro, fps, quadros por direção e pivô sugerido (pés). / frame size, fps, pivot.
- `manifest.json`: tudo o que existe no pacote, uma linha por animação. / every animation in the pack.
- Pixel art: importe **sem filtro** (Point / Nearest) e sem compressão. / import with nearest filtering, no compression.

## Licença / License
Veja `LICENCA.txt`. Uso em jogos (inclusive comerciais) liberado; revenda dos assets e uso para treinar IA proibidos.
Os assets foram feitos com ajuda de IA (PixelLab) e acabamento manual.

Obrigado por apoiar o Noru 3D! / Thanks for supporting Noru 3D!
