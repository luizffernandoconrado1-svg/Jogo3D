## WorldGround.gd
## Chão provisório em tons escuros (dark fantasy), desenhado uma vez por código:
##  - Fora da cidade: grama escura com manchas de lama/terra, tufos e pedrinhas.
##  - Estrada de lama saindo do portão sul, com sulcos de roda, poças e pedras na borda.
##  - Cidade: calçamento de pedras irregulares, praça circular e faixa escura junto
##    às muralhas.
## É só visual (sem colisão). Troque por um TileMapLayer quando tiver tileset.
class_name WorldGround
extends Node2D

@export var map_rect: Rect2 = Rect2(-3840, -1920, 7680, 7680)
@export var town_rect: Rect2 = Rect2(-640, -640, 1280, 1280)
@export var road_width: float = 192.0
@export var road_length: float = 2600.0
@export var stone_size: Vector2 = Vector2(40, 28)

const GRASS := Color(0.2, 0.26, 0.17)
const GRASS_DARK := Color(0.15, 0.2, 0.13)
const MUD := Color(0.27, 0.21, 0.15)
const ROAD := Color(0.33, 0.27, 0.2)
const COBBLE := Color(0.38, 0.36, 0.37)
const MORTAR := Color(0.12, 0.11, 0.12)

var _tufts: PackedVector2Array = PackedVector2Array()
var _patches: Array[Vector4] = []     # x, y, raio, tipo
var _pebbles: PackedVector2Array = PackedVector2Array()
var _stones: Array[Rect2] = []
var _stone_shade: PackedFloat32Array = PackedFloat32Array()
var _puddles: Array[Vector3] = []


func _ready() -> void:
	z_index = -10
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2024 # mapa sempre igual
	var town_grow: Rect2 = town_rect.grow(40.0)
	for i: int in 1100:
		var p: Vector2 = _rand_point(rng)
		if not town_grow.has_point(p):
			_tufts.append(p)
	for i: int in 160:
		var p: Vector2 = _rand_point(rng)
		if not town_grow.has_point(p):
			_patches.append(Vector4(p.x, p.y, rng.randf_range(40.0, 160.0), float(rng.randi_range(0, 2))))
	for i: int in 500:
		var p: Vector2 = _rand_point(rng)
		if not town_grow.has_point(p):
			_pebbles.append(p)
	# Calçamento: fileiras de pedras com deslocamento alternado e tamanhos variados.
	var y: float = town_rect.position.y
	var row: int = 0
	while y < town_rect.end.y:
		var h: float = stone_size.y * rng.randf_range(0.85, 1.1)
		var x: float = town_rect.position.x - (stone_size.x * 0.5 if row % 2 == 1 else 0.0)
		while x < town_rect.end.x:
			var w: float = stone_size.x * rng.randf_range(0.7, 1.3)
			var r: Rect2 = Rect2(x + 2.0, y + 2.0, w - 4.0, h - 4.0).intersection(town_rect)
			if r.size.x > 2.0 and r.size.y > 2.0:
				_stones.append(r)
				_stone_shade.append(rng.randf_range(-0.07, 0.07))
			x += w
		y += h
		row += 1
	var road_top: float = town_rect.end.y
	for i: int in 14:
		_puddles.append(Vector3(rng.randf_range(-road_width * 0.4, road_width * 0.4),
			road_top + rng.randf_range(80.0, road_length - 60.0), rng.randf_range(12.0, 30.0)))
	queue_redraw()


func _rand_point(rng: RandomNumberGenerator) -> Vector2:
	return Vector2(rng.randf_range(map_rect.position.x, map_rect.end.x),
		rng.randf_range(map_rect.position.y, map_rect.end.y))


func _ellipse(center: Vector2, radius: float, squash: float, color: Color) -> void:
	draw_set_transform(center, 0.0, Vector2(1.0, squash))
	draw_circle(Vector2.ZERO, radius, color)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw() -> void:
	# --- Grama escura ---
	draw_rect(map_rect, GRASS)
	for pt: Vector4 in _patches:
		var c: Color = GRASS_DARK
		if int(pt.w) == 1:
			c = MUD
		elif int(pt.w) == 2:
			c = Color(0.17, 0.21, 0.14)
		_ellipse(Vector2(pt.x, pt.y), pt.z, 0.6, c)
		_ellipse(Vector2(pt.x + pt.z * 0.3, pt.y - pt.z * 0.1), pt.z * 0.6, 0.6, c.darkened(0.08))
	for p: Vector2 in _tufts:
		draw_line(p, p + Vector2(-3, -7), Color(0.2, 0.27, 0.15), 2.0)
		draw_line(p, p + Vector2(3, -8), Color(0.23, 0.3, 0.17), 2.0)
		draw_line(p, p + Vector2(0, -9), Color(0.18, 0.24, 0.13), 1.5)
	for p: Vector2 in _pebbles:
		draw_circle(p, 2.5, Color(0.28, 0.27, 0.27))

	# --- Estrada de lama (sul) ---
	var road: Rect2 = Rect2(-road_width * 0.5, town_rect.end.y - 8.0, road_width, road_length)
	draw_rect(road.grow_individual(14.0, 0.0, 14.0, 0.0), MUD.darkened(0.15))
	draw_rect(road, ROAD)
	for side: float in [-1.0, 1.0]:
		var x: float = side * road_width * 0.22
		draw_line(Vector2(x, road.position.y), Vector2(x, road.end.y), ROAD.darkened(0.3), 6.0)
		var ey: float = road.position.y + 20.0
		while ey < road.end.y:
			_ellipse(Vector2(side * (road_width * 0.5 + 4.0), ey), 7.0, 0.6, Color(0.3, 0.29, 0.28))
			ey += 70.0 + fmod(ey, 23.0)
	for pd: Vector3 in _puddles:
		_ellipse(Vector2(pd.x, pd.y), pd.z, 0.45, Color(0.08, 0.1, 0.14))
		_ellipse(Vector2(pd.x - pd.z * 0.25, pd.y - 2.0), pd.z * 0.4, 0.3, Color(0.3, 0.36, 0.45, 0.5))

	# --- Calçamento da cidade ---
	draw_rect(town_rect, MORTAR)
	for i: int in _stones.size():
		var r: Rect2 = _stones[i]
		var c: Color = COBBLE.lightened(_stone_shade[i]) if _stone_shade[i] > 0.0 else COBBLE.darkened(-_stone_shade[i])
		draw_rect(r, c)
		draw_line(r.position, Vector2(r.end.x, r.position.y), c.lightened(0.12), 1.0)
	# Sombra junto às muralhas
	var t: Rect2 = town_rect
	draw_rect(Rect2(t.position, Vector2(t.size.x, 48)), Color(0, 0, 0, 0.35))
	draw_rect(Rect2(t.position, Vector2(36, t.size.y)), Color(0, 0, 0, 0.3))
	draw_rect(Rect2(Vector2(t.end.x - 36.0, t.position.y), Vector2(36, t.size.y)), Color(0, 0, 0, 0.3))
	# Rua principal (portão -> praça) com lajes maiores
	draw_rect(Rect2(-72, 0, 144, t.end.y), Color(0, 0, 0, 0.12))
	# Praça central em anéis
	draw_circle(Vector2.ZERO, 150.0, MORTAR)
	for ring: int in 5:
		var rad: float = 146.0 - float(ring) * 28.0
		var segs: int = 10 + (4 - ring) * 6
		for k: int in segs:
			var a0: float = TAU * float(k) / float(segs)
			var a1: float = TAU * float(k + 1) / float(segs) - 0.04
			var c: Color = COBBLE.lightened(0.04 * float(ring % 2))
			draw_arc(Vector2.ZERO, rad - 12.0, a0, a1, 6, c, 22.0)
	draw_arc(Vector2.ZERO, 150.0, 0.0, TAU, 64, Color(0.4, 0.33, 0.22), 3.0)
