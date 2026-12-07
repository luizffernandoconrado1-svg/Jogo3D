## NPCShop.gd
## NPC interativo de loja 2D. Um único script cobre os 4 NPCs da cidade via `shop_type`:
##   GENERAL    -> Vendedora Geral (poções HP/MP)
##   BLACKSMITH -> Ferreiro (refina +1..+9 com custo e chance de falha)
##   ARMOR      -> Mercador de Armaduras (armadura, elmo, calça, luva, bota, escudo)
##   WEAPON     -> Mercador de Armas (espada, cajado, arco, leque Lv1)
##
## Árvore (o que faltar é criado em código, sem mexer nas posições do editor):
## NPCShop (StaticBody2D)   <- este script, grupo "interactable"
##  ├─ CollisionShape2D
##  ├─ Sprite2D / AnimatedSprite2D [opcional: arte própria; desliga o desenho provisório]
##  └─ NameLabel (Label)
class_name NPCShop
extends StaticBody2D

@export var npc_id: String = "npc_general"
@export var npc_name: String = "Vendedora Geral":
	set(v):
		npc_name = v
		if _name_label != null:
			_name_label.text = "[ %s ]" % npc_name
@export var shop_type: Enums.ShopType = Enums.ShopType.GENERAL:
	set(v):
		shop_type = v
		queue_redraw()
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

var _name_label: Label
var _has_custom_art: bool = false


func _ready() -> void:
	add_to_group("interactable")
	collision_layer = Enums.LAYER_NPCS
	collision_mask = 0
	_ensure_nodes()


func _ensure_nodes() -> void:
	if get_node_or_null("CollisionShape2D") == null:
		var cs: CollisionShape2D = CollisionShape2D.new()
		cs.name = "CollisionShape2D"
		var rect: RectangleShape2D = RectangleShape2D.new()
		rect.size = Vector2(56, 22)
		cs.shape = rect
		cs.position = Vector2(0, -4)
		add_child(cs)
	_has_custom_art = get_node_or_null("Sprite2D") != null or get_node_or_null("AnimatedSprite2D") != null

	_name_label = get_node_or_null("NameLabel") as Label
	if _name_label == null:
		_name_label = Label.new()
		_name_label.name = "NameLabel"
		_name_label.size = Vector2(220, 20)
		_name_label.position = Vector2(-110, -92)
		_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_name_label.add_theme_font_size_override("font_size", 14)
		_name_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.4))
		_name_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_name_label.add_theme_constant_override("outline_size", 4)
		add_child(_name_label)
	_name_label.text = "[ %s ]" % npc_name


## Desenho provisório: NPC atrás de um balcão de madeira.
func _draw() -> void:
	if _has_custom_art:
		return
	var c: Color = TYPE_COLORS.get(shop_type, Color.WHITE)
	var skin: Color = Color(0.93, 0.76, 0.62)
	draw_circle(Vector2(0, -2), 26.0, Color(0, 0, 0, 0.2))           # sombra
	draw_rect(Rect2(-11, -52, 22, 30), c)                            # corpo
	draw_circle(Vector2(0, -60), 10.0, skin)                         # cabeça
	draw_rect(Rect2(-11, -71, 22, 6), c.darkened(0.3))               # chapéu/cabelo
	draw_rect(Rect2(-30, -24, 60, 22), Color(0.45, 0.3, 0.15))       # balcão
	draw_rect(Rect2(-30, -24, 60, 4), Color(0.6, 0.42, 0.22))
	# Ícone do tipo de loja no balcão.
	match shop_type:
		Enums.ShopType.GENERAL:
			draw_circle(Vector2(-12, -28), 5.0, Color(0.9, 0.15, 0.15))
			draw_circle(Vector2(0, -28), 5.0, Color(0.2, 0.35, 0.95))
		Enums.ShopType.BLACKSMITH:
			draw_rect(Rect2(-16, -32, 18, 8), Color(0.25, 0.25, 0.28))   # bigorna
			draw_line(Vector2(10, -24), Vector2(16, -38), Color(0.5, 0.35, 0.2), 3.0)
		Enums.ShopType.ARMOR:
			draw_rect(Rect2(-8, -36, 16, 12), Color(0.6, 0.6, 0.7))
		Enums.ShopType.WEAPON:
			draw_line(Vector2(-14, -24), Vector2(4, -42), Color(0.8, 0.8, 0.85), 3.0)


# ---------------------------------------------------------------------------
# Interação
# ---------------------------------------------------------------------------
## Chamado pelo Player (botão Interagir).
func interact(_player: Player) -> void:
	EventBus.npc_interacted.emit(npc_id)
	var hud: GameHUD = get_tree().get_first_node_in_group("hud") as GameHUD
	if hud != null:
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
	var template: ItemData = ItemDatabase.get_item(item_id)
	if template == null or not get_stock().has(item_id):
		return false
	var price: int = template.buy_price * amount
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
	var item: ItemData = InventoryManager.get_item(index)
	if item == null:
		return false
	var value: int = item.get_sell_price() * item.quantity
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
	var cost: int = item.get_upgrade_cost()
	if not GameManager.spend_gold(cost):
		return "error"
	var chance: float = item.get_upgrade_chance()
	var result: String = "fail"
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
