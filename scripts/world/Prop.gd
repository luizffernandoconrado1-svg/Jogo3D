## Prop.gd
## Objetos de cenário desenhados por código (substitua por Sprite2D quando tiver arte):
## barril, caixote, rocha, árvore morta, pinheiro escuro, túmulo, arbusto, poço, carroça,
## placa e cerca. Os sólidos ganham colisão (pegada pequena nos "pés").
## Se existir um filho Sprite2D/AnimatedSprite2D, o desenho provisório é desligado.
class_name Prop
extends StaticBody2D

enum Kind { BARREL, CRATE, ROCK, DEAD_TREE, PINE, GRAVE, BUSH, WELL, CART, SIGNPOST, FENCE }

@export var kind: Kind = Kind.BARREL:
	set(v):
		kind = v
		queue_redraw()
@export var prop_scale: float = 1.0
@export var tint: Color = Color.WHITE
## Texto da placa (SIGNPOST).
@export var sign_text: String = ""

var _has_art: bool = false


func _ready() -> void:
	collision_layer = Enums.LAYER_WORLD
	collision_mask = 0
	_has_art = get_node_or_null("Sprite2D") != null or get_node_or_null("AnimatedSprite2D") != null
	var radius: float = _collision_radius()
	if radius > 0.0 and get_node_or_null("CollisionShape2D") == null:
		var cs: CollisionShape2D = CollisionShape2D.new()
		cs.name = "CollisionShape2D"
		var circle: CircleShape2D = CircleShape2D.new()
		circle.radius = radius * prop_scale
		cs.shape = circle
		cs.position = Vector2(0, -radius * 0.4 * prop_scale)
		add_child(cs)


func _collision_radius() -> float:
	match kind:
		Kind.BARREL: return 11.0
		Kind.CRATE: return 13.0
		Kind.ROCK: return 16.0
		Kind.DEAD_TREE, Kind.PINE: return 11.0
		Kind.GRAVE: return 9.0
		Kind.WELL: return 30.0
		Kind.CART: return 26.0
	return 0.0


func _draw() -> void:
	if _has_art:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(prop_scale, prop_scale))
	match kind:
		Kind.BARREL: _barrel()
		Kind.CRATE: _crate()
		Kind.ROCK: _rock()
		Kind.DEAD_TREE: _dead_tree()
		Kind.PINE: _pine()
		Kind.GRAVE: _grave()
		Kind.BUSH: _bush()
		Kind.WELL: _well()
		Kind.CART: _cart()
		Kind.SIGNPOST: _signpost()
		Kind.FENCE: _fence()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _c(c: Color) -> Color:
	return c * tint


func _shadow(r: float) -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(prop_scale, prop_scale * 0.4))
	draw_circle(Vector2(4, 0), r, Color(0, 0, 0, 0.4))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(prop_scale, prop_scale))


func _barrel() -> void:
	_shadow(13.0)
	draw_rect(Rect2(-11, -28, 22, 28), _c(Color(0.32, 0.2, 0.1)))
	for y: float in [-24.0, -8.0]:
		draw_rect(Rect2(-12, y, 24, 3), _c(Color(0.15, 0.14, 0.14)))
	draw_set_transform(Vector2(0, -28) * prop_scale, 0.0, Vector2(prop_scale, prop_scale * 0.45))
	draw_circle(Vector2.ZERO, 11.0, _c(Color(0.4, 0.27, 0.14)))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(prop_scale, prop_scale))
	draw_line(Vector2(-4, -26), Vector2(-4, -2), _c(Color(0.22, 0.13, 0.06)), 1.0)
	draw_line(Vector2(4, -26), Vector2(4, -2), _c(Color(0.22, 0.13, 0.06)), 1.0)


func _crate() -> void:
	_shadow(15.0)
	var wood: Color = _c(Color(0.35, 0.24, 0.12))
	draw_rect(Rect2(-14, -26, 28, 26), wood)
	draw_rect(Rect2(-14, -32, 28, 6), wood.lightened(0.12))
	draw_rect(Rect2(-14, -26, 28, 26), wood.darkened(0.5), false, 2.0)
	draw_line(Vector2(-14, -26), Vector2(14, 0), wood.darkened(0.4), 2.0)
	draw_line(Vector2(14, -26), Vector2(-14, 0), wood.darkened(0.4), 2.0)


func _rock() -> void:
	_shadow(18.0)
	var c: Color = _c(Color(0.3, 0.3, 0.32))
	var pts: PackedVector2Array = PackedVector2Array([Vector2(-18, 0), Vector2(-15, -14), Vector2(-4, -22),
		Vector2(10, -19), Vector2(18, -6), Vector2(14, 2)])
	draw_colored_polygon(pts, c)
	draw_colored_polygon(PackedVector2Array([Vector2(-15, -14), Vector2(-4, -22), Vector2(10, -19),
		Vector2(2, -12)]), c.lightened(0.15))
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[4], pts[5], pts[0]]), c.darkened(0.6), 1.5)
	draw_line(Vector2(-2, -10), Vector2(6, -2), Color(0.25, 0.35, 0.2, 0.7), 2.0)   # musgo


func _dead_tree() -> void:
	_shadow(20.0)
	var bark: Color = _c(Color(0.17, 0.13, 0.11))
	draw_colored_polygon(PackedVector2Array([Vector2(-8, 0), Vector2(8, 0), Vector2(4, -70), Vector2(-4, -70)]), bark)
	var branches: Array[PackedVector2Array] = [
		PackedVector2Array([Vector2(-2, -40), Vector2(-26, -62), Vector2(-34, -60)]),
		PackedVector2Array([Vector2(2, -52), Vector2(24, -78), Vector2(30, -92)]),
		PackedVector2Array([Vector2(0, -68), Vector2(-10, -96), Vector2(-20, -104)]),
		PackedVector2Array([Vector2(0, -68), Vector2(8, -100)]),
		PackedVector2Array([Vector2(-20, -55), Vector2(-24, -76)]),
	]
	for b: PackedVector2Array in branches:
		draw_polyline(b, bark, 4.0)
	draw_line(Vector2(-8, 0), Vector2(-16, 4), bark, 3.0)
	draw_line(Vector2(8, 0), Vector2(16, 5), bark, 3.0)


func _pine() -> void:
	_shadow(26.0)
	draw_rect(Rect2(-5, -18, 10, 18), _c(Color(0.2, 0.13, 0.08)))
	var green: Color = _c(Color(0.09, 0.17, 0.12))
	for i: int in 4:
		var y: float = -14.0 - float(i) * 22.0
		var hw: float = 34.0 - float(i) * 7.0
		draw_colored_polygon(PackedVector2Array([Vector2(-hw, y), Vector2(hw, y), Vector2(0, y - 38.0)]), green.lightened(float(i) * 0.03))
		draw_line(Vector2(-hw, y), Vector2(0, y - 38.0), green.lightened(0.12), 1.5)


func _grave() -> void:
	_shadow(12.0)
	var stone: Color = _c(Color(0.36, 0.36, 0.38))
	draw_rect(Rect2(-10, -26, 20, 26), stone)
	draw_circle(Vector2(0, -26), 10.0, stone)
	draw_line(Vector2(0, -30), Vector2(0, -14), stone.darkened(0.5), 2.0)
	draw_line(Vector2(-5, -24), Vector2(5, -24), stone.darkened(0.5), 2.0)
	draw_rect(Rect2(-14, 0, 28, 4), Color(0.12, 0.1, 0.08))


func _bush() -> void:
	_shadow(18.0)
	var g: Color = _c(Color(0.12, 0.2, 0.11))
	draw_circle(Vector2(-9, -10), 11.0, g)
	draw_circle(Vector2(9, -10), 11.0, g)
	draw_circle(Vector2(0, -18), 12.0, g.lightened(0.06))
	draw_circle(Vector2(-4, -20), 2.0, Color(0.5, 0.12, 0.15))
	draw_circle(Vector2(7, -14), 2.0, Color(0.5, 0.12, 0.15))


func _well() -> void:
	_shadow(36.0)
	var stone: Color = _c(Color(0.3, 0.29, 0.3))
	draw_set_transform(Vector2(0, -16) * prop_scale, 0.0, Vector2(prop_scale, prop_scale * 0.5))
	draw_circle(Vector2.ZERO, 34.0, stone)
	draw_circle(Vector2.ZERO, 24.0, Color(0.03, 0.04, 0.06))
	draw_circle(Vector2(-6, -4), 8.0, Color(0.2, 0.3, 0.45, 0.4))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(prop_scale, prop_scale))
	draw_rect(Rect2(-34, -16, 68, 16), stone.darkened(0.2))
	var wood: Color = _c(Color(0.25, 0.16, 0.08))
	draw_rect(Rect2(-30, -70, 5, 56), wood)
	draw_rect(Rect2(25, -70, 5, 56), wood)
	draw_colored_polygon(PackedVector2Array([Vector2(-40, -66), Vector2(40, -66), Vector2(0, -92)]), _c(Color(0.22, 0.1, 0.08)))
	draw_line(Vector2(0, -66), Vector2(0, -36), Color(0.5, 0.45, 0.35), 1.0)
	draw_rect(Rect2(-5, -38, 10, 8), wood)


func _cart() -> void:
	_shadow(32.0)
	var wood: Color = _c(Color(0.3, 0.2, 0.1))
	draw_rect(Rect2(-30, -34, 60, 20), wood)
	draw_rect(Rect2(-30, -34, 60, 20), wood.darkened(0.5), false, 2.0)
	draw_line(Vector2(30, -20), Vector2(52, -8), wood, 3.0)
	for x: float in [-18.0, 18.0]:
		draw_circle(Vector2(x, -10), 11.0, Color(0.1, 0.08, 0.06))
		draw_arc(Vector2(x, -10), 10.0, 0.0, TAU, 16, wood.lightened(0.1), 2.0)
		draw_line(Vector2(x - 8, -10), Vector2(x + 8, -10), wood, 1.5)
		draw_line(Vector2(x, -18), Vector2(x, -2), wood, 1.5)
	draw_rect(Rect2(-24, -42, 20, 8), _c(Color(0.45, 0.38, 0.22)))   # sacos


func _signpost() -> void:
	_shadow(10.0)
	var wood: Color = _c(Color(0.3, 0.19, 0.09))
	draw_rect(Rect2(-3, -56, 6, 56), wood)
	draw_colored_polygon(PackedVector2Array([Vector2(-34, -58), Vector2(30, -58), Vector2(40, -49),
		Vector2(30, -40), Vector2(-34, -40)]), wood.lightened(0.08))
	if sign_text != "":
		draw_string(ThemeDB.fallback_font, Vector2(-30, -45), sign_text, HORIZONTAL_ALIGNMENT_LEFT, 64, 10,
			Color(0.95, 0.85, 0.6))


func _fence() -> void:
	var wood: Color = _c(Color(0.26, 0.17, 0.09))
	for x: float in [-30.0, -10.0, 10.0, 30.0]:
		draw_rect(Rect2(x - 3.0, -26, 6, 26), wood)
	draw_rect(Rect2(-34, -22, 68, 4), wood.lightened(0.1))
	draw_rect(Rect2(-34, -11, 68, 4), wood.lightened(0.1))
