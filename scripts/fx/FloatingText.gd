## FloatingText.gd
## Texto flutuante 2D (dano, cura, "LEVEL UP"). Sobe e some sozinho.
## Uso: FloatingText.spawn(parent, posicao_global, "123", Color.WHITE)
class_name FloatingText
extends Label

const RISE := 42.0
const LIFETIME := 0.9


static func spawn(parent: Node, world_pos: Vector2, text_value: String,
		color: Color = Color.WHITE, font_px: int = 18) -> FloatingText:
	var ft: FloatingText = FloatingText.new()
	ft.text = text_value
	ft.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ft.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ft.add_theme_font_size_override("font_size", font_px)
	ft.add_theme_color_override("font_color", color)
	ft.add_theme_color_override("font_outline_color", Color.BLACK)
	ft.add_theme_constant_override("outline_size", 5)
	ft.z_index = 100
	ft.size = Vector2(160, 28)
	# Sem escurecer com a iluminação: usa o WorldOverlay se existir na cena.
	var overlay: CanvasLayer = WorldOverlay.find(parent.get_tree())
	if overlay != null:
		overlay.add_child(ft)
	else:
		parent.add_child(ft)
	ft.global_position = world_pos - Vector2(80.0 + randf_range(-8.0, 8.0), 14.0)
	ft._animate()
	return ft


func _animate() -> void:
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(self, "position:y", position.y - RISE, LIFETIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 0.0, LIFETIME).set_delay(LIFETIME * 0.4)
	tw.chain().tween_callback(queue_free)
