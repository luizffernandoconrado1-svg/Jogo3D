## StoneWall.gd
## Muralha de pedra em visão 3/4 (top-down com altura): face frontal de tijolos,
## topo com ameias e sombra no chão. A colisão é só a "pegada" (wall_size).
## Coloque dentro de um nó com Y-Sort (Entities) para o jogador passar atrás/na frente.
## Cria o CollisionShape2D só se não existir.
class_name StoneWall
extends StaticBody2D

@export var wall_size: Vector2 = Vector2(256, 32):
	set(v):
		wall_size = v
		queue_redraw()
## Altura desenhada da face (px) acima da pegada.
@export var wall_height: float = 56.0
@export var stone_color: Color = Color(0.34, 0.32, 0.34)
@export var crenellations: bool = true
## Torre: mais alta, com telhado escuro.
@export var is_tower: bool = false


func _ready() -> void:
	collision_layer = Enums.LAYER_WORLD
	collision_mask = 0
	if get_node_or_null("CollisionShape2D") == null:
		var cs: CollisionShape2D = CollisionShape2D.new()
		cs.name = "CollisionShape2D"
		var shape: RectangleShape2D = RectangleShape2D.new()
		shape.size = wall_size
		cs.shape = shape
		add_child(cs)


func _draw() -> void:
	var r: Rect2 = Rect2(-wall_size * 0.5, wall_size)
	var h: float = wall_height
	var face: Rect2 = Rect2(r.position.x, r.end.y - h, r.size.x, h)
	var top: Rect2 = Rect2(r.position.x, r.position.y - h, r.size.x, r.size.y)
	var face_col: Color = stone_color.darkened(0.25)
	var mortar: Color = stone_color.darkened(0.6)

	# Sombra no chão (para baixo/direita)
	draw_rect(Rect2(r.position + Vector2(6, r.size.y - 4.0), Vector2(r.size.x, 14)), Color(0, 0, 0, 0.35))
	# Face frontal com tijolos
	draw_rect(face, mortar)
	var brick_h: float = 11.0
	var brick_w: float = 24.0
	var row: int = 0
	var y: float = face.position.y + 1.0
	while y < face.end.y - 1.0:
		var bh: float = minf(brick_h - 2.0, face.end.y - 1.0 - y)
		var x: float = face.position.x + (brick_w * 0.5 if row % 2 == 1 else 0.0) - brick_w
		while x < face.end.x:
			var x0: float = maxf(x + 1.0, face.position.x + 1.0)
			var x1: float = minf(x + brick_w - 1.0, face.end.x - 1.0)
			if x1 > x0:
				var shade: float = fmod(absf(x * 0.37 + y * 0.71), 1.0) * 0.12
				draw_rect(Rect2(x0, y, x1 - x0, bh), face_col.lightened(shade))
			x += brick_w
		y += brick_h
		row += 1
	# Topo
	draw_rect(top, stone_color)
	draw_rect(Rect2(top.position, Vector2(top.size.x, 3.0)), stone_color.lightened(0.15))
	draw_line(Vector2(top.position.x, top.end.y), Vector2(top.end.x, top.end.y), mortar, 2.0)
	# Ameias ao longo da borda frontal do topo
	if crenellations and r.size.x > r.size.y:
		var cx: float = top.position.x + 4.0
		while cx + 12.0 < top.end.x:
			var mer: Rect2 = Rect2(cx, top.position.y - 10.0, 12.0, 10.0)
			draw_rect(mer, stone_color.lightened(0.05))
			draw_rect(Rect2(mer.position.x, mer.end.y - 2.0, mer.size.x, 2.0), mortar)
			cx += 22.0
	elif crenellations:
		var cy: float = top.position.y + 4.0
		while cy + 12.0 < top.end.y:
			draw_rect(Rect2(top.position.x + 2.0, cy, top.size.x - 4.0, 10.0), stone_color.lightened(0.08))
			draw_line(Vector2(top.position.x + 2.0, cy + 10.0), Vector2(top.end.x - 2.0, cy + 10.0), mortar, 1.0)
			cy += 22.0
	if is_tower:
		var roof: PackedVector2Array = PackedVector2Array([
			Vector2(top.position.x - 6.0, top.position.y + 2.0), Vector2(top.end.x + 6.0, top.position.y + 2.0),
			Vector2(top.get_center().x, top.position.y - top.size.x * 0.9)])
		draw_colored_polygon(roof, Color(0.16, 0.08, 0.07))
		draw_polyline(PackedVector2Array([roof[0], roof[2], roof[1]]), Color(0.05, 0.03, 0.03), 2.0)
	# Contorno
	draw_rect(Rect2(top.position, Vector2(top.size.x, face.end.y - top.position.y)), Color(0.03, 0.03, 0.04), false, 2.0)
