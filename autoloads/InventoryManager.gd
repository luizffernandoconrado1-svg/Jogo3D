## InventoryManager.gd (Autoload)
## Inventário (grade de slots) + os 7 slots de equipamento.
## Toda mudança emite sinais para o HUD/Player atualizarem (UI e camadas visuais 2D).
extends Node

signal inventory_changed
## Emitido quando um slot de equipamento muda (equipar, desequipar ou refinar).
signal equipment_changed(slot: int)

const INVENTORY_SIZE := 30
## Capacidade da mochila (barra de peso do inventário).
const MAX_WEIGHT := 120.0

## Cada posição: ItemData (instância) ou null.
var items: Array[ItemData] = []
## slot (Enums.EquipSlot) -> ItemData equipado (ou ausente).
var equipment: Dictionary = {}


func _ready() -> void:
	reset()


func reset() -> void:
	items.clear()
	items.resize(INVENTORY_SIZE)
	equipment.clear()
	inventory_changed.emit()
	for slot in Enums.EQUIP_SLOTS:
		equipment_changed.emit(slot)


# ---------------------------------------------------------------------------
# Inventário
# ---------------------------------------------------------------------------
func get_item(index: int) -> ItemData:
	if index < 0 or index >= items.size():
		return null
	return items[index]


func find_first_empty() -> int:
	for i in items.size():
		if items[i] == null:
			return i
	return -1


## Adiciona uma instância. Tenta empilhar primeiro. Retorna false se o inventário encheu.
func add_item(item: ItemData) -> bool:
	if item == null:
		return false
	if item.stackable:
		for existing: ItemData in items:
			if existing != null and existing.can_stack_with(item):
				var space: int = existing.max_stack - existing.quantity
				var moved: int = mini(space, item.quantity)
				existing.quantity += moved
				item.quantity -= moved
				if item.quantity <= 0:
					inventory_changed.emit()
					return true
	var idx := find_first_empty()
	if idx == -1:
		EventBus.message("Inventário cheio!", Color.TOMATO)
		inventory_changed.emit()
		return false
	items[idx] = item
	inventory_changed.emit()
	return true


func add_item_by_id(id: String, amount: int = 1) -> bool:
	var item := ItemDatabase.create_item(id, amount)
	return add_item(item)


## Remove `amount` unidades do slot. Retorna a instância removida (ou null).
func remove_at(index: int, amount: int = -1) -> ItemData:
	var item := get_item(index)
	if item == null:
		return null
	if amount < 0 or amount >= item.quantity or not item.stackable:
		items[index] = null
		inventory_changed.emit()
		return item
	item.quantity -= amount
	inventory_changed.emit()
	return item.create_instance(amount)


func count_item(id: String) -> int:
	var total := 0
	for it in items:
		if it != null and it.id == id:
			total += it.quantity
	return total


func index_of(item: ItemData) -> int:
	return items.find(item)


## Usa um consumível do inventário (poções).
func use_item(index: int) -> bool:
	var item := get_item(index)
	if item == null:
		return false
	if item.is_equipment():
		return equip_from_inventory(index)
	if not item.is_consumable():
		return false
	var player: Player = GameManager.player
	if player == null or player.is_dead:
		return false
	player.heal(item.heal_hp, item.heal_mp)
	remove_at(index, 1)
	return true


## Usa a primeira poção que encontrar com este id (atalho de HUD).
func use_first(id: String) -> bool:
	for i in items.size():
		if items[i] != null and items[i].id == id:
			return use_item(i)
	EventBus.message("Você não tem esse item.", Color.TOMATO)
	return false


# ---------------------------------------------------------------------------
# Equipamentos
# ---------------------------------------------------------------------------
func get_equipped(slot: int) -> ItemData:
	return equipment.get(slot) as ItemData


func equip_from_inventory(index: int) -> bool:
	var item := get_item(index)
	if item == null or not item.is_equipment():
		return false
	if not item.can_be_equipped_by(GameManager.char_class, GameManager.level):
		if GameManager.level < item.required_level:
			EventBus.message("Requer nível %d." % item.required_level, Color.TOMATO)
		else:
			EventBus.message("Sua classe não pode usar este item.", Color.TOMATO)
		return false
	var slot := item.equip_slot as int
	var previous := get_equipped(slot)
	# Troca direta: o item antigo volta para o mesmo slot do inventário.
	items[index] = previous
	equipment[slot] = item
	inventory_changed.emit()
	equipment_changed.emit(slot)
	EventBus.message("Equipado: %s" % item.get_display_name(), Color.PALE_GREEN)
	return true


func unequip(slot: int) -> bool:
	var item := get_equipped(slot)
	if item == null:
		return false
	var idx := find_first_empty()
	if idx == -1:
		EventBus.message("Inventário cheio!", Color.TOMATO)
		return false
	equipment.erase(slot)
	items[idx] = item
	inventory_changed.emit()
	equipment_changed.emit(slot)
	return true


## Remove um item do jogo (ex.: quebrou no ferreiro). Procura no inventário e nos equipamentos.
func destroy_item(item: ItemData) -> void:
	var idx := index_of(item)
	if idx != -1:
		items[idx] = null
		inventory_changed.emit()
		return
	for slot in equipment.keys():
		if equipment[slot] == item:
			equipment.erase(slot)
			equipment_changed.emit(slot)
			return


## Avisa que um item mudou (refino) para recalcular status/visual.
func notify_item_changed(item: ItemData) -> void:
	for slot in equipment.keys():
		if equipment[slot] == item:
			equipment_changed.emit(slot)
	inventory_changed.emit()


## Soma dos atributos de todos os itens equipados.
func get_equipment_bonuses() -> Dictionary:
	var total: Dictionary = {
		"attack": 0, "magic_attack": 0, "defense": 0, "max_hp": 0, "max_mp": 0,
		"attack_speed": 0.0, "move_speed": 0.0,
	}
	for slot in equipment.keys():
		var item: ItemData = equipment[slot]
		if item == null:
			continue
		var b: Dictionary = item.get_stat_bonuses()
		for key: String in total.keys():
			total[key] = total[key] + b[key]
	return total


## Peso total carregado (inventário + equipados), para a barra de capacidade.
func get_total_weight() -> float:
	var total: float = 0.0
	for it: ItemData in items:
		if it != null:
			total += it.weight * float(it.quantity)
	for slot: int in equipment.keys():
		var eq: ItemData = equipment[slot]
		if eq != null:
			total += eq.weight
	return total
