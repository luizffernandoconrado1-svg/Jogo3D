## QuestManager.gd (Autoload)
## Gerenciador simples de missões em cadeia (uma ativa por vez).
## Escuta o EventBus (monstro morto, NPC visitado, item refinado...) e atualiza o progresso.
extends Node

signal quest_started(quest: Dictionary)
signal quest_progress(quest: Dictionary, current: int, required: int)
signal quest_completed(quest: Dictionary)
signal all_quests_completed

## Tipos de objetivo suportados: "talk", "kill", "upgrade", "buy".
## Para adicionar missões basta acrescentar dicionários nesta lista (são feitas em ordem).
const QUESTS := [
	{
		"id": "q_first_steps", "title": "Primeiros Passos",
		"description": "Fale com o Mercador de Armas na cidade.",
		"type": "talk", "target": "npc_weapon", "amount": 1,
		"progress_label": "Mercador de Armas visitado",
		"reward_xp": 50, "reward_gold": 30, "reward_items": [],
	},
	{
		"id": "q_armed", "title": "Armado e Perigoso",
		"description": "Compre qualquer equipamento em um mercador.",
		"type": "buy", "target": "", "amount": 1,
		"progress_label": "Equipamentos comprados",
		"reward_xp": 40, "reward_gold": 20, "reward_items": ["potion_hp_s:3"],
	},
	{
		"id": "q_wild_dogs", "title": "Ameaça nos Portões",
		"description": "Elimine 5 Cães Selvagens fora dos portões da cidade.",
		"type": "kill", "target": "wild_dog", "amount": 5,
		"progress_label": "Cães derrotados",
		"reward_xp": 200, "reward_gold": 100, "reward_items": ["potion_hp_s:5"],
	},
	{
		"id": "q_blacksmith", "title": "Aço Mais Forte",
		"description": "Tente refinar um equipamento com o Ferreiro.",
		"type": "upgrade", "target": "", "amount": 1,
		"progress_label": "Refinamentos tentados",
		"reward_xp": 100, "reward_gold": 150, "reward_items": [],
	},
	{
		"id": "q_alpha", "title": "O Líder da Matilha",
		"description": "Derrote 5 Lobos Alfa nas terras distantes.",
		"type": "kill", "target": "alpha_wolf", "amount": 5,
		"progress_label": "Lobos Alfa derrotados",
		"reward_xp": 800, "reward_gold": 400, "reward_items": ["potion_hp_m:5", "potion_mp_m:5"],
	},
]

var current_index: int = 0
var current_progress: int = 0


func _ready() -> void:
	EventBus.enemy_killed.connect(_on_enemy_killed)
	EventBus.npc_interacted.connect(_on_npc_interacted)
	EventBus.item_upgraded.connect(_on_item_upgraded)
	EventBus.item_bought.connect(_on_item_bought)


func reset() -> void:
	current_index = 0
	current_progress = 0


## Chamado pelo MainWorld quando o mundo carrega.
func start_current() -> void:
	var q: Dictionary = get_active_quest()
	if not q.is_empty():
		quest_started.emit(q)
		EventBus.message("Nova missão: %s" % String(q["title"]), Color.GOLD)


func get_active_quest() -> Dictionary:
	if current_index >= QUESTS.size():
		return {}
	var q: Dictionary = QUESTS[current_index]
	return q


## Texto do contador para a HUD, ex.: "Cães derrotados: 2/5".
func get_progress_text() -> String:
	var q: Dictionary = get_active_quest()
	if q.is_empty():
		return "Todas as missões concluídas!"
	return "%s: %d/%d" % [String(q["progress_label"]), current_progress, int(q["amount"])]


# ---------------------------------------------------------------------------
# Progresso
# ---------------------------------------------------------------------------
func _advance(objective: String, target: String, amount: int = 1) -> void:
	var q: Dictionary = get_active_quest()
	if q.is_empty() or String(q["type"]) != objective:
		return
	var quest_target: String = q["target"]
	if quest_target != "" and quest_target != target:
		return
	var required: int = int(q["amount"])
	current_progress = mini(current_progress + amount, required)
	quest_progress.emit(q, current_progress, required)
	if current_progress >= required:
		_complete(q)


func _complete(q: Dictionary) -> void:
	var reward_gold: int = int(q["reward_gold"])
	GameManager.add_gold(reward_gold)
	GameManager.add_xp(int(q["reward_xp"]))
	var rewards: Array = q["reward_items"]
	for entry: Variant in rewards:
		var parts: PackedStringArray = String(entry).split(":")
		var amount: int = int(parts[1]) if parts.size() > 1 else 1
		InventoryManager.add_item_by_id(parts[0], amount)
	EventBus.message("Missão concluída: %s! (+%d Gold)" % [String(q["title"]), reward_gold], Color.GOLD)
	quest_completed.emit(q)
	current_index += 1
	current_progress = 0
	if current_index >= QUESTS.size():
		all_quests_completed.emit()
	else:
		# Pequeno atraso para o jogador ler a mensagem de conclusão.
		get_tree().create_timer(1.5).timeout.connect(start_current)


func _on_enemy_killed(enemy_type_id: String, _lv: int, _pos: Vector2) -> void:
	_advance("kill", enemy_type_id)


func _on_npc_interacted(npc_id: String) -> void:
	_advance("talk", npc_id)


func _on_item_upgraded(_item: ItemData, _success: bool) -> void:
	_advance("upgrade", "")


func _on_item_bought(item_id: String) -> void:
	var item: ItemData = ItemDatabase.get_item(item_id)
	if item != null and item.is_equipment():
		_advance("buy", "")
