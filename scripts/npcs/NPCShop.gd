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
## Pasta de sprites do NPC (formato Noru, ex.: res://assets/noru/personagens/priest).
@export_dir var sprite_folder: String = ""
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
	add_to_group("overlay_drawable")
	collision_layer = Enums.LAYER_NPCS
	collision_mask = 0
	_ensure_nodes()


## Nome (dourado) + "!" quando o NPC é o alvo da missão ativa. Desenhado no WorldOverlay.
func draw_overlay(ci: CanvasItem) -> void:
	if _name_label == null:
		return
	if _name_label.visible:
		_name_label.visible = false
	var anchor: Vector2 = _name_label.global_position + Vector2(_name_label.size.x * 0.5, 15.0)
	WorldOverlay.draw_label(ci, anchor, npc_name, 14, DarkUI.GOLD)
	var q: Dictionary = QuestManager.get_active_quest()
	if not q.is_empty() and String(q["type"]) == "talk" and String(q["target"]) == npc_id:
		var bob: float = sin(float(Time.get_ticks_msec()) * 0.006) * 3.0
		var p: Vector2 = anchor + Vector2(0, -22.0 + bob)
		DarkUI.draw_diamond(ci, p, 11.0, Color(0.1, 0.07, 0.03))
		DarkUI.draw_diamond(ci, p, 9.0, DarkUI.GOLD)
		WorldOverlay.draw_label(ci, p + Vector2(0, 5.0), "!", 15, Color(0.15, 0.08, 0.02))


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
	# Sprite real (pacote Noru) se `sprite_folder` estiver definido.
	if not _has_custom_art and sprite_folder != "":
		var data: Dictionary = SpriteSheetLoader.load_folder(sprite_folder)
		if not data.is_empty():
			var spr: DirectionalSprite = DirectionalSprite.new()
			spr.name = "AnimatedSprite2D"
			spr.setup(data)
			add_child(spr)
			var idle_list: Array[String] = ["idle"]
			spr.play_dir(idle_list, "south")
			_has_custom_art = true
	# Área de toque grande sobre o NPC: tocar com o dedo abre a loja.
	if get_node_or_null("TapArea") == null:
		var tap: Area2D = Area2D.new()
		tap.name = "TapArea"
		tap.collision_layer = Enums.LAYER_NPCS
		tap.collision_mask = 0
		tap.monitoring = false
		tap.input_pickable = true
		var tcs: CollisionShape2D = CollisionShape2D.new()
		var trect: RectangleShape2D = RectangleShape2D.new()
		trect.size = Vector2(110, 120)
		tcs.shape = trect
		tcs.position = Vector2(0, -52)
		tap.add_child(tcs)
		add_child(tap)
		tap.input_event.connect(_on_tap_input)
	# Lanterna quente sobre o balcão: destaca o NPC no escuro.
	if get_node_or_null("Lantern") == null:
		var lantern: TorchLight = TorchLight.new()
		lantern.name = "Lantern"
		lantern.kind = TorchLight.Kind.CANDLE
		lantern.light_scale = 2.4
		lantern.light_energy = 0.9
		lantern.position = Vector2(22, -26)
		add_child(lantern)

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
	var skin: Color = Color(0.8, 0.64, 0.52)
	var wood: Color = Color(0.3, 0.19, 0.09)
	var outline: Color = Color(0.03, 0.02, 0.02)
	draw_set_transform(Vector2(0, -2), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 40.0, Color(0, 0, 0, 0.4))            # sombra
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Barraca: postes e toldo listrado
	draw_rect(Rect2(-36, -96, 5, 74), wood)
	draw_rect(Rect2(31, -96, 5, 74), wood)
	var awning: PackedVector2Array = PackedVector2Array([Vector2(-44, -100), Vector2(44, -100),
		Vector2(50, -84), Vector2(-50, -84)])
	draw_colored_polygon(awning, c.darkened(0.45))
	for i: int in 5:
		var x0: float = -50.0 + float(i) * 20.0
		draw_colored_polygon(PackedVector2Array([Vector2(x0 + 4.0, -100), Vector2(x0 + 14.0, -100),
			Vector2(x0 + 18.0, -84), Vector2(x0 + 8.0, -84)]), c.darkened(0.2))
	draw_polyline(PackedVector2Array([awning[0], awning[1], awning[2], awning[3], awning[0]]), outline, 2.0)
	# Personagem (manto com capuz)
	draw_rect(Rect2(-12, -53, 24, 31), outline)
	draw_rect(Rect2(-11, -52, 22, 30), c.darkened(0.35))             # corpo
	draw_circle(Vector2(0, -60), 11.0, outline)
	draw_circle(Vector2(0, -60), 10.0, skin)                         # cabeça
	draw_colored_polygon(PackedVector2Array([Vector2(-12, -58), Vector2(-9, -71), Vector2(0, -75),
		Vector2(9, -71), Vector2(12, -58), Vector2(8, -66), Vector2(-8, -66)]), c.darkened(0.5))  # capuz
	draw_circle(Vector2(-3, -60), 1.4, Color.BLACK)
	draw_circle(Vector2(3, -60), 1.4, Color.BLACK)
	# Balcão
	draw_rect(Rect2(-31, -25, 62, 24), outline)
	draw_rect(Rect2(-30, -24, 60, 22), wood)
	draw_rect(Rect2(-30, -24, 60, 4), wood.lightened(0.15))
	for x: float in [-20.0, 0.0, 20.0]:
		draw_line(Vector2(x, -20), Vector2(x, -2), wood.darkened(0.4), 1.0)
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


## Toque/clique no NPC: abre a loja (se longe, o jogador caminha até ele).
func _on_tap_input(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	var pressed: bool = false
	var mb: InputEventMouseButton = event as InputEventMouseButton
	var st: InputEventScreenTouch = event as InputEventScreenTouch
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		pressed = true
	elif st != null and st.pressed:
		pressed = true
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	var player: Player = GameManager.player
	if player != null and is_instance_valid(player):
		player.walk_to_and_interact(self)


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
