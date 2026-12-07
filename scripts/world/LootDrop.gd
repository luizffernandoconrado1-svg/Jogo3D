## LootDrop.gd
## Drop 2D no chão (Gold ou Item) com etiqueta flutuante.
## Coleta: andar por cima, tocar/clicar no drop ou usar o botão "Pegar".
class_name LootDrop
extends Area2D

enum Kind { GOLD, ITEM }

const DESPAWN_TIME := 60.0
const CLICK_PICKUP_RANGE := 200.0

var kind: Kind = Kind.GOLD
var gold_amount: int = 0
var item: ItemData = null
var _collected: bool = false
var _time: float = 0.0
var _label: Label


static func spawn_gold(parent: Node, pos: Vector2, amount: int) -> LootDrop:
	var d: LootDrop = LootDrop.new()
	d.kind = Kind.GOLD
	d.gold_amount = amount
	return _place(parent, d, pos)


static func spawn_item(parent: Node, pos: Vector2, it: ItemData) -> LootDrop:
	var d: LootDrop = LootDrop.new()
	d.kind = Kind.ITEM
	d.item = it
	return _place(parent, d, pos)


static func _place(parent: Node, d: LootDrop, pos: Vector2) -> LootDrop:
	parent.add_child(d)
	d.global_position = pos + Vector2(randf_range(-28.0, 28.0), randf_range(-16.0, 16.0))
	return d


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("overlay_drawable")
	collision_layer = Enums.LAYER_LOOT
	collision_mask = Enums.LAYER_PLAYER
	input_pickable = true # tocar/clicar (viewport.physics_object_picking = true)

	var cs: CollisionShape2D = CollisionShape2D.new()
	var shape: CircleShape2D = CircleShape2D.new()
	shape.radius = 16.0
	cs.shape = shape
	add_child(cs)

	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.size = Vector2(180, 20)
	_label.position = Vector2(-90, -40)
	_label.add_theme_font_size_override("font_size", 13)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 4)
	if kind == Kind.GOLD:
		_label.text = "%d Gold" % gold_amount
		_label.add_theme_color_override("font_color", Color.GOLD)
	else:
		_label.text = item.get_display_name()
		var c: Color = Color(0.6, 0.85, 1.0) if item.is_equipment() else Color.WHITE
		_label.add_theme_color_override("font_color", c)
	add_child(_label)

	# Brilho no chão (dourado para Gold, cor da raridade para itens).
	var glow_color: Color = Color(1.0, 0.8, 0.35)
	if kind == Kind.ITEM:
		glow_color = DarkUI.rarity_color(item.rarity).lightened(0.3)
	var light: PointLight2D = LightFactory.make_light(glow_color, 0.7, 0.55)
	light.name = "Glow"
	light.position = Vector2(0, -6)
	add_child(light)

	body_entered.connect(_on_body_entered)
	input_event.connect(_on_input_event)
	get_tree().create_timer(DESPAWN_TIME).timeout.connect(queue_free)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


## Etiqueta e feixe de luz desenhados no WorldOverlay (não escurecem).
func draw_overlay(ci: CanvasItem) -> void:
	if _label.visible:
		_label.visible = false
	var gp: Vector2 = global_position
	var col: Color = _label.get_theme_color("font_color")
	if kind == Kind.ITEM and item.rarity > 0:
		var beam: Color = DarkUI.rarity_color(item.rarity)
		var pulse: float = 0.5 + 0.5 * sin(_time * 3.0)
		ci.draw_rect(Rect2(gp + Vector2(-3, -70), Vector2(6, 64)), Color(beam, 0.12 + 0.1 * pulse))
		ci.draw_rect(Rect2(gp + Vector2(-1, -70), Vector2(2, 64)), Color(beam.lightened(0.4), 0.3 + 0.2 * pulse))
	WorldOverlay.draw_label(ci, gp + Vector2(0, -28), _label.text, 12, col)


func _draw() -> void:
	var bob: float = sin(_time * 4.0) * 3.0
	draw_circle(Vector2(0, 6), 10.0, Color(0, 0, 0, 0.25)) # sombra
	if kind == Kind.GOLD:
		draw_circle(Vector2(0, -6 + bob), 9.0, Color.GOLD)
		draw_circle(Vector2(0, -6 + bob), 5.0, Color(1.0, 0.95, 0.5))
	else:
		var c: Color = item.placeholder_color
		draw_rect(Rect2(-9, -17 + bob, 18, 18), c)
		draw_rect(Rect2(-9, -17 + bob, 18, 18), Color.WHITE, false, 2.0)


## Botão de Interação do jogador.
func interact(player: Player) -> void:
	collect(player)


func get_interact_label() -> String:
	return "Pegar"


func collect(player: Player) -> void:
	if _collected or player == null or player.is_dead:
		return
	if kind == Kind.GOLD:
		GameManager.add_gold(gold_amount)
		EventBus.pickup_feed.emit("Gold", "Moedas", gold_amount, DarkUI.GOLD)
	else:
		if not InventoryManager.add_item(item):
			return # inventário cheio: o item continua no chão
		EventBus.item_picked_up.emit(item)
		EventBus.pickup_feed.emit(item.get_display_name(), Enums.slot_display_name(item.equip_slot)
			if item.is_equipment() else "Consumível", item.quantity, DarkUI.rarity_color(item.rarity).lightened(0.35))
	_collected = true
	queue_free()


func _on_body_entered(body: Node2D) -> void:
	var player: Player = body as Player
	if player != null:
		collect(player)


func _on_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	var pressed: bool = false
	var mb: InputEventMouseButton = event as InputEventMouseButton
	var st: InputEventScreenTouch = event as InputEventScreenTouch
	if mb != null and mb.pressed:
		pressed = true
	elif st != null and st.pressed:
		pressed = true
	if not pressed:
		return
	var player: Player = GameManager.player
	if player == null:
		return
	if player.global_position.distance_to(global_position) <= CLICK_PICKUP_RANGE:
		collect(player)
	else:
		EventBus.message("Chegue mais perto para pegar.", Color.ORANGE)
