## House.gd
## Casa medieval em visão 3/4: fachada de madeira e pedra, telhado de telhas, chaminé,
## porta e janelas ACESAS (brilho quente + uma PointLight2D na frente da casa).
## Origem = centro da BASE da fachada (use dentro de um nó com Y-Sort).
## A colisão é a pegada (house_size). Nós filhos só são criados se não existirem.
class_name House
extends StaticBody2D

@export var house_size: Vector2 = Vector2(200, 60)
@export var wall_height: float = 92.0
@export var roof_height: float = 78.0
@export var wall_color: Color = Color(0.3, 0.25, 0.21)
@export var timber_color: Color = Color(0.13, 0.09, 0.06)
@export var roof_color: Color = Color(0.24, 0.11, 0.09)
@export var windows: int = 2
@export var lit_windows: bool = true
@export var has_chimney: bool = true
@export var window_light_color: Color = Color(1.0, 0.68, 0.32)
## Placa opcional acima da porta (ex.: "FERREIRO").
@export var sign_text: String = ""

var _t: float = 0.0


func _ready() -> void:
	collision_layer = Enums.LAYER_WORLD
	collision_mask = 0
	if get_node_or_null("CollisionShape2D") == null:
		var cs: CollisionShape2D = CollisionShape2D.new()
		cs.name = "CollisionShape2D"
		var shape: RectangleShape2D = RectangleShape2D.new()
		shape.size = house_size
		cs.shape = shape
		cs.position = Vector2(0, -house_size.y * 0.5)
		add_child(cs)
	if lit_windows and windows > 0 and get_node_or_null("WindowLight") == null:
		var l: PointLight2D = LightFactory.make_light(window_light_color, 0.75,
			maxf(1.4, house_size.x / 110.0))
		l.name = "WindowLight"
		l.position = Vector2(0, -wall_height * 0.35)
		add_child(l)
	set_process(lit_windows)


func _process(delta: float) -> void:
	_t += delta
	if fmod(_t, 0.25) < delta:
		queue_redraw()


func _draw() -> void:
	var w: float = house_size.x
	var hw: float = w * 0.5
	var wh: float = wall_height
	# Sombra
	draw_rect(Rect2(-hw + 8.0, -6.0, w, 16.0), Color(0, 0, 0, 0.4))
	# Base de pedra
	draw_rect(Rect2(-hw, -18.0, w, 18.0), Color(0.22, 0.21, 0.22))
	var sx: float = -hw
	while sx < hw:
		draw_rect(Rect2(sx + 1.0, -17.0, minf(18.0, hw - sx - 1.0), 7.0), Color(0.28, 0.27, 0.28))
		draw_rect(Rect2(sx + 10.0, -9.0, minf(18.0, maxf(0.0, hw - sx - 10.0)), 7.0), Color(0.26, 0.25, 0.26))
		sx += 20.0
	# Fachada de reboco + enxaimel
	var facade: Rect2 = Rect2(-hw, -wh, w, wh - 18.0)
	draw_rect(facade, wall_color)
	for i: int in 4:
		draw_line(Vector2(-hw, facade.position.y + 8.0 + i * 14.0), Vector2(hw, facade.position.y + 6.0 + i * 14.0),
			Color(1, 1, 1, 0.025), 2.0)
	draw_rect(Rect2(-hw, -wh, w, 6.0), timber_color)
	draw_rect(Rect2(-hw, -22.0, w, 5.0), timber_color)
	draw_rect(Rect2(-hw, -wh, 6.0, wh - 18.0), timber_color)
	draw_rect(Rect2(hw - 6.0, -wh, 6.0, wh - 18.0), timber_color)
	var mid_y: float = -wh * 0.55
	draw_rect(Rect2(-hw, mid_y, w, 4.0), timber_color)

	# Porta (centro)
	var door: Rect2 = Rect2(-14.0, -50.0, 28.0, 32.0)
	draw_rect(door.grow(3.0), timber_color)
	draw_rect(door, Color(0.2, 0.12, 0.06))
	draw_circle(Vector2(0, door.position.y), 14.0, Color(0.2, 0.12, 0.06))
	draw_line(Vector2(0, door.position.y - 12.0), Vector2(0, door.end.y), timber_color, 2.0)
	draw_circle(Vector2(7, -34), 1.6, Color(0.8, 0.65, 0.3))

	# Janelas
	var flick: float = 0.9 + 0.1 * sin(_t * 7.0 + position.x)
	var slots: Array[float] = _window_xs()
	for wx: float in slots:
		var win: Rect2 = Rect2(wx - 11.0, -wh + 16.0, 22.0, 22.0)
		draw_rect(win.grow(3.0), timber_color)
		if lit_windows:
			draw_rect(win.grow(8.0), Color(window_light_color, 0.12 * flick))
			draw_rect(win, Color(window_light_color.r, window_light_color.g * flick, window_light_color.b * 0.9))
			draw_rect(Rect2(win.position, Vector2(win.size.x, 6.0)), Color(1.0, 0.9, 0.6, 0.6))
		else:
			draw_rect(win, Color(0.05, 0.05, 0.07))
		draw_line(Vector2(wx, win.position.y), Vector2(wx, win.end.y), timber_color, 2.0)
		draw_line(Vector2(win.position.x, win.get_center().y), Vector2(win.end.x, win.get_center().y), timber_color, 2.0)

	# Telhado
	var eave_y: float = -wh + 4.0
	var ridge_y: float = -wh - roof_height
	var roof: PackedVector2Array = PackedVector2Array([
		Vector2(-hw - 14.0, eave_y), Vector2(hw + 14.0, eave_y),
		Vector2(hw - 18.0, ridge_y), Vector2(-hw + 18.0, ridge_y)])
	if has_chimney:
		var cx: float = hw * 0.5
		draw_rect(Rect2(cx - 10.0, ridge_y - 18.0, 20.0, roof_height * 0.6), Color(0.25, 0.22, 0.22))
		draw_rect(Rect2(cx - 12.0, ridge_y - 22.0, 24.0, 6.0), Color(0.18, 0.16, 0.16))
	draw_colored_polygon(roof, roof_color)
	var rows: int = int(roof_height / 12.0)
	for i: int in rows:
		var t: float = float(i + 1) / float(rows + 1)
		var y: float = lerpf(eave_y, ridge_y, t)
		var inset: float = lerpf(-14.0, 18.0, t)
		draw_line(Vector2(-hw - inset, y), Vector2(hw + inset, y), roof_color.darkened(0.35), 2.0)
		var step: float = 16.0
		var x: float = -hw - inset + (8.0 if i % 2 == 1 else 0.0)
		while x < hw + inset:
			draw_line(Vector2(x, y), Vector2(x, y + 10.0), roof_color.darkened(0.3), 1.0)
			x += step
	draw_line(roof[3], roof[2], roof_color.lightened(0.15), 3.0)
	draw_polyline(PackedVector2Array([roof[0], roof[3], roof[2], roof[1], roof[0]]), Color(0.05, 0.02, 0.02), 2.0)

	if sign_text != "":
		var font: Font = ThemeDB.fallback_font
		var ts: Vector2 = font.get_string_size(sign_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
		var board: Rect2 = Rect2(-ts.x * 0.5 - 8.0, -wh + 9.0, ts.x + 16.0, 16.0)
		draw_rect(board, Color(0.25, 0.16, 0.08))
		draw_rect(board, Color(0.08, 0.05, 0.03), false, 1.5)
		draw_string(font, Vector2(board.position.x + 8.0, board.end.y - 4.0), sign_text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.95, 0.85, 0.6))


func _window_xs() -> Array[float]:
	var xs: Array[float] = []
	if windows <= 0:
		return xs
	var hw: float = house_size.x * 0.5
	var free: float = hw - 30.0
	if windows == 1:
		xs.append(-free * 0.6)
		return xs
	for i: int in windows:
		var t: float = float(i) / float(windows - 1)
		var x: float = lerpf(-free, free, t)
		if absf(x) < 46.0:
			x = 46.0 * (1.0 if x >= 0.0 else -1.0)
		xs.append(x)
	return xs
