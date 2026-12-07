## NPCShop.gd
## NPC interativo de loja. Um único script cobre os 4 NPCs da cidade via `shop_type`:
##   GENERAL    -> Vendedora Geral (poções HP/MP)
##   BLACKSMITH -> Ferreiro (refina +1..+9 com custo e chance de falha)
##   ARMOR      -> Mercador de Armaduras (armadura, elmo, calça, luva, bota, escudo)
##   WEAPON     -> Mercador de Armas (espada, cajado, arco, leque Lv1)
##
## Árvore (criada automaticamente se faltar):
## NPCShop (StaticBody3D)   <- este script, grupo "interactable"
##  ├─ CollisionShape3D
##  ├─ Visual (Node3D)      <- coloque aqui o modelo do NPC
##  └─ NameLabel (Label3D)
class_name NPCShop
extends StaticBody3D

@export var npc_id: String = "npc_general"
@export var npc_name: String = "Vendedora Geral"
@export var shop_type: Enums.ShopType = Enums.ShopType.GENERAL
@export_multiline var greeting: String = "Olá, aventureiro! Dê uma olhada nos meus produtos."
## Ids de ItemDatabase. Vazio = estoque padrão do tipo de loja.
@export var custom_stock: Array[String] = []
@export var can_buy_from_player: bool = true
@export_group("Ferreiro")
## Estilo hardcore: o item é DESTRUÍDO quando o refino falha a partir de +4.
@export var destroy_item_on_fail: bool = false
@export var destroy_from_level: int = 4

const TYPE_COLORS := {
	Enums.ShopType.GENERAL: Color(0.9, 0.5, 0.7),
	Enums.ShopType.BLACKSMITH: Color(0.35, 0.35, 0.4),
	Enums.ShopType.ARMOR: Color(0.3, 0.5, 0.8),
	Enums.ShopType.WEAPON: Color(0.8, 0.4, 0.2),
}


func _ready() -> void:
	add_to_group("interactable")
	collision_layer = Enums.LAYER_NPCS
	collision_mask = 0
	_ensure_nodes()


func _ensure_nodes() -> void:
	if get_node_or_null("CollisionShape3D") == null:
		var cs := CollisionShape3D.new()
		cs.name = "CollisionShape3D"
		var cap := CapsuleShape3D.new()
		cap.radius = 0.45
		cap.height = 1.9
		cs.shape = cap
		cs.position.y = 0.95
		add_child(cs)
	if get_node_or_null("Visual") == null:
		var visual := Node3D.new()
		visual.name = "Visual"
		add_child(visual)
		var body := MeshInstance3D.new()
		var cap_mesh := CapsuleMesh.new()
		cap_mesh.radius = 0.4
		cap_mesh.height = 1.8
		body.mesh = cap_mesh
		body.position.y = 0.9
		var mat := StandardMaterial3D.new()
		mat.albedo_color = TYPE_COLORS.get(shop_type, Color.WHITE)
		body.material_override = mat
		visual.add_child(body)
		# Balcão na frente do NPC (+Z) para parecer uma "barraca".
		var counter := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(2.0, 1.0, 0.6)
		counter.mesh = box
		counter.position = Vector3(0, 0.5, 1.0)
		var wood := StandardMaterial3D.new()
		wood.albedo_color = Color(0.45, 0.3, 0.15)
		counter.material_override = wood
		visual.add_child(counter)
	if get_node_or_null("NameLabel") == null:
		var label := Label3D.new()
		label.name = "NameLabel"
		label.text = "[ %s ]" % npc_name
		label.modulate = Color(1.0, 0.9, 0.4)
		label.position.y = 2.3
		label.font_size = 40
		label.outline_size = 10
		label.pixel_size = 0.006
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		add_child(label)


# ---------------------------------------------------------------------------
# Interação
# ---------------------------------------------------------------------------
## Chamado pelo Player (botão Interagir).
func interact(_player: Player) -> void:
	EventBus.npc_interacted.emit(npc_id)
	var hud := get_tree().get_first_node_in_group("hud") as GameHUD
	if hud:
		hud.open_shop(self)


func get_interact_label() -> String:
	return "Falar"


func get_stock() -> Array[String]:
	if not custom_stock.is_empty():
		return custom_stock
	return ItemDatabase.get_shop_stock(shop_type)


# ---------------------------------------------------------------------------
# Compra / venda
# ---------------------------------------------------------------------------
func buy_item(item_id: String, amount: int = 1) -> bool:
	var template := ItemDatabase.get_item(item_id)
	if template == null or not get_stock().has(item_id):
		return false
	var price := template.buy_price * amount
	if not GameManager.spend_gold(price):
		return false
	if not InventoryManager.add_item(ItemDatabase.create_item(item_id, amount)):
		GameManager.add_gold(price) # inventário cheio: devolve o dinheiro
		return false
	EventBus.message("Comprou: %s (-%d Gold)" % [template.display_name, price], Color.PALE_GREEN)
	EventBus.item_bought.emit(item_id)
	return true


## Vende a pilha inteira do slot `index` do inventário.
func sell_item(index: int) -> bool:
	if not can_buy_from_player:
		return false
	var item := InventoryManager.get_item(index)
	if item == null:
		return false
	var value := item.get_sell_price() * item.quantity
	InventoryManager.remove_at(index)
	GameManager.add_gold(value)
	EventBus.message("Vendeu: %s (+%d Gold)" % [item.get_display_name(), value], Color.GOLD)
	return true


# ---------------------------------------------------------------------------
# Ferreiro: refinamento +1 .. +9
# ---------------------------------------------------------------------------
## Retorna "success", "fail", "destroyed" ou "error".
func upgrade_item(item: ItemData) -> String:
	if shop_type != Enums.ShopType.BLACKSMITH or item == null or not item.can_upgrade():
		return "error"
	var cost := item.get_upgrade_cost()
	if not GameManager.spend_gold(cost):
		return "error"
	var chance := item.get_upgrade_chance()
	var result := "fail"
	if randf() < chance:
		item.upgrade_level += 1
		result = "success"
		EventBus.message("SUCESSO! %s" % item.get_display_name(), Color.GOLD)
	elif destroy_item_on_fail and item.upgrade_level >= destroy_from_level:
		result = "destroyed"
		InventoryManager.destroy_item(item)
		EventBus.message("O item quebrou durante o refino...", Color.TOMATO)
	else:
		EventBus.message("O refino falhou. O item foi mantido.", Color.ORANGE)
	EventBus.item_upgraded.emit(item, result == "success")
	InventoryManager.notify_item_changed(item)
	return result
