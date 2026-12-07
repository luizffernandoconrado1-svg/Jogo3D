## TouchActionButton.gd
## Botão circular desenhado por código para ações de combate (Ataque, Skills, Interagir,
## Poções). Mostra o tempo de recarga como "pizza" escura. Os toques são repassados pelo
## MobileControls (multitoque); o botão só cuida do visual e do hit-test.
class_name TouchActionButton
extends Control

signal pressed_down
signal released

@export var label_text: String = "A"
@export var base_color: Color = Color(0.85, 0.2, 0.2)
@export var font_size: int = 22

## 0..1 — fração de recarga restante (1 = acabou de usar).
var cooldown_ratio: float = 0.0:
	set(v):
		if not is_equal_approx(v, cooldown_ratio):
			cooldown_ratio = v
			queue_redraw()
var cooldown_seconds: float = 0.0
var highlighted: bool = false:
	set(v):
		if v != highlighted:
			highlighted = v
			queue_redraw()
var is_held: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func get_radius() -> float:
	return minf(size.x, size.y) * 0.5


## Hit-test circular (coordenadas globais do canvas).
func hit_test(global_pos: Vector2) -> bool:
	if not is_visible_in_tree():
		return false
	var c := global_position + size * 0.5
	return global_pos.distance_to(c) <= get_radius() * 1.1


func press() -> void:
	is_held = true
	queue_redraw()
	pressed_down.emit()


func release() -> void:
	is_held = false
	queue_redraw()
	released.emit()


func _draw() -> void:
	var c := size * 0.5
	var r := get_radius()
	var col := base_color.lightened(0.25) if is_held else base_color
	col.a = 0.85
	draw_circle(c, r, col)
	if highlighted:
		draw_arc(c, r - 2.0, 0.0, TAU, 48, Color.GOLD, 5.0, true)
	else:
		draw_arc(c, r - 1.0, 0.0, TAU, 48, Color(1, 1, 1, 0.6), 2.0, true)
	# Sobreposição de recarga.
	if cooldown_ratio > 0.01:
		var pts := PackedVector2Array([c])
		var steps := 32
		var start := -PI * 0.5
		for i in steps + 1:
			var a: float = start + TAU * cooldown_ratio * (float(i) / steps)
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		draw_colored_polygon(pts, Color(0, 0, 0, 0.6))
	var font := get_theme_default_font()
	var text := label_text
	if cooldown_ratio > 0.0 and cooldown_seconds > 0.0:
		text = "%.0f" % ceil(cooldown_seconds)
	var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
	draw_string_outline(font, Vector2(c.x - ts.x * 0.5, c.y + font_size * 0.35), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color.BLACK)
	draw_string(font, Vector2(c.x - ts.x * 0.5, c.y + font_size * 0.35), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)
