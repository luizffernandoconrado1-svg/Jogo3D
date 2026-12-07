# Jogo3D — Protótipo de Action RPG 3D Mobile (Godot 4.7)

Action RPG em terceira pessoa no estilo dos MMORPGs clássicos, feito para celular (Android/iOS).
O protótipo já roda sem nenhum asset externo: todos os modelos são **placeholders** gerados por
código (caixas e cápsulas), e você pode trocar por modelos `.glb` depois.

**Já funciona:**
- Tela de criação: Nickname e uma das 4 classes (Guerreiro, Mago, Arqueiro, Curandeiro).
- Cidade segura com muralhas, portão e 4 NPCs: Vendedora Geral, Ferreiro (+1 até +9), Mercador de Armaduras e Mercador de Armas.
- Zona de caça com Cães Selvagens (Lv 1–3, passivos) e Lobos Alfa (Lv 4–10, agressivos).
- Joystick virtual, câmera orbital por arraste, combo de 3 golpes, 4 habilidades por classe, interação e poções rápidas.
- Inventário de 30 slots, 7 slots de equipamento com troca visual (paper doll), loot no chão, XP, level up, gold e missões em cadeia.

---

## 1. Como rodar

1. Abra o **Godot 4.7.2** → *Import* → selecione o `project.godot` desta pasta.
2. Pressione **F5**. A cena inicial é `scenes/ui/CharacterCreation.tscn`.
3. Para testar o mapa direto, abra `scenes/world/MainWorld.tscn` e pressione **F6** (um Guerreiro "Tester" é criado automaticamente).

**Controles no PC** (o mouse simula o toque por causa de `emulate_touch_from_mouse`):

| Ação | Touch | Teclado/Mouse |
|---|---|---|
| Mover | Joystick (metade esquerda da tela) | WASD / setas |
| Girar câmera | Arrastar na metade direita | Arrastar com o botão direito |
| Zoom | — | Roda do mouse |
| Ataque (segure para o combo) | Botão **ATQ** | Espaço / J |
| Habilidades 1–4 | Botões em arco | 1, 2, 3, 4 |
| Interagir/Pegar | Botão **Falar/Pegar** | E |
| Poção HP / MP | Botões **HP / MP** | Q / R |
| Inventário | Botão "Inventário" | I |

---

## 2. Estrutura de pastas

```
res://
├── project.godot                 # Autoloads, renderer Mobile, layers, orientação paisagem
├── autoloads/                    # Singletons (sempre carregados)
│   ├── EventBus.gd               # Sinais globais (monstro morto, NPC visitado, mensagens...)
│   ├── GameManager.gd            # Personagem: nick, classe, nível, XP, gold, atributos, zonas seguras
│   ├── ItemDatabase.gd           # Catálogo de itens (ItemData) + estoque das lojas + loot
│   ├── InventoryManager.gd       # Inventário (30 slots) + 7 slots de equipamento
│   └── QuestManager.gd           # Missões em cadeia e progresso
├── scripts/
│   ├── core/Enums.gd             # Classes, slots, tipos de arma/dano/loja, camadas de física
│   ├── items/ItemData.gd         # Resource base dos itens
│   ├── player/
│   │   ├── Player.gd             # Movimento, atributos, combo, skills, equipamento visual
│   │   └── OrbitCamera.gd        # Câmera 3ª pessoa (SpringArm3D)
│   ├── combat/
│   │   ├── SkillLibrary.gd       # 4 habilidades por classe (dados)
│   │   └── Projectile.gd         # Flechas / magias
│   ├── enemies/
│   │   ├── EnemyDog.gd           # IA dos cães (máquina de estados), dano, drop
│   │   └── EnemySpawner.gd       # Mantém N monstros por área e os faz renascer
│   ├── npcs/NPCShop.gd           # Compra, venda e refinamento
│   ├── world/
│   │   ├── MainWorld.gd          # Monta e conecta o mapa
│   │   ├── SafeZone.gd           # Área da cidade (monstros não entram)
│   │   └── LootDrop.gd           # Gold/itens no chão com etiqueta
│   ├── ui/
│   │   ├── CharacterCreation.gd  # Tela de criação
│   │   ├── GameHUD.gd            # HUD: barras, gold, missão, mensagens, janelas
│   │   ├── MobileControls.gd     # Gerencia o multitoque (joystick/botões/câmera)
│   │   ├── VirtualJoystick.gd
│   │   ├── TouchActionButton.gd  # Botão circular com recarga
│   │   ├── InventoryUI.gd
│   │   └── ShopUI.gd
│   └── fx/FloatingText.gd        # Números de dano / textos flutuantes
├── scenes/
│   ├── ui/CharacterCreation.tscn # Cena inicial
│   ├── world/MainWorld.tscn      # Mapa: cidade + zona de caça
│   ├── player/Player.tscn
│   ├── enemies/EnemyDog.tscn
│   └── npcs/NPCShop.tscn
├── resources/items/              # (opcional) .tres de ItemData criados no editor
├── assets/{models,textures,audio,fonts}/
└── docs/MONTAGEM_MAINWORLD.md    # Passo a passo no editor
```

---

## 3. Arquitetura dos Autoloads (Singletons)

Ordem em *Project Settings → Globals → Autoload* (já configurada no `project.godot`):

| # | Nome | Responsabilidade | Principais sinais/funções |
|---|---|---|---|
| 1 | `EventBus` | Barramento de eventos que **desacopla** os sistemas | `enemy_killed`, `npc_interacted`, `item_upgraded`, `item_bought`, `notify`, `player_died`, `safe_zone_changed`, `message()` |
| 2 | `GameManager` | Dados do personagem e regras globais | `create_character()`, `add_xp()`, `add_gold()`, `spend_gold()`, `compute_stats()`, `is_in_safe_zone()`; sinais `level_up`, `gold_changed`, `xp_changed`, `stats_changed` |
| 3 | `ItemDatabase` | Catálogo de templates `ItemData` | `get_item()`, `create_item()`, `get_shop_stock()`, `roll_loot()` |
| 4 | `InventoryManager` | Inventário e equipamentos | `add_item()`, `remove_at()`, `use_item()`, `equip_from_inventory()`, `unequip()`, `get_equipment_bonuses()`; sinais `inventory_changed`, `equipment_changed(slot)` |
| 5 | `QuestManager` | Missões em cadeia | `start_current()`, `get_active_quest()`, `get_progress_text()`; sinais `quest_started`, `quest_progress`, `quest_completed` |

**Fluxo de dados (exemplo: matar um cão)**

```
EnemyDog._die()
 ├─ GameManager.add_xp()        → level_up / xp_changed → HUD e Player recalculam
 ├─ EventBus.enemy_killed.emit  → QuestManager._advance("kill", "wild_dog") → HUD "Cães derrotados: 3/5"
 └─ LootDrop.spawn_gold/item    → jogador coleta → GameManager.add_gold / InventoryManager.add_item
```

**Cálculo de atributos:** `GameManager.compute_stats()` = base da classe + crescimento por nível + `InventoryManager.get_equipment_bonuses()`. O `Player` aplica os buffs de habilidades por cima. Sempre que um item é equipado ou refinado, `equipment_changed` faz o Player recalcular os atributos e trocar a malha do slot.

---

## 4. Sistemas em detalhe

### Classes (`GameManager.CLASS_DATA`)
| Classe | Foco | Ataque básico | Habilidades (`SkillLibrary.gd`) |
|---|---|---|---|
| Guerreiro | VIT/FOR, muito HP | Corpo a corpo (cone frontal, 3º golpe com knockback) | Golpe Giratório, Investida, Corpo de Aço, Golpe Sísmico |
| Mago | INT/MP | Projétil mágico (12 m) | Bola de Fogo, Explosão Arcana, Escudo de Mana, Chuva de Meteoros |
| Arqueiro | DES/velocidade | Flecha física (14 m) | Tiro Repetido, Flecha Perfurante, Passo Ágil, Chuva de Flechas |
| Curandeiro | INT/suporte | Projétil mágico (10 m) | Cura, Leque Cortante, Bênção, Relâmpago |

O personagem começa **sem equipamentos** (malha base com roupa íntima), **Nível 1, 0 XP e 50 Gold**.

### Itens (`ItemData.gd`)
- Os 7 slots: Arma, Armadura, Elmo, Calça, Luva, Bota, Escudo (`Enums.EquipSlot`).
- Restrição por classe (`allowed_classes`) e por nível (`required_level`).
- Refinamento +1..+9: cada nível soma ~12% do valor base. As chances são 95/90/80/70/60/50/40/30/20%. O custo cresce a cada nível.
- Tier 1 (Lv1) é vendido nas lojas. Tier 2 (Lv5) só aparece como drop.
- Para criar um item no editor: *FileSystem → botão direito → New Resource → ItemData*, preencha e salve em `res://resources/items/`. Ele é carregado automaticamente e substitui o item gerado que tiver o mesmo `id`.

### Paper doll (troca visual)
`Player._update_equipment_visual(slot)` escolhe, nesta ordem:
1. **Arma/Escudo** com `equip_scene`: instancia dentro de um `BoneAttachment3D` no osso `weapon_bone_name` / `shield_bone_name`.
2. **Armaduras** com `equip_scene` (.glb com o **mesmo rig**): copia as `MeshInstance3D` (com `Skin`) para dentro do `Skeleton3D` do jogador.
3. **Armaduras** com `equip_mesh`: cria uma `MeshInstance3D` com `skeleton` apontando para o esqueleto.
4. Sem arte: cria uma peça provisória colorida.

Quando há um modelo real, as malhas "peladas" chamadas `Base_Torso`, `Base_Hair`, `Base_Legs`, `Base_Hands` e `Base_Feet` são escondidas enquanto o slot correspondente está equipado.

### IA dos monstros (`EnemyDog.gd`)
```
IDLE ──timer──► PATROL ──vê jogador (agressivo) ou é atacado──► CHASE ──no alcance──► ATTACK
  ▲                                                               │                  │
  └──────── RETURN ◄── jogador na cidade / morto / longe do spawn ─┴──────────────────┘
qualquer estado ──HP 0──► DEAD (XP + gold + itens no chão, respawn pelo EnemySpawner)
```
O monstro nunca entra na `SafeZone`: se o próximo passo cair dentro da cidade, ele volta para o spawn. Ao voltar, recupera todo o HP.

### Missões (`QuestManager.QUESTS`)
1. Fale com o Mercador de Armas → 2. Compre um equipamento → 3. Elimine 5 Cães Selvagens → 4. Refine um item no Ferreiro → 5. Derrote 5 Lobos Alfa.
Para adicionar uma missão, basta incluir um dicionário na lista. Os tipos de objetivo são `talk`, `kill`, `buy` e `upgrade`.

---

## 5. Camadas de física

| Camada | Uso | Quem colide |
|---|---|---|
| 1 World | Chão, muralhas, árvores | — |
| 2 Player | Jogador | máscara: World + NPCs |
| 3 Enemies | Cães | máscara: World |
| 4 NPCs | Vendedores | — |
| 5 Loot | Drops (Area3D) | máscara: Player |

---

## 6. Montando a cena no editor

Veja **[docs/MONTAGEM_MAINWORLD.md](docs/MONTAGEM_MAINWORLD.md)**: o passo a passo para montar o `MainWorld.tscn` no Godot 4.7.2, trocar os placeholders por modelos e exportar para Android.

## 7. Próximos passos sugeridos
- `NavigationRegion3D` + `NavigationAgent3D` nos monstros, para desviar de obstáculos.
- Save/Load com `ConfigFile` ou JSON em `user://`.
- Modelos `.glb` com animações `idle`, `run`, `attack1-3`, `skill` e `death`. O código já chama esses nomes.
- Multiplayer com `MultiplayerSynchronizer`, pensando na versão MMO.
