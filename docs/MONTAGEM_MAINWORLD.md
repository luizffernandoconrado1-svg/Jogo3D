# Passo a passo: montando o `MainWorld.tscn` 2D no Godot 4.7.2

O `MainWorld.gd` tem dois modos:

- **Modo rápido** (padrão): a cena tem só o nó raiz. Com `auto_build_missing = true`, o script gera chão, cidade, NPCs, spawners, árvores, jogador e HUD.
- **Modo editor**: você monta os nós com os **nomes abaixo** e o script só conecta tudo. Ele gera apenas o que estiver faltando, então dá para migrar aos poucos.

> O script **não é `@tool`** e **nunca move** um nó que já existe na cena. As posições que você definir no editor são mantidas.
> Os nós são procurados **pelo nome**. Se você renomear um nó, o script cria outro.

---

## Passo 0: configuração do projeto (já está no `project.godot`)

- **Rendering Method**: `gl_compatibility` (melhor para 2D em celulares mais simples).
- **Window**: 1280×720, *Stretch Mode* `canvas_items`, *Aspect* `expand`, orientação `Sensor Landscape`.
- **Emulate Touch From Mouse**: `On`.
- **Autoload**, nesta ordem: `EventBus`, `GameManager`, `ItemDatabase`, `InventoryManager`, `QuestManager`.
- **Layer Names → 2D Physics**: 1 World, 2 Player, 3 Enemies, 4 NPCs, 5 Loot.

## Passo 1: nó raiz

1. *Scene → New Scene → 2D Scene* (`Node2D`) e renomeie para **`MainWorld`**.
2. Anexe `res://scripts/world/MainWorld.gd`.
3. No Inspector, confira `Player Scene` = `Player.tscn` e `Npc Scene` = `NPCShop.tscn`.
4. Salve como `res://scenes/world/MainWorld.tscn`.

## Passo 2: chão (`Ground`)

- **Opção A:** um `Node2D` chamado **`Ground`** com `res://scripts/world/WorldGround.gd`, que desenha grama, cidade e estrada.
- **Opção B:** um **`TileMapLayer`** chamado **`Ground`** com o seu tileset. Mantenha-o como **primeiro filho** para ficar atrás de tudo.

## Passo 3: cidade (`Town`) e Zona Segura

```
Town (Node2D)
 ├─ TownSafeZone (Area2D) [SafeZone.gd]  Size = (1280, 1280)
 ├─ WallNorth / WallWest / WallEast (StaticBody2D, layer 1)
 ├─ WallSouthL / WallSouthR (StaticBody2D)  ← vão de 256 px no meio = PORTÃO
 └─ GateTower x2
```
1. Crie um `Node2D` chamado **`Town`** em (0, 0).
2. Adicione um **`Area2D`** chamado `TownSafeZone`, anexe `SafeZone.gd` e defina `Size` = (1280, 1280). Se não houver `CollisionShape2D`, o script cria um do mesmo tamanho. A IA dos cães usa `contains_point()` para nunca entrar na cidade.
3. Cada muralha é um `StaticBody2D` (camada 1) com um `CollisionShape2D` (`RectangleShape2D`) e um visual (`Sprite2D`, `ColorRect` ou tiles).

## Passo 4: entidades com ordenação por Y

```
Entities (Node2D)  ← Y Sort Enabled = ON
 ├─ NPCs (Node2D, Y Sort ON)
 ├─ Spawners (Node2D, Y Sort ON)
 ├─ Decoration (Node2D, Y Sort ON)  (árvores: StaticBody2D com a origem na base do tronco)
 └─ Player (Player.tscn)
```
- `Entities` precisa ser o **último** nó 2D, para ficar por cima do chão e das muralhas. O script move só esse nó para o fim da lista.
- Deixe a **origem de cada sprite nos pés**. É assim que o Y-Sort decide quem fica na frente.

## Passo 5: NPCs

1. Dentro de `Entities/NPCs`, instancie `res://scenes/npcs/NPCShop.tscn` 4 vezes.
2. Configure cada um no Inspector:

| Nó | `Npc Id` | `Npc Name` | `Shop Type` | Posição sugerida |
|---|---|---|---|---|
| NpcGeneral | `npc_general` | Vendedora Geral | GENERAL | (-384, -384) |
| NpcBlacksmith | `npc_blacksmith` | Ferreiro | BLACKSMITH | (384, -384) |
| NpcArmor | `npc_armor` | Mercador de Armaduras | ARMOR | (-384, 192) |
| NpcWeapon | `npc_weapon` | Mercador de Armas | WEAPON | (384, 192) |

- O id `npc_weapon` é **obrigatório** para a 1ª missão.
- `Custom Stock` é opcional: uma lista de ids do `ItemDatabase`. Se ficar vazia, o NPC usa o estoque padrão do seu tipo.
- No Ferreiro, `Destroy Item On Fail` ativa o modo hardcore: a partir de +4, o item quebra quando o refino falha.
- Para usar arte própria, adicione um filho `Sprite2D` ou `AnimatedSprite2D` com esse nome exato. O desenho provisório é desligado.

## Passo 6: zona de caça (Spawners)

Dentro de `Entities/Spawners`, crie um `Node2D` para cada área, com `EnemySpawner.gd`:

| Nó | Posição | `Dog Type` | `Max Alive` | Níveis |
|---|---|---|---|---|
| WildDogs_A | (0, 1150) | WILD_DOG | 4 | 1–2 |
| WildDogs_B | (-700, 1350) | WILD_DOG | 4 | 1–3 |
| WildDogs_C | (700, 1350) | WILD_DOG | 4 | 2–3 |
| Alpha_A | (0, 2560) | ALPHA_WOLF | 3 | 4–6 |
| Alpha_B | (-1120, 3200) | ALPHA_WOLF | 3 | 5–8 |
| Alpha_C | (1120, 3840) | ALPHA_WOLF | 3 | 7–10 |

Use `Spawn Radius` entre 220 e 300 px e `Respawn Time` de 10 s. Mantenha todos os spawners **fora** da `TownSafeZone`.

## Passo 7: jogador, spawn e HUD

1. Um **`Marker2D`** chamado **`PlayerSpawn`** em (0, 160), dentro da cidade. É também o ponto de renascimento.
2. (Opcional) Instancie `Player.tscn` como `Entities/Player`. Se ele já existir, **não é reposicionado**. A câmera (`Camera2D`) é criada dentro do Player, e seu zoom é o `Camera Zoom` do Inspector.
3. (Opcional) Um **`CanvasLayer`** chamado **`HUD`** com `GameHUD.gd`. O HUD cria o joystick, os botões, as barras, o contador de missão e as janelas de inventário e loja.

## Passo 8: conexões (feitas pelo `MainWorld.gd`)

```gdscript
player.set_camera_limits(MAP_RECT)              # câmera não sai do mapa
hud.bind_player(player)                         # barras HP/MP + controles touch → Player
QuestManager.start_current()                    # mostra a missão ativa na HUD
get_viewport().physics_object_picking = true    # permite tocar nos drops
```

## Árvore final de referência

```
MainWorld (Node2D) [MainWorld.gd]
├─ Ground (Node2D [WorldGround.gd] ou TileMapLayer)
├─ Town
│   ├─ TownSafeZone (Area2D) [SafeZone.gd]
│   └─ Walls / GateTowers (StaticBody2D)
├─ MapBounds (paredes invisíveis)
├─ PlayerSpawn (Marker2D)
├─ Entities (Y Sort)
│   ├─ NPCs → 4x NPCShop.tscn
│   ├─ Spawners → 6x EnemySpawner → EnemyDog.tscn (criados em tempo de execução)
│   ├─ Decoration → árvores
│   └─ Player (Player.tscn)
│       ├─ CollisionShape2D
│       ├─ Visual
│       │   ├─ AnimatedSprite2D (opcional)
│       │   └─ Layers → Layer_Shield, Layer_Body, Layer_Pants, Layer_Boots,
│       │               Layer_Armor, Layer_Gloves, Layer_Helmet, Layer_Weapon
│       ├─ NameLabel
│       └─ Camera2D
└─ HUD (CanvasLayer) [GameHUD.gd]
```

---

## Trocando os desenhos provisórios por sprites

- **Itens:** crie um `ItemData` (*New Resource → ItemData*) em `res://resources/items/` com o mesmo `id` do item gerado, por exemplo `armor_warrior_t1`. Defina `Equip Texture` com o sprite da peça, usando a mesma âncora do corpo (pés na origem). O `.tres` substitui o item gerado automaticamente.
- **Jogador:** adicione `Visual/AnimatedSprite2D` com as animações `idle`, `run`, `attack` e `death`. O corpo base provisório é escondido e as camadas de equipamento continuam por cima.
- **Cães:** adicione `AnimatedSprite2D` na raiz de `EnemyDog.tscn` (`idle`, `walk`, `run`, `attack`, `death`). A barra de vida continua sendo desenhada.
- **NPCs:** adicione `Sprite2D` ou `AnimatedSprite2D` na raiz de `NPCShop.tscn`.

## Exportando para Android
1. *Editor → Manage Export Templates → Download and Install*.
2. *Editor Settings → Export → Android*: configure o caminho do SDK e o keystore de debug.
3. *Project → Export → Add… → Android* e marque `arm64-v8a`.
4. Teste em um aparelho real. O multitoque só pode ser validado no celular.
