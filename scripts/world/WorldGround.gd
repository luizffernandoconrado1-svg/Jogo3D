## WorldGround.gd
## Desenha o chão do mapa provisório (grama, piso de pedra da cidade e estrada).
## É só visual (sem colisão). Substitua por um TileMapLayer quando tiver tileset.
## O desenho é feito uma vez; o Godot guarda o resultado até queue_redraw().
class_name WorldGround
extends Node2D

@export var map_rect: Rect2 = Rect2(-3840, -1920, 7680, 7680)
@export var town_rect: Rect2 = Rect2(-640, -640, 1280, 1280)
@export var road_width: float = 192.0
@export var road_length: float = 2600.0
@export var tile_size: float = 64.0

var _tufts: PackedVector2Array = PackedVector2Array()


func _ready() -> void:
	z_index = -10
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2024 # mapa sempre igual
	for i: int in 900:
		var p: Vector2 = Vector2(
			rng.randf_range(map_rect.position.x, map_rect.end.x),
			rng.randf_range(map_rect.position.y, map_rect.end.y))
		if not town_rect.grow(32.0).has_point(p):
			_tufts.append(p)
	queue_redraw()


func _draw() -> void:
	# Grama
	draw_rect(map_rect, Color(0.33, 0.52, 0.25))
	for p: Vector2 in _tufts:
		draw_line(p, p + Vector2(-3, -7), Color(0.25, 0.42, 0.18), 2.0)
		draw_line(p, p + Vector2(3, -8), Color(0.28, 0.46, 0.2), 2.0)
	# Estrada de terra saindo do portão (sul da cidade, +Y)
	var road: Rect2 = Rect2(-road_width * 0.5, town_rect.end.y - 8.0, road_width, road_length)
	draw_rect(road, Color(0.55, 0.45, 0.3))
	# Piso de pedra da cidade com rejunte
	draw_rect(town_rect, Color(0.58, 0.55, 0.5))
	var line_color: Color = Color(0.5, 0.47, 0.43)
	var x: float = town_rect.position.x
	while x <= town_rect.end.x:
		draw_line(Vector2(x, town_rect.position.y), Vector2(x, town_rect.end.y), line_color, 1.0)
		x += tile_size
	var y: float = town_rect.position.y
	while y <= town_rect.end.y:
		draw_line(Vector2(town_rect.position.x, y), Vector2(town_rect.end.x, y), line_color, 1.0)
		y += tile_size
	# Praça central
	draw_circle(Vector2.ZERO, 120.0, Color(0.64, 0.6, 0.54))
	draw_arc(Vector2.ZERO, 120.0, 0.0, TAU, 48, line_color, 3.0)
