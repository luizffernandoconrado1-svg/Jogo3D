## FloatingText.gd
## Número/texto flutuante em 3D (dano, cura, "+XP"). Sobe e desaparece sozinho.
## Uso: FloatingText.spawn(get_tree().current_scene, posicao, "123", Color.WHITE)
class_name FloatingText
extends Label3D

@export var rise_height: float = 1.2
@export var lifetime: float = 0.9


static func spawn(parent: Node, world_pos: Vector3, text_value: String,
		color: Color = Color.WHITE, size: int = 48) -> FloatingText:
	var ft := FloatingText.new()
	ft.text = text_value
	ft.modulate = color
	ft.font_size = size
	ft.outline_size = 10
	ft.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	ft.no_depth_test = true
	ft.fixed_size = false
	ft.pixel_size = 0.006
	parent.add_child(ft)
	# Pequena dispersão horizontal para números não se sobreporem.
	ft.global_position = world_pos + Vector3(randf_range(-0.3, 0.3), 0.0, randf_range(-0.3, 0.3))
	ft._animate()
	return ft


func _animate() -> void:
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "position:y", position.y + rise_height, lifetime) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 0.0, lifetime).set_delay(lifetime * 0.4)
	tw.chain().tween_callback(queue_free)
