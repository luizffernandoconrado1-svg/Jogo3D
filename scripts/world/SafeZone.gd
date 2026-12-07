## SafeZone.gd
## Área segura (cidade). Monstros nunca entram e param de perseguir quem está dentro.
## Usa uma caixa (size) centrada no nó. Também avisa o jogador ao entrar/sair.
class_name SafeZone
extends Area3D

@export var size: Vector3 = Vector3(40, 10, 40)
@export var zone_name: String = "Cidade"


func _ready() -> void:
	collision_layer = 0
	collision_mask = Enums.LAYER_PLAYER
	monitorable = false
	if get_node_or_null("CollisionShape3D") == null:
		var cs := CollisionShape3D.new()
		cs.name = "CollisionShape3D"
		var box := BoxShape3D.new()
		box.size = size
		cs.shape = box
		add_child(cs)
	GameManager.register_safe_zone(self)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _exit_tree() -> void:
	GameManager.unregister_safe_zone(self)


## Teste matemático (não depende da física), usado pela IA dos monstros.
func contains_point(p: Vector3) -> bool:
	var local := to_local(p)
	return absf(local.x) <= size.x * 0.5 and absf(local.z) <= size.z * 0.5 \
		and absf(local.y) <= size.y * 0.5


func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		(body as Player).set_in_safe_zone(true)
		EventBus.message("Você entrou em: %s (Zona Segura)" % zone_name, Color.LIGHT_GREEN)


func _on_body_exited(body: Node3D) -> void:
	if body is Player:
		(body as Player).set_in_safe_zone(false)
		EventBus.message("Você saiu da zona segura. Cuidado!", Color.ORANGE)
