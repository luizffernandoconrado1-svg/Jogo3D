## SafeZone.gd
## Área segura retangular (cidade). Monstros nunca entram e param de perseguir
## quem está dentro. O retângulo é centrado no nó (`size` em pixels).
class_name SafeZone
extends Area2D

@export var size: Vector2 = Vector2(1280, 1280)
@export var zone_name: String = "Cidade"


func _ready() -> void:
	collision_layer = 0
	collision_mask = Enums.LAYER_PLAYER
	monitorable = false
	if get_node_or_null("CollisionShape2D") == null:
		var cs: CollisionShape2D = CollisionShape2D.new()
		cs.name = "CollisionShape2D"
		var rect: RectangleShape2D = RectangleShape2D.new()
		rect.size = size
		cs.shape = rect
		add_child(cs)
	GameManager.register_safe_zone(self)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _exit_tree() -> void:
	GameManager.unregister_safe_zone(self)


## Teste matemático (não depende da física), usado pela IA dos monstros.
func contains_point(p: Vector2) -> bool:
	var local: Vector2 = to_local(p)
	return absf(local.x) <= size.x * 0.5 and absf(local.y) <= size.y * 0.5


func _on_body_entered(body: Node2D) -> void:
	var player: Player = body as Player
	if player != null:
		player.set_in_safe_zone(true)
		EventBus.message("Você entrou em: %s (Zona Segura)" % zone_name, Color.LIGHT_GREEN)


func _on_body_exited(body: Node2D) -> void:
	var player: Player = body as Player
	if player != null:
		player.set_in_safe_zone(false)
		EventBus.message("Você saiu da zona segura. Cuidado!", Color.ORANGE)
