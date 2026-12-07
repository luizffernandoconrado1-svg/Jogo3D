## TorchLight.gd
## Ponto de luz quente com chama animada (cintilando):
##   WALL_TORCH -> tocha presa na muralha/casa
##   LAMP_POST  -> poste/candeeiro de ferro com lanterna
##   BRAZIER    -> braseiro de pedra (praça, portões, acampamentos)
##   CANDLE     -> vela pequena (túmulos, janelas, balcões)
##   LIGHT_ONLY -> só a luz (ex.: brilho de janela já desenhada pela casa)
## Cria o filho "Light" (PointLight2D) só se ele não existir — ajuste no editor à vontade.
class_name TorchLight
extends Node2D

enum Kind { WALL_TORCH, LAMP_POST, BRAZIER, CANDLE, LIGHT_ONLY }

@export var kind: Kind = Kind.LAMP_POST
@export var light_color: Color = Color(1.0, 0.62, 0.28)
@export var light_energy: float = 1.0
## 1.0 = 256 px de diâmetro.
@export var light_scale: float = 3.0
## Intensidade da cintilação (0 = luz fixa).
@export var flicker: float = 0.12

var _light: PointLight2D
var _t: float = 0.0
var _seed: float = 0.0
var _redraw_accum: float = 0.0


func _ready() -> void:
	_seed = randf() * 100.0
	_light = get_node_or_null("Light") as PointLight2D
	if _light == null:
		_light = LightFactory.make_light(light_color, light_energy, light_scale)
		_light.name = "Light"
		_light.position = flame_position()
		add_child(_light)


func flame_position() -> Vector2:
	match kind:
		Kind.WALL_TORCH: return Vector2(0, -40)
		Kind.LAMP_POST: return Vector2(0, -74)
		Kind.BRAZIER: return Vector2(0, -26)
		Kind.CANDLE: return Vector2(0, -12)
	return Vector2.ZERO


func _process(delta: float) -> void:
	_t += delta
	var n: float = sin(_t * 9.0 + _seed) * 0.5 + sin(_t * 23.7 + _seed * 2.0) * 0.3 + sin(_t * 4.1) * 0.2
	_light.energy = light_energy * (1.0 + flicker * n)
	_light.texture_scale = light_scale * (1.0 + flicker * 0.2 * n)
	if kind != Kind.LIGHT_ONLY:
		_redraw_accum += delta
		if _redraw_accum >= 0.066:
			_redraw_accum = 0.0
			queue_redraw()


func _draw() -> void:
	var iron: Color = Color(0.09, 0.08, 0.08)
	match kind:
		Kind.WALL_TORCH:
			draw_rect(Rect2(-2, -34, 4, 16), Color(0.25, 0.15, 0.08))
			draw_rect(Rect2(-5, -22, 10, 3), iron)
			draw_rect(Rect2(-4, -36, 8, 4), iron)
			_draw_flame(flame_position(), 1.0)
		Kind.LAMP_POST:
			_shadow(Vector2.ZERO, 10.0)
			draw_rect(Rect2(-6, -6, 12, 6), iron)
			draw_rect(Rect2(-2, -66, 4, 62), iron)
			draw_rect(Rect2(-8, -84, 16, 18), iron)
			draw_rect(Rect2(-6, -82, 12, 14), Color(1.0, 0.72, 0.35, 0.9))
			draw_line(Vector2(0, -82), Vector2(0, -68), iron, 1.5)
			draw_colored_polygon(PackedVector2Array([Vector2(-10, -84), Vector2(10, -84), Vector2(0, -94)]), iron)
			_draw_flame(flame_position(), 0.45)
		Kind.BRAZIER:
			_shadow(Vector2.ZERO, 18.0)
			draw_colored_polygon(PackedVector2Array([Vector2(-14, -18), Vector2(14, -18),
				Vector2(9, -4), Vector2(-9, -4)]), Color(0.22, 0.2, 0.2))
			draw_rect(Rect2(-6, -4, 12, 4), Color(0.16, 0.15, 0.15))
			draw_rect(Rect2(-15, -20, 30, 3), Color(0.3, 0.27, 0.26))
			_draw_flame(flame_position() + Vector2(-5, 2), 0.9)
			_draw_flame(flame_position() + Vector2(5, 3), 0.8)
			_draw_flame(flame_position(), 1.25)
		Kind.CANDLE:
			draw_rect(Rect2(-2, -9, 4, 9), Color(0.85, 0.8, 0.7))
			_draw_flame(flame_position(), 0.4)


func _shadow(c: Vector2, r: float) -> void:
	draw_set_transform(c, 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, r, Color(0, 0, 0, 0.4))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_flame(p: Vector2, s: float) -> void:
	var w: float = sin(_t * 11.0 + _seed) * 1.5 * s
	var h: float = (14.0 + sin(_t * 17.0 + _seed) * 2.5) * s
	draw_circle(p, 7.0 * s, Color(1.0, 0.45, 0.1, 0.35))
	draw_colored_polygon(PackedVector2Array([p + Vector2(-5.0 * s, 2.0 * s), p + Vector2(5.0 * s, 2.0 * s),
		p + Vector2(w, -h)]), Color(1.0, 0.5, 0.12))
	draw_colored_polygon(PackedVector2Array([p + Vector2(-2.5 * s, 2.0 * s), p + Vector2(2.5 * s, 2.0 * s),
		p + Vector2(w * 0.5, -h * 0.6)]), Color(1.0, 0.88, 0.45))
