# Passo a passo: montando o `MainWorld.tscn` no Godot 4.7.2

O `MainWorld.gd` funciona de dois modos:

- **Modo rápido.** A cena tem só o nó raiz. Com `auto_build_missing = true`, o script gera chão, cidade, NPCs, spawners, jogador, câmera e HUD. É assim que o projeto vem.
- **Modo editor.** Você monta os nós com os **nomes abaixo** e o script apenas conecta tudo. O script só gera o que estiver faltando, então dá para migrar aos poucos (por exemplo, montar só a cidade no editor e deixar o resto automático).

> Regra de ouro: o script procura os nós **pelo nome** (`get_node_or_null("Player")`, `"NPCs"`, `"Town"`...). Se você renomear, ele cria outro.

---

## Passo 0 — Configuração do projeto (já feita no `project.godot`)

Para conferir em *Project → Project Settings*:

1. **Rendering → Renderer → Rendering Method** = `mobile`.
2. **Display → Window → Size** = 1280×720. **Stretch → Mode** = `canvas_items`, **Aspect** = `expand`.
3. **Display → Window → Handheld → Orientation** = `Sensor Landscape`.
4. **Input Devices → Pointing → Emulate Touch From Mouse** = `On` (para testar o touch no PC).
5. **Globals → Autoload**, nesta ordem: `EventBus`, `GameManager`, `ItemDatabase`, `InventoryManager`, `QuestManager` (todos com *Enable* marcado).
6. **Layer Names → 3D Physics**: 1 World, 2 Player, 3 Enemies, 4 NPCs, 5 Loot.

---

## Passo 1 — Nó raiz

1. *Scene → New Scene → Other Node → `Node3D`*, renomeie para **`MainWorld`**.
2. Arraste `res://scripts/world/MainWorld.gd` para o nó (ou *Attach Script → Load*).
3. No Inspector: `Player Scene` = `res://scenes/player/Player.tscn`, `Npc Scene` = `res://scenes/npcs/NPCShop.tscn`.
4. Salve como `res://scenes/world/MainWorld.tscn`.

Se você rodar agora (F6), o mundo inteiro é gerado. Os passos seguintes substituem as partes geradas por versões feitas à mão.

---

## Passo 2 — Ambiente e luz

1. Filho de `MainWorld`: **`WorldEnvironment`** (nome exato). No Inspector: *Environment → New Environment*. Em *Background → Mode* use `Sky`, com *Sky → New Sky → ProceduralSkyMaterial*. Ligue *Fog* com densidade baixa (0.004).
2. Filho: **`DirectionalLight3D`** renomeado para **`Sun`**. Rotação (-50, -35, 0) e *Shadow → Enabled*.
   - Dica mobile: *Directional Shadow → Max Distance* entre 40 e 60 m.

## Passo 3 — Chão (`Ground`)

1. Filho: **`StaticBody3D`** → renomeie **`Ground`**. *Collision → Layer* = 1 e *Mask* = nenhum.
2. Dentro dele:
   - `CollisionShape3D` → *Shape* = `BoxShape3D` (240, 1, 240), posição Y = -0.5.
   - `MeshInstance3D` → `BoxMesh` do mesmo tamanho (ou um terreno/`.glb`).
3. Posicione o `Ground` em (0, 0, 60): a cidade fica no norte e a zona de caça se estende para +Z.

## Passo 4 — Cidade (`Town`) e Zona Segura

```
Town (Node3D)
 ├─ Floor (MeshInstance3D, PlaneMesh 40x40)
 ├─ TownSafeZone (Area3D)  ← script SafeZone.gd
 │   └─ CollisionShape3D (BoxShape3D 40 x 10 x 40)
 ├─ WallNorth / WallWest / WallEast (StaticBody3D, layer 1)
 ├─ WallSouthL / WallSouthR (StaticBody3D)  ← deixe um vão de 8 m no meio = PORTÃO
 └─ GateTower x2
```
1. Crie `Node3D` **`Town`** na origem.
2. Adicione um **`Area3D`** chamado `TownSafeZone`, anexe `res://scripts/world/SafeZone.gd` e defina `Size` = (40, 10, 40) e `Zone Name` = "Cidade de Partida".
   - O `CollisionShape3D` é criado automaticamente se você não adicionar um. Se adicionar, use o mesmo tamanho do `Size`.
   - `contains_point()` usa o `Size`, e é isso que a IA consulta para nunca entrar na cidade.
3. Muralhas: `StaticBody3D` + `CollisionShape3D` (Box) + `MeshInstance3D`, todas na camada 1. A muralha sul é dividida em duas para formar o portão.

## Passo 5 — NPCs

```
NPCs (Node3D)
 ├─ NpcGeneral     (instância de NPCShop.tscn) shop_type = GENERAL     npc_id = npc_general
 ├─ NpcBlacksmith  (instância)                  shop_type = BLACKSMITH  npc_id = npc_blacksmith
 ├─ NpcArmor       (instância)                  shop_type = ARMOR       npc_id = npc_armor
 └─ NpcWeapon      (instância)                  shop_type = WEAPON      npc_id = npc_weapon
```
1. Crie `Node3D` **`NPCs`**.
2. Arraste `res://scenes/npcs/NPCShop.tscn` 4 vezes para dentro dele (*Instantiate Child Scene*).
3. Em cada instância, no Inspector:
   - `Npc Id`: **use exatamente** `npc_weapon` para o Mercador de Armas. A 1ª missão depende desse id.
   - `Npc Name`, `Shop Type`, `Greeting`.
   - `Custom Stock` (opcional): lista de ids do `ItemDatabase`. Vazio usa o estoque padrão do tipo.
   - Ferreiro: `Destroy Item On Fail` liga o modo hardcore (o item quebra a partir de +4).
4. Posições sugeridas: (-12,0,-12), (12,0,-12), (-12,0,6), (12,0,6). Gire cada um para o balcão (+Z) apontar para o centro.
5. Para usar um modelo próprio, adicione um filho chamado **`Visual`** com o modelo. Ele substitui o placeholder. Faça o mesmo com `CollisionShape3D` e `NameLabel`.

## Passo 6 — Zona de caça (Spawners)

```
Spawners (Node3D)
 ├─ WildDogs_A  (Node3D + EnemySpawner.gd)  pos (0,0,36)    dog_type WILD_DOG   max_alive 4  níveis 1–2
 ├─ WildDogs_B                               pos (-22,0,42)  WILD_DOG            4  1–3
 ├─ WildDogs_C                               pos (22,0,42)   WILD_DOG            4  2–3
 ├─ Alpha_A                                  pos (0,0,80)    ALPHA_WOLF          3  4–6
 ├─ Alpha_B                                  pos (-35,0,100) ALPHA_WOLF          3  5–8
 └─ Alpha_C                                  pos (35,0,120)  ALPHA_WOLF          3  7–10
```
1. Crie `Node3D` **`Spawners`**.
2. Para cada área: adicione um `Node3D`, anexe `res://scripts/enemies/EnemySpawner.gd` e configure `Enemy Scene` (`EnemyDog.tscn`, que já é o padrão), `Dog Type`, `Max Alive`, `Spawn Radius`, `Respawn Time`, `Min Level` e `Max Level`.
3. Mantenha todos os spawners **fora** da `TownSafeZone`. O spawner também descarta pontos dentro dela.

## Passo 7 — Ponto de nascimento, jogador e câmera

1. **`Marker3D`** chamado **`PlayerSpawn`** em (0, 0.2, 4), dentro da cidade. É também o ponto de renascimento.
2. (Opcional) Instancie `res://scenes/player/Player.tscn` com o nome **`Player`**. Se não existir, o script instancia o jogador no `PlayerSpawn`.
3. (Opcional) **`Node3D`** chamado **`OrbitCamera`** com `res://scripts/player/OrbitCamera.gd`. Ele cria `Pitch → SpringArm3D → Camera3D` sozinho. Ajuste `Distance`, `Height Offset` e `Touch Sensitivity`.

## Passo 8 — HUD

1. (Opcional) **`CanvasLayer`** chamado **`HUD`** com `res://scripts/ui/GameHUD.gd`.
2. O HUD cria os controles touch, as barras, o rastreador de missão e as janelas de Inventário/Loja.

## Passo 9 — Conexões (feitas pelo `MainWorld.gd`)

Não é preciso ligar sinais no editor. No `_ready()` o script:
```gdscript
cam.set_target(player)                               # câmera segue o jogador
hud.bind_player(player)                              # barras HP/MP + controles → Player
hud.controls.camera_drag.connect(cam.apply_drag)     # arraste no lado direito gira a câmera
QuestManager.start_current()                         # mostra a missão ativa
get_viewport().physics_object_picking = true         # permite tocar nos drops
```
Se preferir ligar no editor, desative `auto_build_missing` e faça as mesmas chamadas no seu script.

## Passo 10 — Árvore final de referência

```
MainWorld (Node3D) [MainWorld.gd]
├─ WorldEnvironment
├─ Sun (DirectionalLight3D)
├─ Ground (StaticBody3D)
├─ Town (Node3D)
│   ├─ Floor
│   ├─ TownSafeZone (Area3D) [SafeZone.gd]
│   └─ Walls / GateTowers (StaticBody3D)
├─ NPCs (Node3D)
│   └─ 4x NPCShop.tscn
├─ Spawners (Node3D)
│   └─ 6x Node3D [EnemySpawner.gd] → geram EnemyDog.tscn em runtime
├─ Decoration (Node3D)  (árvores)
├─ PlayerSpawn (Marker3D)
├─ Player (Player.tscn)
├─ OrbitCamera (Node3D) [OrbitCamera.gd]
└─ HUD (CanvasLayer) [GameHUD.gd]
    └─ Root (Control)
        ├─ MobileControls  (joystick, ATQ, 4 skills, Falar/Pegar, HP, MP)
        ├─ painel de status / missão / mensagens
        ├─ InventoryUI
        └─ ShopUI
```

---

## Trocando placeholders por modelos 3D

### Jogador (paper doll)
1. Importe um `.glb` rigado (com `Skeleton3D` e `AnimationPlayer`) em `assets/models/`.
2. Abra `Player.tscn` e arraste o `.glb` para dentro do nó **`Visual`**. O script encontra o `Skeleton3D` e o `AnimationPlayer` sozinho.
3. Nomeie as animações `idle`, `run`, `attack1`, `attack2`, `attack3`, `skill` e `death`.
4. Nomeie as malhas do corpo pelado `Base_Torso`, `Base_Legs`, `Base_Hands`, `Base_Feet` e `Base_Hair`. Elas somem quando o slot correspondente é equipado.
5. No Inspector do Player, ajuste `Weapon Bone Name` e `Shield Bone Name` para os ossos das mãos do seu rig (ex.: `hand.R`, `mixamorig_RightHand`).
6. Nos itens (`.tres` de `ItemData`):
   - **Arma/Escudo:** `Equip Scene` = cena da arma (não precisa de rig).
   - **Armadura/Elmo/Calça/Luva/Bota:** `Equip Scene` = `.glb` exportado com o **mesmo esqueleto** do personagem (ou `Equip Mesh` com uma malha skinned).

### Cães e NPCs
Adicione um filho **`Visual`** com o modelo na cena (`EnemyDog.tscn` / `NPCShop.tscn`). Nos cães, as animações `idle`, `walk`, `run`, `attack` e `death` são tocadas automaticamente.

---

## Exportando para Android

1. *Editor → Manage Export Templates → Download and Install*.
2. *Editor Settings → Export → Android*: caminho do Android SDK e do keystore de debug.
3. *Project → Export → Add… → Android*. Marque *Architectures → arm64-v8a* e, se usar plugins, *Use Gradle Build*.
4. Teste com *Remote Debug / One-Click Deploy* em um aparelho real. O multitoque só pode ser validado no celular.

Dicas de desempenho mobile:
- Mantenha o renderer `mobile`, poucas luzes com sombra (só o Sol) e MSAA 2x.
- Use LOD/`visibility_range_end` nas árvores e decoração.
- Nas barras de vida dos monstros, `UPDATE_WHEN_VISIBLE` já evita renderizar o `SubViewport` fora da tela.
