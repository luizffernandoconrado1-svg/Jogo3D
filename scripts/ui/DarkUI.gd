## DarkUI.gd
## Paleta, tema e funções de desenho do estilo "dark fantasy" (molduras escuras com
## detalhes em bronze/dourado). Usado por toda a HUD e janelas.
## Tudo é estático: DarkUI.make_theme(), DarkUI.draw_frame(self, rect) etc.
class_name DarkUI
extends RefCounted

# --- Paleta ---
const BG := Color(0.055, 0.05, 0.06, 0.96)
const BG_LIGHT := Color(0.11, 0.095, 0.09, 0.96)
const INSET := Color(0.035, 0.03, 0.035, 1.0)
const BRONZE := Color(0.55, 0.38, 0.2)
const BRONZE_DARK := Color(0.28, 0.18, 0.1)
const GOLD := Color(0.93, 0.74, 0.38)
const TEXT := Color(0.88, 0.82, 0.7)
const TEXT_DIM := Color(0.6, 0.56, 0.5)
const HP := Color(0.78, 0.1, 0.1)
const MP := Color(0.15, 0.4, 0.95)
const ENERGY := Color(0.2, 0.62, 0.25)
const XP := Color(0.95, 0.6, 0.12)
const RARITY_COLORS: Array[Color] = [
	Color(0.45, 0.42, 0.38),   # comum
	Color(0.3, 0.75, 0.3),     # incomum
	Color(0.3, 0.55, 1.0),     # raro
	Color(0.7, 0.35, 0.95),    # épico
]


static func rarity_color(rarity: int) -> Color:
	return RARITY_COLORS[clampi(rarity, 0, RARITY_COLORS.size() - 1)]


# ---------------------------------------------------------------------------
# StyleBoxes / Theme
# ---------------------------------------------------------------------------
static func box(bg: Color, border: Color, width: int = 2, radius: int = 3, margin: float = 8.0) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 2
	return sb


## Tema aplicado na raiz da HUD: botões, rótulos, abas, barras de rolagem, campos de texto.
static func make_theme() -> Theme:
	var t: Theme = Theme.new()
	t.default_font_size = 15
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_outline_color", "Label", Color.BLACK)
	t.set_constant("outline_size", "Label", 3)

	t.set_stylebox("normal", "Button", box(Color(0.13, 0.1, 0.08), BRONZE_DARK, 2, 3, 6.0))
	t.set_stylebox("hover", "Button", box(Color(0.19, 0.14, 0.1), BRONZE, 2, 3, 6.0))
	t.set_stylebox("pressed", "Button", box(Color(0.25, 0.17, 0.1), GOLD, 2, 3, 6.0))
	t.set_stylebox("hover_pressed", "Button", box(Color(0.25, 0.17, 0.1), GOLD, 2, 3, 6.0))
	t.set_stylebox("disabled", "Button", box(Color(0.08, 0.07, 0.07), Color(0.2, 0.17, 0.15), 2, 3, 6.0))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", GOLD)
	t.set_color("font_pressed_color", "Button", GOLD)
	t.set_color("font_disabled_color", "Button", Color(0.4, 0.37, 0.33))

	t.set_stylebox("panel", "PanelContainer", box(BG, BRONZE_DARK, 2, 4, 10.0))
	t.set_stylebox("panel", "TabContainer", box(Color(0.07, 0.06, 0.06, 0.9), BRONZE_DARK, 1, 2, 8.0))
	t.set_stylebox("tab_selected", "TabContainer", box(Color(0.2, 0.14, 0.09), BRONZE, 2, 2, 8.0))
	t.set_stylebox("tab_unselected", "TabContainer", box(Color(0.09, 0.08, 0.07), BRONZE_DARK, 1, 2, 8.0))
	t.set_stylebox("tab_hovered", "TabContainer", box(Color(0.14, 0.1, 0.08), BRONZE, 1, 2, 8.0))
	t.set_color("font_selected_color", "TabContainer", GOLD)
	t.set_color("font_unselected_color", "TabContainer", TEXT_DIM)

	t.set_stylebox("normal", "LineEdit", box(INSET, BRONZE_DARK, 2, 3, 8.0))
	t.set_stylebox("focus", "LineEdit", box(INSET, BRONZE, 2, 3, 8.0))
	t.set_color("font_color", "LineEdit", TEXT)

	t.set_stylebox("scroll", "VScrollBar", box(Color(0.05, 0.04, 0.04), BRONZE_DARK, 1, 2, 2.0))
	t.set_stylebox("grabber", "VScrollBar", box(BRONZE_DARK, BRONZE, 1, 2, 2.0))
	t.set_stylebox("grabber_highlight", "VScrollBar", box(BRONZE, GOLD, 1, 2, 2.0))
	t.set_stylebox("grabber_pressed", "VScrollBar", box(BRONZE, GOLD, 1, 2, 2.0))
	return t


## Botão de texto com estilo dark (usado em janelas).
static func make_button(text: String, min_size: Vector2 = Vector2(140, 44)) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	return b


static func make_label(text: String, font_size: int = 15, color: Color = TEXT) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


# ---------------------------------------------------------------------------
# Desenho de molduras ornamentadas
# ---------------------------------------------------------------------------
## Moldura escura com borda dupla de bronze e cantos em losango.
static func draw_frame(ci: CanvasItem, rect: Rect2, fill: Color = BG, ornate: bool = true) -> void:
	ci.draw_rect(rect, fill)
	ci.draw_rect(rect, BRONZE_DARK, false, 3.0)
	ci.draw_rect(rect.grow(-4.0), Color(BRONZE, 0.55), false, 1.0)
	if ornate:
		for corner: Vector2 in [rect.position, Vector2(rect.end.x, rect.position.y),
				Vector2(rect.position.x, rect.end.y), rect.end]:
			draw_diamond(ci, corner, 7.0, BRONZE)
			draw_diamond(ci, corner, 3.5, GOLD)


static func draw_diamond(ci: CanvasItem, center: Vector2, r: float, color: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array([
		center + Vector2(0, -r), center + Vector2(r, 0), center + Vector2(0, r), center + Vector2(-r, 0)])
	ci.draw_colored_polygon(pts, color)


## Barra horizontal com borda escura, ponta em seta e texto central (estilo da referência).
static func draw_bar(ci: CanvasItem, rect: Rect2, ratio: float, fill: Color, text: String,
		font_size: int = 13) -> void:
	var tip: float = rect.size.y * 0.5
	# Moldura com ponta
	var outer: PackedVector2Array = PackedVector2Array([
		rect.position + Vector2(-2, -2), Vector2(rect.end.x, rect.position.y - 2.0),
		Vector2(rect.end.x + tip + 2.0, rect.position.y + rect.size.y * 0.5),
		Vector2(rect.end.x, rect.end.y + 2.0), Vector2(rect.position.x - 2.0, rect.end.y + 2.0)])
	ci.draw_colored_polygon(outer, BRONZE_DARK)
	ci.draw_rect(rect, Color(0.04, 0.03, 0.03))
	var r: float = clampf(ratio, 0.0, 1.0)
	if r > 0.0:
		var fr: Rect2 = Rect2(rect.position, Vector2(rect.size.x * r, rect.size.y))
		ci.draw_rect(fr, fill.darkened(0.25))
		ci.draw_rect(Rect2(fr.position, Vector2(fr.size.x, fr.size.y * 0.45)), fill.lightened(0.1))
	ci.draw_rect(rect, Color(BRONZE, 0.8), false, 1.0)
	DarkUI.draw_diamond(ci, Vector2(rect.end.x + tip * 0.6, rect.position.y + rect.size.y * 0.5), 3.0, GOLD)
	if text != "":
		var font: Font = ThemeDB.fallback_font
		var ts: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var pos: Vector2 = Vector2(rect.position.x + (rect.size.x - ts.x) * 0.5,
			rect.position.y + (rect.size.y + font_size * 0.72) * 0.5)
		ci.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, Color.BLACK)
		ci.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)


## Texto centralizado com contorno.
static func draw_text_centered(ci: CanvasItem, center: Vector2, text: String, font_size: int,
		color: Color = TEXT) -> void:
	var font: Font = ThemeDB.fallback_font
	var ts: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var pos: Vector2 = Vector2(center.x - ts.x * 0.5, center.y + font_size * 0.36)
	ci.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, Color.BLACK)
	ci.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
