## TouchActionButton.gd
## Botão touch desenhado por código no estilo dark fantasy (moldura de bronze).
##  - shape ROUND : ataque, interação, poções
##  - shape SQUARE: slots da barra de habilidades e botões de atalho (mochila, elmo...)
## Mostra ícone (IconPainter), tecla/número, recarga ("pizza" escura) e destaque dourado.
## Os toques são repassados pelo MobileControls (multitoque); aqui é só visual + hit-test.
class_name TouchActionButton
extends Control

signal pressed_down
signal released

enum Shape { ROUND, SQUARE }

@export var shape: Shape = Shape.ROUND
@export var label_text: String = ""
## Ícone desenhado (ver IconPainter.draw_icon). Vazio = só o texto.
@export var icon_kind: String = ""
@export var icon_color: Color = Color(0.85, 0.85, 0.9)
## Texto pequeno no canto (ex.: "1", "2" na barra de habilidades).
@export var key_hint: String = ""
@export var base_color: Color = Color(0.12, 0.09, 0.08)
@export var font_size: int = 16

## 0..1 — fração de recarga restante.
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
## Botões de atalho usam isto para ficar "acesos" com a janela aberta.
var toggled_on: bool = false:
	set(v):
		if v != toggled_on:
			toggled_on = v
			queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func get_radius() -> float:
	return minf(size.x, size.y) * 0.5


## Hit-test (coordenadas globais do canvas).
func hit_test(global_pos: Vector2) -> bool:
	if not is_visible_in_tree():
		return false
	if shape == Shape.SQUARE:
		return get_global_rect().grow(4.0).has_point(global_pos)
	var c: Vector2 = global_position + size * 0.5
	return global_pos.distance_to(c) <= get_radius() * 1.1


func press() -> void:
	is_held = true
	queue_redraw()
	pressed_down.emit()


func release() -> void:
	is_held = false
	queue_redraw()
	released.emit()


func set_icon(kind: String, color: Color) -> void:
	icon_kind = kind
	icon_color = color
	queue_redraw()


func _draw() -> void:
	var c: Vector2 = size * 0.5
	var r: float = get_radius()
	var fill: Color = base_color.lightened(0.15) if is_held else base_color
	var ring: Color = DarkUI.GOLD if (highlighted or toggled_on or is_held) else DarkUI.BRONZE

	if shape == Shape.ROUND:
		draw_circle(c, r, Color(0, 0, 0, 0.55))
		draw_circle(c, r - 3.0, fill)
		draw_arc(c, r - 2.0, 0.0, TAU, 48, DarkUI.BRONZE_DARK, 4.0, true)
		draw_arc(c, r - 5.0, 0.0, TAU, 48, ring, 2.0, true)
		for k: int in 4:
			DarkUI.draw_diamond(self, c + Vector2.from_angle(TAU * float(k) / 4.0 - PI * 0.5) * (r - 2.0), 4.0, ring)
	else:
		var rect: Rect2 = Rect2(Vector2.ZERO, size)
		draw_rect(rect, Color(0, 0, 0, 0.6))
		draw_rect(rect.grow(-3.0), fill)
		draw_rect(rect.grow(-1.0), DarkUI.BRONZE_DARK, false, 3.0)
		draw_rect(rect.grow(-4.0), ring, false, 2.0 if (toggled_on or is_held or highlighted) else 1.0)
		DarkUI.draw_diamond(self, Vector2(c.x, 1.0), 4.0, ring)

	# Ícone
	var icon_rect: Rect2 = Rect2(c - Vector2(r, r) * 0.62, Vector2(r, r) * 1.24)
	if icon_kind != "":
		IconPainter.draw_icon(self, icon_kind, icon_rect, icon_color)

	# Recarga: "pizza" no botão redondo, cortina vertical no quadrado.
	if cooldown_ratio > 0.01:
		if shape == Shape.SQUARE:
			var inner: Rect2 = Rect2(Vector2.ZERO, size).grow(-4.0)
			draw_rect(Rect2(inner.position, Vector2(inner.size.x, inner.size.y * cooldown_ratio)), Color(0, 0, 0, 0.65))
		else:
			var pts: PackedVector2Array = PackedVector2Array([c])
			var steps: int = 32
			var start: float = -PI * 0.5
			for i: int in steps + 1:
				var a: float = start + TAU * cooldown_ratio * (float(i) / float(steps))
				pts.append(c + Vector2(cos(a), sin(a)) * (r - 4.0))
			draw_colored_polygon(pts, Color(0, 0, 0, 0.65))

	# Texto principal (ou segundos de recarga)
	var text: String = label_text
	if cooldown_ratio > 0.01 and cooldown_seconds > 0.0:
		text = "%d" % ceili(cooldown_seconds)
	if text != "":
		var ty: float = c.y if icon_kind == "" or cooldown_ratio > 0.01 else size.y - font_size * 0.6
		DarkUI.draw_text_centered(self, Vector2(c.x, ty), text, font_size, Color.WHITE)

	# Número/tecla no rodapé (barra de habilidades)
	if key_hint != "":
		var badge: Vector2 = Vector2(c.x, size.y - 2.0)
		draw_rect(Rect2(badge - Vector2(10, 10), Vector2(20, 16)), Color(0.05, 0.04, 0.04))
		draw_rect(Rect2(badge - Vector2(10, 10), Vector2(20, 16)), DarkUI.BRONZE, false, 1.0)
		DarkUI.draw_text_centered(self, badge - Vector2(0, 2), key_hint, 12, DarkUI.TEXT)
