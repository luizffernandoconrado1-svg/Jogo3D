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
const WALL_COLOR := Color(0.34, 0.32, 0.34)
## Escuridão global (CanvasModulate). Na cidade é um pouco mais clara.
const TOWN_AMBIENT := Color(0.66, 0.62, 0.7)
const WILD_AMBIENT := Color(0.46, 0.48, 0.58)

var _entities: Node2D
var _darkness: CanvasModulate
var _buildings: Node2D


func _ready() -> void:
	GameManager.ensure_debug_character() # permite rodar esta cena direto (F6)
	get_viewport().physics_object_picking = true # tocar/clicar nos drops
	GameManager.world_bounds = MAP_RECT
	GameManager.town_bounds = Rect2(-TOWN_HALF, -TOWN_HALF, TOWN_HALF * 2.0, TOWN_HALF * 2.0)

	# Iluminação e atmosfera (criados só se não existirem na cena).
	_ensure_lighting()

	_entities = get_node_or_null("Entities") as Node2D
	if _entities == null:
		_entities = Node2D.new()
		_entities.name = "Entities"
		add_child(_entities)
	_entities.y_sort_enabled = true # quem está mais abaixo é desenhado na frente

	if auto_build_missing:
		_ensure_ground()
		_ensure_town()
		_ensure_buildings()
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
# Iluminação / atmosfera
# ===========================================================================
func _ensure_lighting() -> void:
	_darkness = get_node_or_null("Darkness") as CanvasModulate
	if _darkness == null:
		_darkness = CanvasModulate.new()
		_darkness.name = "Darkness"
		_darkness.color = TOWN_AMBIENT
		add_child(_darkness)
	EventBus.safe_zone_changed.connect(_on_safe_zone_changed)

	if get_node_or_null("WorldOverlay") == null:
		var overlay: WorldOverlay = WorldOverlay.new()
		overlay.name = "WorldOverlay"
		add_child(overlay)
	if get_node_or_null("Atmosphere") == null:
		var atmo: AtmosphereLayer = AtmosphereLayer.new()
		atmo.name = "Atmosphere"
		add_child(atmo)


## Cidade um pouco mais clara; lá fora mais escuro (transição suave).
func _on_safe_zone_changed(inside: bool) -> void:
	if _darkness == null:
		return
	var tw: Tween = create_tween()
	tw.tween_property(_darkness, "color", TOWN_AMBIENT if inside else WILD_AMBIENT, 1.2)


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


## Town = Zona Segura (lógica). A parte visual/sólida fica em Entities/Buildings.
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


## Muralhas, torres, casas, postes, tochas e objetos da cidade (com Y-Sort).
func _ensure_buildings() -> void:
	if _entities.get_node_or_null("Buildings") != null or get_node_or_null("Buildings") != null:
		return
	_buildings = Node2D.new()
	_buildings.name = "Buildings"
	_buildings.y_sort_enabled = true
	_entities.add_child(_buildings)

	# --- Muralhas: norte, oeste e leste inteiras; sul dividida para o portão ---
	var t: float = WALL_THICKNESS
	var side: float = TOWN_HALF * 2.0 + t
	_add_wall("WallNorth", Vector2(0, -TOWN_HALF), Vector2(side, t))
	_add_wall("WallWest", Vector2(-TOWN_HALF, 0), Vector2(t, side))
	_add_wall("WallEast", Vector2(TOWN_HALF, 0), Vector2(t, side))
	var seg: float = (TOWN_HALF * 2.0 - GATE_WIDTH) * 0.5
	var seg_x: float = GATE_WIDTH * 0.5 + seg * 0.5
	_add_wall("WallSouthL", Vector2(-seg_x, TOWN_HALF), Vector2(seg, t))
	_add_wall("WallSouthR", Vector2(seg_x, TOWN_HALF), Vector2(seg, t))
	for sx: float in [-1.0, 1.0]:
		var tower: StoneWall = _add_wall("GateTower", Vector2(sx * (GATE_WIDTH * 0.5 + 24.0), TOWN_HALF + 4.0), Vector2(64, 48))
		tower.wall_height = 104.0
		tower.is_tower = true
		tower.stone_color = Color(0.3, 0.28, 0.3)
		# Tochas nos dois lados do portão (face externa) e braseiros do lado de dentro.
		_add_light(TorchLight.Kind.WALL_TORCH, Vector2(sx * (GATE_WIDTH * 0.5 + 24.0), TOWN_HALF + 29.0), 1.1, 2.8)
		_add_light(TorchLight.Kind.BRAZIER, Vector2(sx * 200.0, TOWN_HALF - 70.0), 1.0, 3.2)
	for x: float in [-440.0, 440.0]:
		_add_light(TorchLight.Kind.WALL_TORCH, Vector2(x, TOWN_HALF + 17.0), 0.9, 2.4)   # muralha sul (fora)
	for x: float in [-200.0, 200.0]:
		_add_light(TorchLight.Kind.WALL_TORCH, Vector2(x, -TOWN_HALF + 17.0), 0.9, 2.4)  # muralha norte (dentro)

	# --- Casas (atrás dos NPCs) ---
	# [posição, tamanho, placa, cor do telhado, janelas, altura]
	var houses: Array = [
		[Vector2(-384, -462), Vector2(210, 60), "POÇÕES", Color(0.3, 0.1, 0.12), 2, 92.0],
		[Vector2(384, -462), Vector2(210, 60), "FERREIRO", Color(0.16, 0.16, 0.2), 2, 92.0],
		[Vector2(0, -478), Vector2(230, 70), "", Color(0.22, 0.12, 0.08), 3, 112.0],
		[Vector2(-384, 108), Vector2(210, 60), "ARMADURAS", Color(0.12, 0.16, 0.26), 2, 92.0],
		[Vector2(384, 108), Vector2(210, 60), "ARMAS", Color(0.28, 0.14, 0.08), 2, 92.0],
		[Vector2(-548, -150), Vector2(150, 56), "", Color(0.2, 0.12, 0.1), 1, 84.0],
		[Vector2(548, -150), Vector2(150, 56), "", Color(0.2, 0.12, 0.1), 1, 84.0],
		[Vector2(-548, 430), Vector2(150, 56), "", Color(0.24, 0.13, 0.1), 2, 84.0],
		[Vector2(548, 430), Vector2(150, 56), "", Color(0.24, 0.13, 0.1), 2, 84.0],
	]
	var hi: int = 0
	for d: Array in houses:
		var h: House = House.new()
		h.name = "House%d" % hi
		h.position = d[0]
		h.house_size = d[1]
		h.sign_text = d[2]
		h.roof_color = d[3]
		h.windows = d[4]
		h.wall_height = d[5]
		h.has_chimney = hi % 2 == 0
		_buildings.add_child(h)
		hi += 1

	# --- Praça: poço central e postes de luz ---
	_add_prop(Prop.Kind.WELL, Vector2(0, 8))
	for p: Vector2 in [Vector2(-190, -190), Vector2(190, -190), Vector2(-190, 190), Vector2(190, 190),
			Vector2(-110, 420), Vector2(110, 420)]:
		_add_light(TorchLight.Kind.LAMP_POST, p, 1.0, 3.0)
	# Forja do ferreiro
	_add_light(TorchLight.Kind.BRAZIER, Vector2(478, -410), 1.2, 2.6)

	# --- Objetos ---
	var props: Array = [
		[Prop.Kind.CRATE, Vector2(-262, -400)], [Prop.Kind.BARREL, Vector2(-244, -372)],
		[Prop.Kind.BARREL, Vector2(268, -396)], [Prop.Kind.BARREL, Vector2(286, -372)],
		[Prop.Kind.CRATE, Vector2(-264, 168)], [Prop.Kind.CRATE, Vector2(-250, 196)],
		[Prop.Kind.BARREL, Vector2(266, 176)], [Prop.Kind.CART, Vector2(250, 330)],
		[Prop.Kind.BARREL, Vector2(-560, 250)], [Prop.Kind.CRATE, Vector2(-530, 268)],
		[Prop.Kind.BUSH, Vector2(-120, -330)], [Prop.Kind.BUSH, Vector2(120, -330)],
	]
	for d: Array in props:
		_add_prop(d[0], d[1])
	var sign_post: Prop = _add_prop(Prop.Kind.SIGNPOST, Vector2(176, TOWN_HALF + 110.0))
	sign_post.sign_text = "Caça Lv1-10"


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


## Área externa: pinheiros escuros, árvores mortas, rochas, arbustos, cemitério,
## ruínas, postes ao longo da estrada e braseiros de acampamento.
func _ensure_decoration() -> void:
	if _entities.get_node_or_null("Decoration") != null or get_node_or_null("Decoration") != null:
		return
	var deco: Node2D = Node2D.new()
	deco.name = "Decoration"
	deco.y_sort_enabled = true
	_entities.add_child(deco)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 12345 # mapa sempre igual
	var town_area: Rect2 = Rect2(-TOWN_HALF, -TOWN_HALF, TOWN_HALF * 2.0, TOWN_HALF * 2.0).grow(160.0)
	var graveyard: Vector2 = Vector2(-1700, 1900)
	# Composição: bosques fechados (pinheiros) separados por clareiras de caça,
	# em vez de objetos espalhados ao acaso. As clareiras ficam em volta dos spawners.
	var clearings: Array[Vector2] = [Vector2(0, 1150), Vector2(-700, 1350), Vector2(700, 1350),
		Vector2(0, 2560), Vector2(-1120, 3200), Vector2(1120, 3840)]
	var groves: Array[Vector2] = [
		Vector2(-1500, 900), Vector2(1500, 900), Vector2(-2400, 1600), Vector2(2300, 1500),
		Vector2(-1300, -1200), Vector2(1300, -1200), Vector2(0, -1450), Vector2(-2600, -400),
		Vector2(2600, -500), Vector2(-500, 2050), Vector2(600, 2150), Vector2(-2100, 2900),
		Vector2(2200, 2800), Vector2(-300, 3650), Vector2(400, 4300), Vector2(-1700, 4300),
		Vector2(2000, 4500), Vector2(-3000, 3600), Vector2(3000, 3400), Vector2(-1000, 5200),
		Vector2(1300, 5200),
	]
	for g: Vector2 in groves:
		var trees: int = rng.randi_range(7, 12)
		for i: int in trees:
			var p: Vector2 = g + Vector2(rng.randf_range(-260.0, 260.0), rng.randf_range(-170.0, 170.0))
			if not _free_spot(p, town_area, graveyard, clearings):
				continue
			var tree: Prop = Prop.new()
			tree.kind = Prop.Kind.DEAD_TREE if rng.randf() < 0.15 else Prop.Kind.PINE
			tree.position = p
			tree.prop_scale = rng.randf_range(0.95, 1.4)
			deco.add_child(tree)
		# Borda do bosque: arbustos e pedras.
		for i: int in 4:
			var p2: Vector2 = g + Vector2(rng.randf_range(-320.0, 320.0), rng.randf_range(120.0, 230.0))
			if not _free_spot(p2, town_area, graveyard, clearings):
				continue
			var small: Prop = Prop.new()
			small.kind = Prop.Kind.ROCK if i % 2 == 0 else Prop.Kind.BUSH
			small.position = p2
			small.prop_scale = rng.randf_range(0.8, 1.1)
			deco.add_child(small)
	# Fileira de pinheiros fechando o lado de fora das muralhas (moldura da cidade).
	var x: float = -TOWN_HALF - 120.0
	while x <= TOWN_HALF + 120.0:
		for y_edge: float in [-TOWN_HALF - 130.0]:
			var pine: Prop = Prop.new()
			pine.kind = Prop.Kind.PINE
			pine.position = Vector2(x + rng.randf_range(-20.0, 20.0), y_edge + rng.randf_range(-30.0, 30.0))
			pine.prop_scale = rng.randf_range(1.1, 1.4)
			deco.add_child(pine)
		x += 110.0

	# Cemitério com velas
	for gx: int in 4:
		for gy: int in 3:
			var gp: Vector2 = graveyard + Vector2(float(gx) * 70.0 - 105.0, float(gy) * 64.0 - 64.0)
			var grave: Prop = Prop.new()
			grave.kind = Prop.Kind.GRAVE
			grave.position = gp + Vector2(rng.randf_range(-8.0, 8.0), rng.randf_range(-6.0, 6.0))
			deco.add_child(grave)
	for cp: Vector2 in [graveyard + Vector2(-140, 40), graveyard + Vector2(130, -50), graveyard + Vector2(0, 110)]:
		var candle: TorchLight = TorchLight.new()
		candle.kind = TorchLight.Kind.CANDLE
		candle.light_color = Color(0.75, 0.85, 1.0)
		candle.light_scale = 1.8
		candle.light_energy = 0.8
		candle.position = cp
		deco.add_child(candle)
	for fx: int in 5:
		var fence: Prop = Prop.new()
		fence.kind = Prop.Kind.FENCE
		fence.position = graveyard + Vector2(float(fx) * 68.0 - 136.0, 150.0)
		deco.add_child(fence)

	# Ruínas de muralha
	for r: Array in [[Vector2(1400, 1500), Vector2(180, 28)], [Vector2(1520, 1620), Vector2(28, 140)],
			[Vector2(-900, 2600), Vector2(140, 28)]]:
		var ruin: StoneWall = StoneWall.new()
		ruin.wall_size = r[1]
		ruin.position = r[0]
		ruin.wall_height = 40.0
		ruin.crenellations = false
		ruin.stone_color = Color(0.27, 0.27, 0.28)
		deco.add_child(ruin)

	# Postes ao longo da estrada e braseiros de acampamento
	var y: float = TOWN_HALF + 300.0
	while y < TOWN_HALF + 2600.0:
		for sx: float in [-1.0, 1.0]:
			var lamp: TorchLight = TorchLight.new()
			lamp.kind = TorchLight.Kind.LAMP_POST
			lamp.light_scale = 2.6
			lamp.light_energy = 0.85
			lamp.position = Vector2(sx * 130.0, y + (0.0 if sx < 0.0 else 120.0))
			deco.add_child(lamp)
		y += 600.0
	for bp: Vector2 in [Vector2(260, 2470), Vector2(-900, 3150), Vector2(1300, 3760)]:
		var brazier: TorchLight = TorchLight.new()
		brazier.kind = TorchLight.Kind.BRAZIER
		brazier.light_scale = 3.4
		brazier.position = bp
		deco.add_child(brazier)


# ===========================================================================
# Utilitários
# ===========================================================================
## Ponto livre para decoração: fora da cidade, da estrada, do cemitério e das clareiras.
func _free_spot(p: Vector2, town_area: Rect2, graveyard: Vector2, clearings: Array[Vector2]) -> bool:
	if not MAP_RECT.grow(-64.0).has_point(p) or town_area.has_point(p):
		return false
	if absf(p.x) < 230.0 and p.y > 0.0:
		return false
	if p.distance_to(graveyard) < 280.0:
		return false
	for c: Vector2 in clearings:
		if p.distance_to(c) < 360.0:
			return false
	return true


func _add_wall(node_name: String, center: Vector2, wall_size: Vector2) -> StoneWall:
	var w: StoneWall = StoneWall.new()
	w.name = node_name
	w.position = center
	w.wall_size = wall_size
	w.stone_color = WALL_COLOR
	_buildings.add_child(w)
	return w


func _add_light(kind: TorchLight.Kind, pos: Vector2, energy: float, scale_value: float) -> TorchLight:
	var l: TorchLight = TorchLight.new()
	l.kind = kind
	l.position = pos
	l.light_energy = energy
	l.light_scale = scale_value
	_buildings.add_child(l)
	return l


func _add_prop(kind: Prop.Kind, pos: Vector2) -> Prop:
	var p: Prop = Prop.new()
	p.kind = kind
	p.position = pos
	_buildings.add_child(p)
	return p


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
