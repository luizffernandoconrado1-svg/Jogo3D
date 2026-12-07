# AGENTS.md · guia para assistentes de IA (Noru · Pacote do Apoiador · 01_Personagens)

Você está ajudando alguém a usar este pacote de assets num jogo. Leia isto e o `manifest.json` antes de agir.

## O que é
Pixel art top-down (câmera alta, 3/4) de fantasia sombria. Personagens e mobs têm animações em até 8 direções.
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

## Convenções (valem para todo o pacote)
- Direções, sempre nesta ordem quando houver: `south, south-east, east, north-east, north, north-west, west, south-west`
  (S = virado para a câmera). Os jsons dizem quais linhas existem em cada folha (`linhas`).
- Folha: `sheets/<anim>.png`, uma linha por direção e uma coluna por quadro. Todos os quadros da folha têm o mesmo
  tamanho (`tamanho_quadro` no json), com o personagem alinhado pela base.
- Quadros soltos em `frames/<anim>/<direcao>/NN.png` (use quando a engine prefere arquivos separados).
- `fps` no json é o ritmo recomendado. `pivo_sugerido` = pés (base-centro), em px a partir do topo-esquerdo do quadro.
- Pixel art: filtro **nearest/point**, sem compressão, sem mipmaps; escale só por múltiplos inteiros.
- Animações chamadas `rotacoes` são poses paradas nas 8 direções (sem animação).

## Receitas por engine
- **Godot 4**: importe os PNG com filtro Nearest (Projeto > Configurações > Renderização > Texturas). Crie um `SpriteFrames`
  por personagem: para cada animação e direção, adicione os quadros (AtlasTexture com a região da folha, ou os arquivos de
  `frames/`). Nomeie `<anim>_<direcao>` e escolha a direção pelo vetor de movimento (8 setores de 45°).
- **Unity**: Texture Type Sprite (2D and UI), Filter Point, Compression None, Sprite Mode Multiple; fatie por
  `tamanho_quadro` (Grid By Cell Size); Pixels Per Unit igual à sua escala. Uma AnimationClip por animação e direção,
  com o fps do json; escolha a direção pelo ângulo do movimento.
- **GameMaker**: importe cada linha da folha como Sprite Strip (quadros = `quadros_por_direcao`), origem no pivô.
- **Phaser / JS**: `this.load.spritesheet(chave, sheet, {frameWidth, frameHeight})`; a linha da direção começa no quadro
  `linha * colunas`.
- **Tiled** (mapa pronto, se houver `mapa_tiled/`): abra o `.tmx` no Tiled 1.10+. Os tilesets já apontam para as imagens
  da própria pasta. Tiles 32×32. Camadas de objeto marcam onde os mobs nascem (`Mobs_Unity/...`).

## Regras
- Não renomeie arquivos sem atualizar o json correspondente.
- Licença: uso em jogos liberado; **não** redistribua os assets nem use para treinar IA (`LICENCA.txt`).
- Na dúvida sobre escala: os personagens têm ~75–85 px de altura no tamanho nativo.
