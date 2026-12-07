## MainWorld.gd
## Script raiz do "Mundo 1" em 2D (top-down): Cidade (Zona Segura) + Arredores (Zona de Caça Lv 1–10).
##
## Funciona de dois jeitos:
##  1. Protótipo instantâneo: com `auto_build_missing = true`, tudo que NÃO existir na cena
##     (chão, muralhas, SafeZone, NPCs, spawners, árvores, jogador, HUD) é criado por código.
##  2. Mapa feito no editor: monte os nós com os MESMOS NOMES (docs/MONTAGEM_MAINWORLD.md)
##     e o script só faz as conexões.
##
## IMPORTANTE: este script NÃO é @tool e nunca altera a posição de nós que já existem na
## cena. Ele só cria e posiciona os nós que estão faltando.
extends Node2D

@export var auto_build_missing: bool = true
@export var player_scene: PackedScene = preload("res://scenes/player/Player.tscn")
@export var npc_scene: PackedScene = preload("res://scenes/npcs/NPCShop.tscn")

const TOWN_HALF := 640.0          # cidade = quadrado de 1280 x 1280 px centrado na origem
const GATE_WIDTH := 256.0         # abertura do portão na muralha sul (+Y)
const WALL_THICKNESS := 32.0
const MAP_RECT := Rect2(-3840, -1920, 7680, 7680)
const WALL_COLOR := Color(0.5, 0.45, 0.4)

var _entities: Node2D


func _ready() -> void:
	GameManager.ensure_debug_character() # permite rodar esta cena direto (F6)
	get_viewport().physics_object_picking = true # tocar/clicar nos drops

	_entities = get_node_or_null("Entities") as Node2D
	if _entities == null:
		_entities = Node2D.new()
		_entities.name = "Entities"
		add_child(_entities)
	_entities.y_sort_enabled = true # quem está mais abaixo é desenhado na frente

	if auto_build_missing:
		_ensure_ground()
		_ensure_town()
		_ensure_map_bounds()
		_ensure_npcs()
		_ensure_spawners()
		_ensure_decoration()
	# Entidades (jogador, NPCs, cães) desenhadas por cima do chão e das muralhas.
	move_child(_entities, get_child_count() - 1)

	var spawn: Marker2D = get_node_or_null("PlayerSpawn") as Marker2D
	if spawn == null:
		spawn = Marker2D.new()
		spawn.name = "PlayerSpawn"
		spawn.position = Vector2(0, 160)
		add_child(spawn)
	GameManager.respawn_position = spawn.global_position

	var player: Player = _find_player()
	if player == null:
		player = player_scene.instantiate() as Player
		player.name = "Player"
		player.position = spawn.global_position - _entities.global_position
		_entities.add_child(player)
	player.set_camera_limits(MAP_RECT)

	var hud: GameHUD = get_node_or_null("HUD") as GameHUD
	if hud == null:
		hud = GameHUD.new()
		hud.name = "HUD"
		add_child(hud)
	hud.bind_player(player)

	QuestManager.start_current()
	EventBus.message("Bem-vindo à cidade, %s!" % GameManager.nickname, Color.GOLD)


## Aceita o Player direto em MainWorld ou dentro de Entities.
func _find_player() -> Player:
	var p: Player = _entities.get_node_or_null("Player") as Player
	if p == null:
		p = get_node_or_null("Player") as Player
	return p


# ===========================================================================
# Construção automática do protótipo (só o que estiver faltando)
# ===========================================================================
func _ensure_ground() -> void:
	if get_node_or_null("Ground") != null:
		return
	var ground: WorldGround = WorldGround.new()
	ground.name = "Ground"
	ground.map_rect = MAP_RECT
	ground.town_rect = Rect2(-TOWN_HALF, -TOWN_HALF, TOWN_HALF * 2.0, TOWN_HALF * 2.0)
	add_child(ground)
	move_child(ground, 0)


func _ensure_town() -> void:
	if get_node_or_null("Town") != null:
		return
	var town: Node2D = Node2D.new()
	town.name = "Town"
	add_child(town)

	var zone: SafeZone = SafeZone.new()
	zone.name = "TownSafeZone"
	zone.size = Vector2(TOWN_HALF * 2.0, TOWN_HALF * 2.0)
	zone.zone_name = "Cidade de Partida"
	town.add_child(zone)

	# Muralhas: norte, oeste e leste inteiras; sul dividida para formar o portão.
	var t: float = WALL_THICKNESS
	var side: float = TOWN_HALF * 2.0 + t
	town.add_child(_wall("WallNorth", Vector2(0, -TOWN_HALF), Vector2(side, t)))
	town.add_child(_wall("WallWest", Vector2(-TOWN_HALF, 0), Vector2(t, side)))
	town.add_child(_wall("WallEast", Vector2(TOWN_HALF, 0), Vector2(t, side)))
	var seg: float = (TOWN_HALF * 2.0 - GATE_WIDTH) * 0.5
	var seg_x: float = GATE_WIDTH * 0.5 + seg * 0.5
	town.add_child(_wall("WallSouthL", Vector2(-seg_x, TOWN_HALF), Vector2(seg, t)))
	town.add_child(_wall("WallSouthR", Vector2(seg_x, TOWN_HALF), Vector2(seg, t)))
	for x: float in [-GATE_WIDTH * 0.5 - 24.0, GATE_WIDTH * 0.5 + 24.0]:
		town.add_child(_wall("GateTower", Vector2(x, TOWN_HALF), Vector2(48, 56), Color(0.42, 0.38, 0.34)))

	var sign_label: Label = Label.new()
	sign_label.name = "GateSign"
	sign_label.text = "Portões da Cidade\n▼ Zona de Caça ▼"
	sign_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sign_label.size = Vector2(320, 50)
	sign_label.position = Vector2(-160, TOWN_HALF - 90.0)
	sign_label.add_theme_font_size_override("font_size", 18)
	sign_label.add_theme_color_override("font_outline_color", Color.BLACK)
	sign_label.add_theme_constant_override("outline_size", 5)
	town.add_child(sign_label)


## Paredes invisíveis nas bordas do mapa.
func _ensure_map_bounds() -> void:
	if get_node_or_null("MapBounds") != null:
		return
	var bounds: Node2D = Node2D.new()
	bounds.name = "MapBounds"
	add_child(bounds)
	var c: Vector2 = MAP_RECT.get_center()
	var w: float = MAP_RECT.size.x
	var h: float = MAP_RECT.size.y
	bounds.add_child(_wall("BoundTop", Vector2(c.x, MAP_RECT.position.y), Vector2(w, 32), Color.TRANSPARENT))
	bounds.add_child(_wall("BoundBottom", Vector2(c.x, MAP_RECT.end.y), Vector2(w, 32), Color.TRANSPARENT))
	bounds.add_child(_wall("BoundLeft", Vector2(MAP_RECT.position.x, c.y), Vector2(32, h), Color.TRANSPARENT))
	bounds.add_child(_wall("BoundRight", Vector2(MAP_RECT.end.x, c.y), Vector2(32, h), Color.TRANSPARENT))


func _ensure_npcs() -> void:
	if _entities.get_node_or_null("NPCs") != null or get_node_or_null("NPCs") != null:
		return
	var npcs: Node2D = Node2D.new()
	npcs.name = "NPCs"
	npcs.y_sort_enabled = true
	_entities.add_child(npcs)
	# [id, nome, tipo, posição, saudação]
	var defs: Array = [
		["npc_general", "Vendedora Geral", Enums.ShopType.GENERAL, Vector2(-384, -384),
			"Poções fresquinhas! Não saia da cidade sem elas."],
		["npc_blacksmith", "Ferreiro", Enums.ShopType.BLACKSMITH, Vector2(384, -384),
			"Posso deixar seu equipamento mais forte... se a sorte ajudar. +1 até +9!"],
		["npc_armor", "Mercador de Armaduras", Enums.ShopType.ARMOR, Vector2(-384, 192),
			"Armaduras, elmos, calças, luvas, botas e escudos para todas as classes."],
		["npc_weapon", "Mercador de Armas", Enums.ShopType.WEAPON, Vector2(384, 192),
			"Espadas, cajados, arcos e leques. Escolha a arma da sua classe!"],
	]
	for d: Array in defs:
		var npc: NPCShop = npc_scene.instantiate() as NPCShop
		var id: String = d[0]
		npc.name = id.to_pascal_case()
		npc.npc_id = id
		npc.npc_name = d[1]
		npc.shop_type = d[2]
		npc.greeting = d[4]
		npc.position = d[3]
		npcs.add_child(npc)


func _ensure_spawners() -> void:
	if _entities.get_node_or_null("Spawners") != null or get_node_or_null("Spawners") != null:
		return
	var root: Node2D = Node2D.new()
	root.name = "Spawners"
	root.y_sort_enabled = true
	_entities.add_child(root)
	# [tipo, posição, quantidade, raio, nível mín, nível máx]
	var defs: Array = [
		[EnemyDog.DogType.WILD_DOG, Vector2(0, 1150), 4, 220.0, 1, 2],
		[EnemyDog.DogType.WILD_DOG, Vector2(-700, 1350), 4, 220.0, 1, 3],
		[EnemyDog.DogType.WILD_DOG, Vector2(700, 1350), 4, 220.0, 2, 3],
		[EnemyDog.DogType.ALPHA_WOLF, Vector2(0, 2560), 3, 300.0, 4, 6],
		[EnemyDog.DogType.ALPHA_WOLF, Vector2(-1120, 3200), 3, 300.0, 5, 8],
		[EnemyDog.DogType.ALPHA_WOLF, Vector2(1120, 3840), 3, 300.0, 7, 10],
	]
	var i: int = 0
	for d: Array in defs:
		var sp: EnemySpawner = EnemySpawner.new()
		sp.name = "Spawner%d" % i
		sp.dog_type = d[0]
		sp.position = d[1]
		sp.max_alive = d[2]
		sp.spawn_radius = d[3]
		sp.min_level = d[4]
		sp.max_level = d[5]
		root.add_child(sp)
		i += 1


func _ensure_decoration() -> void:
	if _entities.get_node_or_null("Decoration") != null or get_node_or_null("Decoration") != null:
		return
	var deco: Node2D = Node2D.new()
	deco.name = "Decoration"
	deco.y_sort_enabled = true
	_entities.add_child(deco)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 12345 # mapa sempre igual
	var placed: int = 0
	var town_area: Rect2 = Rect2(-TOWN_HALF, -TOWN_HALF, TOWN_HALF * 2.0, TOWN_HALF * 2.0).grow(120.0)
	while placed < 70:
		var p: Vector2 = Vector2(
			rng.randf_range(MAP_RECT.position.x + 64.0, MAP_RECT.end.x - 64.0),
			rng.randf_range(MAP_RECT.position.y + 64.0, MAP_RECT.end.y - 64.0))
		if town_area.has_point(p) or absf(p.x) < 160.0:
			continue # fora da cidade e longe da estrada
		deco.add_child(_make_tree(p, rng.randf_range(0.8, 1.4)))
		placed += 1


# ===========================================================================
# Utilitários
# ===========================================================================
## Bloco estático retangular (camada World), centrado em `center`.
func _wall(node_name: String, center: Vector2, wall_size: Vector2, color: Color = WALL_COLOR) -> StaticBody2D:
	var body: StaticBody2D = StaticBody2D.new()
	body.name = node_name
	body.collision_layer = Enums.LAYER_WORLD
	body.collision_mask = 0
	body.position = center
	var cs: CollisionShape2D = CollisionShape2D.new()
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = wall_size
	cs.shape = shape
	body.add_child(cs)
	if color.a > 0.0:
		var rect: ColorRect = ColorRect.new()
		rect.color = color
		rect.size = wall_size
		rect.position = -wall_size * 0.5
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.add_child(rect)
		var top: ColorRect = ColorRect.new() # faixa clara: dá noção de altura
		top.color = color.lightened(0.2)
		top.size = Vector2(wall_size.x, minf(8.0, wall_size.y))
		top.position = -wall_size * 0.5
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.add_child(top)
	return body


func _make_tree(pos: Vector2, s: float) -> StaticBody2D:
	var tree: StaticBody2D = StaticBody2D.new()
	tree.name = "Tree"
	tree.collision_layer = Enums.LAYER_WORLD
	tree.collision_mask = 0
	tree.position = pos
	var cs: CollisionShape2D = CollisionShape2D.new()
	var circle: CircleShape2D = CircleShape2D.new()
	circle.radius = 12.0 * s
	cs.shape = circle
	tree.add_child(cs)
	tree.add_child(_circle_polygon(Vector2(0, 2), 22.0 * s, Color(0, 0, 0, 0.25)))  # sombra
	var trunk: Polygon2D = Polygon2D.new()
	trunk.color = Color(0.4, 0.28, 0.15)
	trunk.polygon = PackedVector2Array([
		Vector2(-6, 0) * s, Vector2(6, 0) * s, Vector2(5, -40) * s, Vector2(-5, -40) * s])
	tree.add_child(trunk)
	tree.add_child(_circle_polygon(Vector2(0, -62) * s, 30.0 * s, Color(0.2, 0.45, 0.18)))
	tree.add_child(_circle_polygon(Vector2(-10, -70) * s, 16.0 * s, Color(0.26, 0.52, 0.22)))
	return tree


func _circle_polygon(center: Vector2, radius: float, color: Color) -> Polygon2D:
	var poly: Polygon2D = Polygon2D.new()
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in 20:
		pts.append(center + Vector2.from_angle(TAU * float(i) / 20.0) * radius)
	poly.polygon = pts
	poly.color = color
	return poly
