## WorldOverlay.gd
## CanvasLayer que ACOMPANHA a câmera (follow_viewport) e NÃO é escurecido pelo
## CanvasModulate do mundo. Usado para:
##  - nomes, barras de vida e olhos brilhando (nós do grupo "overlay_drawable" que
##    implementam draw_overlay(ci: CanvasItem) usando coordenadas GLOBAIS);
##  - textos flutuantes (FloatingText procura o grupo "world_overlay").
class_name WorldOverlay
extends CanvasLayer

var _drawer: _Drawer


func _ready() -> void:
	layer = 2
	follow_viewport_enabled = true
	add_to_group("world_overlay")
	_drawer = _Drawer.new()
	_drawer.name = "Drawer"
	add_child(_drawer)


## Devolve o overlay da cena atual (ou null).
static func find(tree: SceneTree) -> CanvasLayer:
	if tree == null:
		return null
	return tree.get_first_node_in_group("world_overlay") as CanvasLayer


class _Drawer extends Node2D:
	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		for n: Node in get_tree().get_nodes_in_group("overlay_drawable"):
			var ci: CanvasItem = n as CanvasItem
			if ci != null and ci.is_visible_in_tree() and n.has_method("draw_overlay"):
				n.call("draw_overlay", self)


## Ajudante: texto com contorno centralizado em `pos` (coordenadas do mundo).
static func draw_label(ci: CanvasItem, pos: Vector2, text: String, font_size: int, color: Color) -> void:
	var font: Font = ThemeDB.fallback_font
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var p: Vector2 = Vector2(pos.x - w * 0.5, pos.y)
	ci.draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(0, 0, 0, 0.9))
	ci.draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


## Barra fina com borda escura e filete de bronze.
static func draw_thin_bar(ci: CanvasItem, center: Vector2, width: float, ratio: float, fill: Color) -> void:
	var r: Rect2 = Rect2(center.x - width * 0.5, center.y, width, 5.0)
	ci.draw_rect(r.grow(2.0), Color(0, 0, 0, 0.85))
	ci.draw_rect(r.grow(1.0), Color(0.35, 0.24, 0.12))
	ci.draw_rect(r, Color(0.08, 0.03, 0.03))
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(ratio, 0.0, 1.0), r.size.y)), fill)
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(ratio, 0.0, 1.0), 2.0)), fill.lightened(0.3))
