## MinimapUI.gd
## Minimapa no canto superior direito, em moldura escura ornamentada com "N" no topo.
## Desenha a cidade, a estrada, o jogador (dourado), NPCs (amarelo) e cães (vermelho).
## O botão "+" alterna o zoom. Os limites vêm de GameManager.world_bounds / town_bounds.
class_name MinimapUI
extends Control

@export var view_radius: float = 1400.0  # pixels do mundo mostrados ao redor do jogador
var _zoomed_out: bool = false
var _accum: float = 0.0
var _map_center: Vector2 = Vector2.ZERO
var _map_origin: Vector2 = Vector2.ZERO
var _map_scale: float = 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(180, 150)
	size = custom_minimum_size


func _process(delta: float) -> void:
	_accum += delta
	if _accum >= 0.1: # 10 atualizações por segundo é suficiente
		_accum = 0.0
		queue_redraw()


## Toque/clique no canto "+" alterna o zoom.
func _gui_input(event: InputEvent) -> void:
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		if Rect2(size - Vector2(30, 30), Vector2(30, 30)).has_point(mb.position):
			_zoomed_out = not _zoomed_out
			queue_redraw()
			accept_event()


func _draw() -> void:
	var frame: Rect2 = Rect2(Vector2.ZERO, size)
	DarkUI.draw_frame(self, frame, Color(0.03, 0.03, 0.035, 0.92))
	var inner: Rect2 = frame.grow(-9.0)
	draw_rect(inner, Color(0.06, 0.065, 0.06))

	var player: Player = GameManager.player
	if player != null and is_instance_valid(player):
		var radius: float = view_radius * (2.2 if _zoomed_out else 1.0)
		var center_world: Vector2 = player.global_position
		var scale_k: float = inner.size.y * 0.5 / radius
		_map_center = inner.get_center()
		_map_origin = center_world
		_map_scale = scale_k

		# Área externa
		var world_r: Rect2 = GameManager.world_bounds
		_draw_clipped_rect(inner, Rect2(_to_map(world_r.position), world_r.size * scale_k), Color(0.1, 0.13, 0.09))
		# Estrada ao sul do portão
		var town: Rect2 = GameManager.town_bounds
		var road: Rect2 = Rect2(Vector2(-96, town.end.y), Vector2(192, 2600))
		_draw_clipped_rect(inner, Rect2(_to_map(road.position), road.size * scale_k), Color(0.25, 0.2, 0.14))
		# Cidade
		var town_map: Rect2 = Rect2(_to_map(town.position), town.size * scale_k)
		_draw_clipped_rect(inner, town_map, Color(0.22, 0.21, 0.2))
		var clipped_town: Rect2 = town_map.intersection(inner)
		if clipped_town.has_area():
			draw_rect(clipped_town, Color(0.55, 0.38, 0.2, 0.9), false, 1.0)

		for node: Node in get_tree().get_nodes_in_group("enemies"):
			var e: Node2D = node as Node2D
			if e != null:
				_draw_dot(inner, _to_map(e.global_position), 2.0, Color(0.9, 0.2, 0.15))
		for node: Node in get_tree().get_nodes_in_group("interactable"):
			var npc: NPCShop = node as NPCShop
			if npc != null:
				_draw_dot(inner, _to_map(npc.global_position), 3.0, Color(1.0, 0.85, 0.3))
		# Jogador (seta na direção em que olha)
		var pc: Vector2 = inner.get_center()
		var f: Vector2 = player.facing
		draw_colored_polygon(PackedVector2Array([pc + f * 7.0, pc + f.orthogonal() * 4.0 - f * 3.0,
			pc - f.orthogonal() * 4.0 - f * 3.0]), DarkUI.GOLD)

	# "N" no topo e botão "+".
	var n_pos: Vector2 = Vector2(size.x * 0.5, 0)
	DarkUI.draw_diamond(self, n_pos + Vector2(0, 4), 12.0, DarkUI.BRONZE_DARK)
	DarkUI.draw_diamond(self, n_pos + Vector2(0, 4), 10.0, Color(0.06, 0.05, 0.05))
	DarkUI.draw_text_centered(self, n_pos + Vector2(0, 4), "N", 12, DarkUI.TEXT)
	var plus_c: Vector2 = size - Vector2(15, 15)
	draw_circle(plus_c, 9.0, Color(0.06, 0.05, 0.05))
	draw_arc(plus_c, 9.0, 0.0, TAU, 24, DarkUI.BRONZE, 1.5, true)
	DarkUI.draw_text_centered(self, plus_c, "-" if _zoomed_out else "+", 14, DarkUI.TEXT)


func _draw_clipped_rect(clip: Rect2, r: Rect2, color: Color) -> void:
	var visible_part: Rect2 = r.intersection(clip)
	if visible_part.has_area():
		draw_rect(visible_part, color)


func _draw_dot(clip: Rect2, p: Vector2, radius: float, color: Color) -> void:
	if clip.grow(-radius).has_point(p):
		draw_circle(p, radius, color)


## Converte posição do mundo para posição no minimapa.
func _to_map(world_pos: Vector2) -> Vector2:
	return _map_center + (world_pos - _map_origin) * _map_scale
