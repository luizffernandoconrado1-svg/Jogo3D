# Jogo2D: protótipo de Action RPG 2D Mobile (Godot 4.7.2)

Action RPG **2D top-down** no estilo dos MMORPGs clássicos (inspirado em Metin2), feito para celular (Android/iOS).
Roda sem nenhum asset externo. Personagens, cães, NPCs e cenário são **desenhos provisórios feitos por código** (`_draw()`), e cada um pode ser trocado por sprites depois.

> Esta é a versão 2D do branch 3D `claude/action-rpg-mobile-godot-4pvea9`.
> Os autoloads e as interfaces foram reaproveitados. Personagem, monstros, NPCs e mapa foram reescritos em 2D.

**O que já funciona:**
- **Criação de personagem:** Nickname e 4 classes (Guerreiro, Mago, Arqueiro, Curandeiro). Começa na cidade, **sem equipamentos, Lv 1, 0 XP e 50 Gold**.
- **Jogador** (`CharacterBody2D`):
  - joystick virtual e teclado;
  - ataque básico em combo de 3 golpes, com mira automática;
  - 4 habilidades por classe e botão de interação;
  - poções rápidas;
  - **camadas visuais de equipamento**: cada um dos 7 slots aparece por cima do corpo.
- **Cães** (`CharacterBody2D`), fora da cidade:
  - Cães Selvagens (Lv 1–3, passivos) e Lobos Alfa (Lv 4–10, agressivos);
  - IA de patrulha → perseguição → ataque → retorno;
  - barra de vida simples e nome com nível.
- **Drop 2D:** XP direto ao jogador, Gold no chão e chance de itens. Coleta encostando, tocando no drop ou com o botão "Pegar".
- **4 NPCs na cidade:** Vendedora Geral, Ferreiro (+1 a +9 com chance de falha), Mercador de Armaduras e Mercador de Armas.
- **Missões iniciais:** contador na HUD (ex.: `Cães derrotados: 2/5`) e recompensa de XP e Gold.
- **Visual dark fantasy:** mundo escuro com luzes quentes (tochas, postes, janelas, braseiros), neblina, vinheta e chuva opcional. HUD com medalhão da classe, barras HP/MP/Energia em moldura de bronze, minimapa ornamental, barra de habilidades 1–4 e janela **INVENTÁRIO** com silhuetas dos slots, grelha, peso e Gold.

---

## 1. Como rodar

1. Abra o **Godot 4.7.2.stable**, clique em *Import* e selecione o `project.godot`.
2. Pressione **F5**. A cena inicial é `scenes/ui/CharacterCreation.tscn`.
3. Para testar o mapa direto, abra `scenes/world/MainWorld.tscn` e pressione **F6**. O arqueiro "Conrado" é criado automaticamente.

| Ação | Touch | Teclado/Mouse (PC) |
|---|---|---|
| Mover | Joystick fixo no canto inferior esquerdo (tocar em outro ponto da metade esquerda também funciona) | WASD / setas / arrastar com o mouse |
| Ataque (segure para o combo) | Botão redondo grande (espada), canto inferior direito | Espaço / J |
| Habilidades 1–4 | Barra central na base da tela | 1, 2, 3, 4 |
| Interagir/Pegar | Botão **Falar/Pegar** ao lado do ataque | E |
| Poção HP / MP | Botões de frasco vermelho / azul | Q / R |
| Pegar drop | Tocar no drop | Clicar no drop |
| Abrir loja | Tocar no NPC (se estiver longe, o personagem anda até ele) | Clicar no NPC |
| Mochila / Personagem / Diário / Opções | 4 atalhos no canto inferior direito | I (ou B) / C / L / Esc |
| Ver missões | Tocar no rastreador de missão (esquerda) | L |

No PC, o mouse simula o toque porque `emulate_touch_from_mouse` está ligado.

---

## 2. Estrutura de pastas

```
res://
├── project.godot                  # Autoloads, renderer Compatibility, layers 2D, paisagem
├── autoloads/
│   ├── EventBus.gd                # Sinais globais (monstro morto, NPC visitado, mensagens...)
│   ├── GameManager.gd             # Personagem: nick, classe, nível, XP, gold, atributos, zonas seguras
│   ├── ItemDatabase.gd            # Catálogo de ItemData + estoque das lojas + loot
│   ├── InventoryManager.gd        # Inventário (30) + 7 slots de equipamento
│   └── QuestManager.gd            # Missões em cadeia e contador
├── scripts/
│   ├── core/Enums.gd              # Classes, slots, tipos, camadas de física
│   ├── items/ItemData.gd          # Resource dos itens (com equip_texture para a camada 2D)
│   ├── player/
│   │   ├── Player.gd              # CharacterBody2D: movimento, combate, skills, equipamento
│   │   └── CharacterLayer.gd      # Uma camada do paper doll 2D (corpo ou peça)
│   ├── combat/
│   │   ├── SkillLibrary.gd        # 4 habilidades por classe (dados, distâncias em px)
│   │   └── Projectile.gd          # Flechas / magias (Area2D)
│   ├── enemies/
│   │   ├── EnemyDog.gd            # IA dos cães (máquina de estados), barra de vida, drop
│   │   └── EnemySpawner.gd        # Mantém N cães por área e os faz renascer
│   ├── npcs/NPCShop.gd            # Compra, venda e refinamento (StaticBody2D)
│   ├── world/
│   │   ├── MainWorld.gd           # Monta e conecta o mapa + escuridão (CanvasModulate) (não é @tool)
│   │   ├── WorldGround.gd         # Chão escuro: grama, lama, estrada com poças, calçamento
│   │   ├── StoneWall.gd           # Muralha/torre de pedra em visão 3/4 (tijolos e ameias)
│   │   ├── House.gd               # Casa com telhado, porta e janelas acesas (+ luz)
│   │   ├── Prop.gd                # Barril, caixote, rocha, pinheiro, árvore morta, túmulo, poço...
│   │   ├── TorchLight.gd          # Tocha, poste, braseiro e vela com luz cintilante
│   │   ├── LightFactory.gd        # PointLight2D com textura radial gerada por código
│   │   ├── AtmosphereLayer.gd     # Neblina + vinheta (shader) e chuva opcional
│   │   ├── WorldOverlay.gd        # Nomes, barras e textos flutuantes sem escurecer
│   │   ├── SafeZone.gd            # Área retangular da cidade (monstros não entram)
│   │   └── LootDrop.gd            # Gold/itens no chão com brilho e etiqueta
│   ├── ui/
│   │   ├── DarkUI.gd              # Paleta, tema e molduras de bronze (estilo dark fantasy)
│   │   ├── IconPainter.gd         # Ícones desenhados (slots, armas, poções, habilidades, menus)
│   │   ├── CharacterCreation.gd   # Nickname + 4 classes (cartões com retrato)
│   │   ├── GameHUD.gd             # Monta toda a HUD e gerencia as janelas
│   │   ├── HudStatusPanel.gd      # Medalhão da classe, nível, barras HP/MP/Energia
│   │   ├── MinimapUI.gd           # Minimapa com moldura ornamental
│   │   ├── MobileControls.gd      # Multitoque: joystick, ataque, barra 1-4, atalhos
│   │   ├── VirtualJoystick.gd     # SEM class_name (carregado com preload)
│   │   ├── TouchActionButton.gd   # Botão redondo/quadrado com ícone e recarga
│   │   ├── DarkWindow.gd          # Base das janelas: cabeçalho + botão X
│   │   ├── ItemSlotUI.gd          # Quadrado de item (raridade, +N, quantidade, silhueta)
│   │   ├── InventoryUI.gd         # INVENTÁRIO: silhuetas, grelha, peso, Gold
│   │   ├── ShopUI.gd              # Loja / Ferreiro
│   │   ├── JournalUI.gd           # Diário de missões
│   │   ├── CharacterUI.gd         # Atributos do personagem
│   │   └── OptionsUI.gd           # Chuva, voltar ao menu
│   └── fx/
│       ├── FloatingText.gd        # Números de dano / textos flutuantes
│       └── RingEffect.gd          # Círculo de área das habilidades
├── scenes/
│   ├── ui/CharacterCreation.tscn  # Cena inicial
│   ├── world/MainWorld.tscn       # Cidade + zona de caça
│   ├── player/Player.tscn
│   ├── enemies/EnemyDog.tscn
│   └── npcs/NPCShop.tscn
├── resources/items/               # (opcional) .tres de ItemData criados no editor
└── docs/MONTAGEM_MAINWORLD.md     # Passo a passo no editor
```

---

## 3. Autoloads

| # | Nome | Responsabilidade |
|---|---|---|
| 1 | `EventBus` | Sinais globais: `enemy_killed(id, nível, Vector2)`, `npc_interacted`, `item_upgraded`, `item_bought`, `notify`, `pickup_feed`, `rain_toggled`, `player_died`, `safe_zone_changed` |
| 2 | `GameManager` | `create_character()` (Lv 1, 0 XP, 50 Gold), `add_xp()` com level up, `add_gold()`/`spend_gold()`, `compute_stats()`, `is_in_safe_zone(Vector2)` |
| 3 | `ItemDatabase` | Itens tier 1 (lojas, Lv1) e tier 2 (drop, Lv5), estoque por loja, `roll_loot()` |
| 4 | `InventoryManager` | 30 slots, 7 slots de equipamento (Arma, Armadura, Elmo, Calça, Luva, Bota, Escudo), bônus somados, peso total (`get_total_weight()`) |
| 5 | `QuestManager` | Missões: falar com o Mercador de Armas → comprar equipamento → 5 Cães Selvagens → refinar no Ferreiro → 5 Lobos Alfa |

O fluxo ao matar um cão é este:

```
EnemyDog._die() → GameManager.add_xp()     → HUD (XP/Level)
                → EventBus.enemy_killed    → QuestManager → HUD "Cães derrotados: 3/5"
                → LootDrop.spawn_gold/item → jogador coleta → Gold / Inventário
```

---

## 4. Sistemas

### Camadas visuais de equipamento (paper doll 2D)
`Player/Visual/Layers` contém uma `CharacterLayer` por parte. A ordem de desenho é:
`Shield → Body → Pants → Boots → Armor → Gloves → Helmet → Weapon`

- Ao equipar, a camada do slot aparece com a cor do item. Se o item tiver `equip_frames` ou `equip_texture`, o sprite é usado no lugar da forma provisória (veja *Sprites e spritesheets*).
- Ancoragem dos sprites: armaduras, elmo, calça, luva e bota têm os **pés na origem**. Arma e escudo são **centralizados**. A camada da arma fica na mão (`WEAPON_HAND_POS`).
- O elmo esconde o cabelo do corpo base. O corpo base é desenhado "pelado", só com roupa íntima.
- Para arte própria do corpo, adicione `Visual/AnimatedSprite2D` com as animações `idle`, `run`, `attack` e `death`. O corpo provisório some e as camadas de equipamento continuam.

### Visual dark fantasy (iluminação 2D)
- **Escuridão:** um `CanvasModulate` chamado `Darkness` escurece o mundo. Na cidade a cor é `TOWN_AMBIENT` (um pouco mais clara); fora dela, `WILD_AMBIENT`. A troca é suave, ligada a `EventBus.safe_zone_changed`.
- **Luzes quentes:** `TorchLight` (tocha, poste, braseiro, vela) e as janelas das `House` usam `PointLight2D` com textura radial gerada por código (`LightFactory`). Há ainda uma pequena luz no jogador, uma lanterna em cada NPC e um brilho em cada drop.
- **Atmosfera:** `AtmosphereLayer` (CanvasLayer 3) desenha neblina animada e vinheta com um shader, e a chuva em espaço de tela. A chuva liga e desliga em **Opções**. A neblina fica mais densa fora da cidade.
- **Legibilidade:** nomes, barras de vida, olhos brilhando dos cães, feixes de itens raros e números de dano são desenhados no `WorldOverlay` (CanvasLayer 2 que acompanha a câmera), que não é escurecido.
- **Cidade × área externa:** a cidade tem calçamento de pedra, muralhas com ameias, torres no portão, casas com janelas acesas, postes e poço na praça. Fora dela há grama escura com lama, estrada com poças, pinheiros, árvores mortas, rochas, ruínas, um cemitério com velas e postes ao longo da estrada.

### HUD (layout pensado para o polegar)
| Região | Conteúdo |
|---|---|
| Superior esquerdo | Medalhão com retrato da classe, nível em losango, barras HP (vermelha), MP (azul) e Energia (verde); rastreador de missão abaixo |
| Superior direito | Minimapa em moldura ornamental (o "+" alterna o zoom) e contador de Gold |
| Base central | Barra de habilidades 1–4 com recarga e, abaixo, uma barra fina de XP |
| Inferior direito | Ataque (grande), Falar/Pegar, poções HP/MP e os atalhos Mochila, Personagem, Diário e Opções |
| Esquerda | Joystick virtual (aparece onde o polegar toca) e feed de itens coletados |

O centro da tela fica livre. Com uma janela aberta, o joystick e os botões de combate somem, mas a barra 1–4 e os atalhos continuam funcionando.

**Energia:** cada golpe básico gasta 3 de energia, que regenera 12 por segundo. Sem energia, o golpe não é bloqueado: só fica 60% mais lento.

**Janela INVENTÁRIO:** cabeçalho "INVENTÁRIO" com botão **X**; silhuetas dos 7 slots em volta de um boneco à esquerda; grelha de 30 itens (bordas na cor da raridade, +N e quantidade) à direita; barra de **peso/capacidade** (`InventoryManager.MAX_WEIGHT`); contador de **Gold**; detalhes do item e botões Equipar/Usar/Desequipar. Toque duplo usa ou equipa o item.

### Sprites do pacote Noru (`assets/noru/`)
O pacote de arte enviado fica em `res://assets/noru/` com a mesma estrutura do pacote (veja `assets/noru/AGENTS.md`):

```
assets/noru/
├── manifest.json, AGENTS.md, LICENCA.txt, README_PACOTE.md, PROMPT_IA.txt
├── Novo_Mapa_Novo_Estilo.tmx, *.tsx, *.tiled-project   # mapa do Tiled (faltam as imagens dos tilesets)
├── personagens/<nome>/<nome>.json                    # corpo de cada classe
│   └── sheets/<anim>.png  ou  frames/<anim>/<direcao>/NN.png
├── mobs/cao_selvagem/ e mobs/lobo_alfa/              # cães (mesmo formato) — ainda não enviados
├── equipamentos/<id_do_item>/                        # peças dos 7 slots (mesmo formato) — opcional
└── itens/<id_do_item>.png                            # ícones do inventário — opcional
```

- `SpriteSheetLoader` lê o `<nome>.json` (tamanho do quadro, fps, quadros por direção, pivô nos pés) e monta um `SpriteFrames` com animações `<anim>_<direcao>` nas 8 direções. Usa a folha (`sheets/`) se existir; senão, os quadros soltos (`frames/`).
- `DirectionalSprite` escolhe a direção pelo movimento (setores de 45°) e, se faltar uma direção, espelha a oposta (west ← east) com filtro **Nearest**.
- Pasta por classe (`GameManager.CLASS_DATA[...]["sprite_folder"]`): Guerreiro `guerreiro_inicial`, Mago `mago_inicial`, **Arqueiro `arqueiro_veterano`**, Curandeiro `priest`. Pasta ausente = desenho provisório.
- **Corpo e equipamento:** a camada `Layer_Body` recebe o corpo; as camadas dos 7 slots recebem `equipamentos/<id>/` (mesmas animações e direções), sincronizadas com o corpo. Para um visual "pelado → equipado", coloque em `personagens/<nome>/` a versão sem equipamento e uma pasta por peça em `equipamentos/`. Com sprite real no corpo, peças **sem** sprite não desenham o placeholder por cima.
- Sem animação de corrida, o personagem usa a pose parada com um leve "pulo" ao andar. Sem `idle`, a pose parada é o 1º quadro do ataque.
- Cães: `TYPE_DATA[...]["sprite_folder"]` ou `Sprite Folder` no Inspector. NPCs: `Sprite Folder` no Inspector do `NPCShop`.

### Sprites e spritesheets (PixelLab)
Tudo está preparado para trocar os desenhos por arte:

| Onde | Campo | Como funciona |
|---|---|---|
| Peças dos 7 slots (`ItemData`) | `Equip Frames` (SpriteFrames) | Toca as mesmas animações do corpo (`idle`, `run`, `attack`, `death`), com sufixo de direção opcional `_down`, `_up` ou `_side` |
| | `Equip Texture` + `Sheet Hframes/Vframes/Fps` | Spritesheet em loop ou imagem única |
| | `Sprite Offset` | Ajuste fino da posição |
| | `Icon` | Ícone na grelha do inventário e na loja |
| Corpo do jogador | `Player/Visual/AnimatedSprite2D` | Mesmas animações e sufixos; o corpo provisório some |
| Cães | `Sprite Frames` no Inspector do `EnemyDog` (ou um filho `AnimatedSprite2D`) | `idle`, `walk`, `run`, `attack`, `death` (sufixo `_side` opcional) |
| NPCs e cenário | Filho `Sprite2D`/`AnimatedSprite2D` no `NPCShop` ou no `Prop` | Desliga o desenho provisório |
| Retrato da HUD | `HudStatusPanel.portrait_texture` | Substitui o busto encapuzado |

Âncora: armaduras, elmo, calça, luva e bota com os **pés na origem**; arma e escudo **centralizados**.

### IA dos cães
```
IDLE ──timer──► PATROL ──vê jogador (Alfa) ou é atacado──► CHASE ──no alcance──► ATTACK
  ▲                                                          │                  │
  └──── RETURN ◄── jogador na cidade / morto / longe do spawn ┴──────────────────┘
qualquer estado ──HP 0──► DEAD (XP + gold + itens; o EnemySpawner renasce o cão)
```
Os cães nunca entram na `SafeZone`. Ao voltar ao ponto de spawn, recuperam todo o HP.

### Unidades
Tudo em pixels: ~32 px equivalem a 1 metro. A cidade tem 1280×1280 px, centrada na origem, com o portão ao sul (+Y). O mapa vai de (-3840, -1920) a (3840, 5760).

### Camadas de física 2D
| Camada | Uso | Máscara |
|---|---|---|
| 1 World | Muralhas, árvores, bordas | — |
| 2 Player | Jogador | World + NPCs |
| 3 Enemies | Cães | World |
| 4 NPCs | Vendedores | — |
| 5 Loot | Drops (Area2D) | Player |

---

## 5. Compatibilidade com Godot 4.7.2

- `VirtualJoystick.gd` **não** usa `class_name`, para não conflitar com classes nativas. O `MobileControls.gd` o carrega com `const VirtualJoystickScript = preload(...)`.
- Não há inferência `:=` em expressões `Variant`, como acesso a `Dictionary`, elementos de `Array` sem tipo ou `get()`. Esses casos usam tipo explícito (`var x: int = dict["k"]`).
- Nenhum script é `@tool`. O `MainWorld.gd` só cria e posiciona os nós que **faltam** e nunca move nós já posicionados no editor. O mesmo vale para luzes (`Light`, `PlayerLight`, `Lantern`, `WindowLight`) e colisões criadas por `TorchLight`, `House`, `StoneWall`, `Prop` e `NPCShop`: se o nó já existir, ele é mantido.
- As luzes usam o renderer **Compatibility** (bom para celulares). Se o desempenho cair num aparelho fraco, reduza o número de `TorchLight` ou o `light_scale`.

## 6. Montagem no editor

O passo a passo para montar o `MainWorld.tscn` à mão e trocar os desenhos provisórios por sprites está em **[docs/MONTAGEM_MAINWORLD.md](docs/MONTAGEM_MAINWORLD.md)**.
