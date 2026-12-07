## DarkWindow.gd
## Base de todas as janelas (Inventário, Loja, Diário, Personagem, Opções):
## painel escuro com moldura dupla de bronze, cantos em losango, cabeçalho com título
## centralizado e botão fechar "X". O conteúdo vai em `body` (MarginContainer).
##
## Posição: `window_rect_func` decide o retângulo a partir do tamanho da tela; por padrão
## a janela fica à DIREITA, sem cobrir a barra de habilidades nem os botões de atalho.
class_name DarkWindow
extends Control

signal closed

const HEADER_H := 44.0

@export var title: String = "JANELA":
	set(v):
		title = v
		queue_redraw()
## Âncora da janela: "right", "center" ou "left".
@export var placement: String = "right"
@export var window_size: Vector2 = Vector2(640, 520)

var body: MarginContainer
var _close_btn: Button


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	body = MarginContainer.new()
	body.name = "Body"
	body.add_theme_constant_override("margin_left", 16)
	body.add_theme_constant_override("margin_right", 16)
	body.add_theme_constant_override("margin_top", int(HEADER_H) + 10)
	body.add_theme_constant_override("margin_bottom", 14)
	body.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(body)

	_close_btn = Button.new()
	_close_btn.text = "X"
	_close_btn.custom_minimum_size = Vector2(40, 34)
	_close_btn.add_theme_font_size_override("font_size", 18)
	_close_btn.add_theme_stylebox_override("normal", DarkUI.box(Color(0.25, 0.06, 0.05), DarkUI.BRONZE, 2, 3, 4.0))
	_close_btn.add_theme_stylebox_override("hover", DarkUI.box(Color(0.4, 0.08, 0.06), DarkUI.GOLD, 2, 3, 4.0))
	_close_btn.add_theme_stylebox_override("pressed", DarkUI.box(Color(0.5, 0.1, 0.07), DarkUI.GOLD, 2, 3, 4.0))
	_close_btn.pressed.connect(close)
	add_child(_close_btn)

	get_viewport().size_changed.connect(_reposition)
	_reposition()
	_build_content()


## Sobrescreva nas janelas filhas para montar o conteúdo dentro de `body`.
func _build_content() -> void:
	pass


func _reposition() -> void:
	var vp: Vector2 = get_viewport_rect().size
	# Espaço útil: não cobre a barra de habilidades (base) nem a linha de atalhos.
	var top: float = 92.0
	var bottom: float = vp.y - 122.0
	var h: float = minf(window_size.y, bottom - top)
	var w: float = minf(window_size.x, vp.x - 32.0)
	var x: float = vp.x - w - 16.0
	if placement == "center":
		x = (vp.x - w) * 0.5
	elif placement == "left":
		x = 16.0
	position = Vector2(x, top + maxf(0.0, (bottom - top - h) * 0.5))
	size = Vector2(w, h)
	_close_btn.position = Vector2(w - 50.0, 6.0)
	queue_redraw()


func open_window() -> void:
	visible = true
	_reposition()
	move_to_front()


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _draw() -> void:
	var r: Rect2 = Rect2(Vector2.ZERO, size)
	# Sombra
	draw_rect(Rect2(r.position + Vector2(6, 8), r.size), Color(0, 0, 0, 0.45))
	DarkUI.draw_frame(self, r, DarkUI.BG, true)
	# Textura sutil de "couro/pedra": faixas horizontais.
	var y: float = HEADER_H + 4.0
	while y < r.size.y - 6.0:
		draw_line(Vector2(6, y), Vector2(r.size.x - 6.0, y), Color(1, 1, 1, 0.012), 1.0)
		y += 6.0
	# Cabeçalho
	var hr: Rect2 = Rect2(6, 6, r.size.x - 12.0, HEADER_H - 6.0)
	draw_rect(hr, Color(0.1, 0.075, 0.06))
	draw_line(Vector2(6, HEADER_H), Vector2(r.size.x - 6.0, HEADER_H), DarkUI.BRONZE, 2.0)
	draw_line(Vector2(6, HEADER_H + 3.0), Vector2(r.size.x - 6.0, HEADER_H + 3.0), DarkUI.BRONZE_DARK, 1.0)
	var c: Vector2 = Vector2(r.size.x * 0.5, HEADER_H * 0.5 + 3.0)
	var font: Font = ThemeDB.fallback_font
	var tw: float = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	for side: float in [-1.0, 1.0]:
		var p0: Vector2 = Vector2(c.x + side * (tw * 0.5 + 14.0), c.y)
		draw_line(p0, p0 + Vector2(side * 60.0, 0), DarkUI.BRONZE, 2.0)
		DarkUI.draw_diamond(self, p0, 5.0, DarkUI.GOLD)
		DarkUI.draw_diamond(self, p0 + Vector2(side * 66.0, 0), 3.0, DarkUI.BRONZE)
	DarkUI.draw_text_centered(self, c, title, 22, DarkUI.GOLD)


## Bloqueia toques/cliques para não atravessarem a janela até o mundo.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		accept_event()


# ---------------------------------------------------------------------------
# Ajudantes para as janelas filhas
# ---------------------------------------------------------------------------
static func section_title(text: String) -> Label:
	var l: Label = DarkUI.make_label(text, 15, DarkUI.GOLD)
	return l


## Painel "embutido" (fundo mais escuro com borda fina).
static func inset_panel() -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.add_theme_stylebox_override("panel", DarkUI.box(DarkUI.INSET, DarkUI.BRONZE_DARK, 1, 2, 8.0))
	return p
