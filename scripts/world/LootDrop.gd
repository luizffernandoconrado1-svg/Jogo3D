## LootDrop.gd
## Drop no chão (Gold ou Item) com etiqueta flutuante.
## Formas de coletar (pensadas para mobile):
##   1. Andar por cima (auto-coleta ao encostar);
##   2. Tocar/clicar na etiqueta ou no objeto (physics picking);
##   3. Botão de Interação quando estiver perto (grupo "interactable").
class_name LootDrop
extends Area3D

enum Kind { GOLD, ITEM }

const DESPAWN_TIME := 60.0
const CLICK_PICKUP_RANGE := 6.0

var kind: Kind = Kind.GOLD
var gold_amount: int = 0
var item: ItemData = null
var _collected := false
var _visual: Node3D
var _time := 0.0


# ---------------------------------------------------------------------------
# Fábricas
# ---------------------------------------------------------------------------
static func spawn_gold(parent: Node, pos: Vector3, amount: int) -> LootDrop:
	var d := LootDrop.new()
	d.kind = Kind.GOLD
	d.gold_amount = amount
	return _place(parent, d, pos)


static func spawn_item(parent: Node, pos: Vector3, it: ItemData) -> LootDrop:
	var d := LootDrop.new()
	d.kind = Kind.ITEM
	d.item = it
	return _place(parent, d, pos)


static func _place(parent: Node, d: LootDrop, pos: Vector3) -> LootDrop:
	parent.add_child(d)
	# Espalha um pouco os drops ao redor do monstro.
	d.global_position = pos + Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0))
	return d


# ---------------------------------------------------------------------------
# Ciclo de vida
# ---------------------------------------------------------------------------
func _ready() -> void:
	add_to_group("interactable")
	collision_layer = Enums.LAYER_LOOT
	collision_mask = Enums.LAYER_PLAYER
	input_ray_pickable = true # necessário para tocar/clicar (viewport.physics_object_picking = true)

	var cs := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.7
	cs.shape = shape
	cs.position.y = 0.4
	add_child(cs)

	_build_visual()
	body_entered.connect(_on_body_entered)
	input_event.connect(_on_input_event)
	get_tree().create_timer(DESPAWN_TIME).timeout.connect(queue_free)


func _build_visual() -> void:
	_visual = Node3D.new()
	add_child(_visual)
	var mesh := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	var label_text := ""
	var label_color := Color.WHITE
	if kind == Kind.GOLD:
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.22
		cyl.bottom_radius = 0.22
		cyl.height = 0.06
		mesh.mesh = cyl
		mesh.rotation_degrees.x = 90.0
		mat.albedo_color = Color.GOLD
		mat.metallic = 0.8
		label_text = "%d Gold" % gold_amount
		label_color = Color.GOLD
	else:
		var box := BoxMesh.new()
		box.size = Vector3(0.35, 0.35, 0.35)
		mesh.mesh = box
		mat.albedo_color = item.placeholder_color
		label_text = item.get_display_name()
		label_color = Color(0.6, 0.85, 1.0) if item.is_equipment() else Color.WHITE
	mat.emission_enabled = true
	mat.emission = mat.albedo_color * 0.4
	mesh.material_override = mat
	mesh.position.y = 0.4
	_visual.add_child(mesh)

	var label := Label3D.new()
	label.text = label_text
	label.modulate = label_color
	label.font_size = 40
	label.outline_size = 10
	label.pixel_size = 0.005
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.position.y = 1.0
	add_child(label)


func _process(delta: float) -> void:
	_time += delta
	_visual.rotation.y += delta * 2.0
	_visual.position.y = sin(_time * 3.0) * 0.08


# ---------------------------------------------------------------------------
# Coleta
# ---------------------------------------------------------------------------
## Chamado pelo botão de Interação do jogador.
func interact(player: Player) -> void:
	collect(player)


func get_interact_label() -> String:
	return "Pegar"


func collect(player: Player) -> void:
	if _collected or player == null or player.is_dead:
		return
	if kind == Kind.GOLD:
		GameManager.add_gold(gold_amount)
		EventBus.message("+%d Gold" % gold_amount, Color.GOLD)
	else:
		if not InventoryManager.add_item(item):
			return # inventário cheio: o item continua no chão
		EventBus.item_picked_up.emit(item)
		EventBus.message("Você pegou: %s" % item.get_display_name(), Color(0.6, 0.85, 1.0))
	_collected = true
	queue_free()


func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		collect(body as Player)


func _on_input_event(_camera: Node, event: InputEvent, _pos: Vector3, _normal: Vector3, _shape: int) -> void:
	var pressed := (event is InputEventMouseButton and event.pressed) \
		or (event is InputEventScreenTouch and event.pressed)
	if not pressed:
		return
	var player := GameManager.player
	if player and player.global_position.distance_to(global_position) <= CLICK_PICKUP_RANGE:
		collect(player)
	elif player:
		EventBus.message("Chegue mais perto para pegar.", Color.ORANGE)
