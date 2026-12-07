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

---

## 1. Como rodar

1. Abra o **Godot 4.7.2.stable**, clique em *Import* e selecione o `project.godot`.
2. Pressione **F5**. A cena inicial é `scenes/ui/CharacterCreation.tscn`.
3. Para testar o mapa direto, abra `scenes/world/MainWorld.tscn` e pressione **F6**. Um Guerreiro "Tester" é criado automaticamente.

| Ação | Touch | Teclado/Mouse (PC) |
|---|---|---|
| Mover | Joystick (metade esquerda da tela) | WASD / setas |
| Ataque (segure para o combo) | Botão **ATQ** | Espaço / J |
| Habilidades 1–4 | Botões em arco | 1, 2, 3, 4 |
| Interagir/Pegar | Botão **Falar/Pegar** | E |
| Poção HP / MP | Botões **HP / MP** | Q / R |
| Pegar drop | Tocar no drop | Clicar no drop |
| Inventário | Botão "Inventário" | I |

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
│   │   ├── MainWorld.gd           # Monta e conecta o mapa (não é @tool)
│   │   ├── WorldGround.gd         # Desenho do chão: grama, cidade, estrada
│   │   ├── SafeZone.gd            # Área retangular da cidade (monstros não entram)
│   │   └── LootDrop.gd            # Gold/itens no chão com etiqueta
│   ├── ui/
│   │   ├── CharacterCreation.gd   # Nickname + 4 classes
│   │   ├── GameHUD.gd             # HUD: barras, gold, missão, mensagens, janelas
│   │   ├── MobileControls.gd      # Multitoque (joystick + botões)
│   │   ├── VirtualJoystick.gd     # SEM class_name (carregado com preload)
│   │   ├── TouchActionButton.gd   # Botão circular com recarga
│   │   ├── InventoryUI.gd
│   │   └── ShopUI.gd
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
| 1 | `EventBus` | Sinais globais: `enemy_killed(id, nível, Vector2)`, `npc_interacted`, `item_upgraded`, `item_bought`, `notify`, `player_died`, `safe_zone_changed` |
| 2 | `GameManager` | `create_character()` (Lv 1, 0 XP, 50 Gold), `add_xp()` com level up, `add_gold()`/`spend_gold()`, `compute_stats()`, `is_in_safe_zone(Vector2)` |
| 3 | `ItemDatabase` | Itens tier 1 (lojas, Lv1) e tier 2 (drop, Lv5), estoque por loja, `roll_loot()` |
| 4 | `InventoryManager` | 30 slots, 7 slots de equipamento (Arma, Armadura, Elmo, Calça, Luva, Bota, Escudo), bônus somados |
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

- Ao equipar, a camada do slot aparece com a cor do item. Se o item tiver `equip_texture`, o sprite é desenhado no lugar da forma provisória.
- Ancoragem dos sprites: armaduras, elmo, calça, luva e bota têm os **pés na origem**. Arma e escudo são **centralizados**. A camada da arma fica na mão (`WEAPON_HAND_POS`).
- O elmo esconde o cabelo do corpo base. O corpo base é desenhado "pelado", só com roupa íntima.
- Para arte própria do corpo, adicione `Visual/AnimatedSprite2D` com as animações `idle`, `run`, `attack` e `death`. O corpo provisório some e as camadas de equipamento continuam.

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
- Nenhum script é `@tool`. O `MainWorld.gd` só cria e posiciona os nós que **faltam** e nunca move nós já posicionados no editor.

## 6. Montagem no editor

O passo a passo para montar o `MainWorld.tscn` à mão e trocar os desenhos provisórios por sprites está em **[docs/MONTAGEM_MAINWORLD.md](docs/MONTAGEM_MAINWORLD.md)**.
