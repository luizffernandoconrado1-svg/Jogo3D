## MainWorld.gd
## Script raiz do mapa "Mundo 1": Cidade (Zona Segura) + Arredores (Zona de Caça Lv 1–10).
##
## Funciona de dois jeitos:
##  1. Protótipo instantâneo: com `auto_build_missing = true`, tudo que NÃO existir na cena
##     (chão, luz, muralhas, SafeZone, NPCs, spawners, jogador, câmera, HUD) é criado por código.
##  2. Mapa feito no editor: monte os nós com os MESMOS NOMES (ver docs/MONTAGEM_MAINWORLD.md)
##     e o script apenas faz as conexões. Você pode misturar: só o que faltar é gerado.
extends Node3D

@export var auto_build_missing: bool = true
@export var player_scene: PackedScene = preload("res://scenes/player/Player.tscn")
@export var npc_scene: PackedScene = preload("res://scenes/npcs/NPCShop.tscn")

const TOWN_HALF := 20.0       # cidade = quadrado de 40 x 40 m centrado na origem
const GATE_WIDTH := 8.0       # abertura do portão (muralha sul, +Z)
const GROUND_SIZE := 240.0
const GROUND_CENTER := Vector3(0, 0, 60)


func _ready() -> void:
	GameManager.ensure_debug_character() # permite rodar esta cena direto (F6)
	get_viewport().physics_object_picking = true # tocar/clicar nos drops

	if auto_build_missing:
		_ensure_environment()
		_ensure_ground()
		_ensure_town()
		_ensure_npcs()
		_ensure_spawners()
		_ensure_decoration()

	var spawn := get_node_or_null("PlayerSpawn") as Marker3D
	if spawn == null:
		spawn = Marker3D.new()
		spawn.name = "PlayerSpawn"
		spawn.position = Vector3(0, 0.2, 4)
		add_child(spawn)
	GameManager.respawn_position = spawn.global_position

	var player := get_node_or_null("Player") as Player
	if player == null:
		player = player_scene.instantiate() as Player
		player.name = "Player"
		player.position = spawn.position
		add_child(player)

	var cam := get_node_or_null("OrbitCamera") as OrbitCamera
	if cam == null:
		cam = OrbitCamera.new()
		cam.name = "OrbitCamera"
		add_child(cam)
	cam.set_target(player)

	var hud := get_node_or_null("HUD") as GameHUD
	if hud == null:
		hud = GameHUD.new()
		hud.name = "HUD"
		add_child(hud)
	hud.bind_player(player)
	hud.controls.camera_drag.connect(cam.apply_drag)

	QuestManager.start_current()
	EventBus.message("Bem-vindo à cidade, %s!" % GameManager.nickname, Color.GOLD)


# ===========================================================================
# Construção automática do protótipo
# ===========================================================================
func _ensure_environment() -> void:
	if get_node_or_null("WorldEnvironment") == null:
		var we := WorldEnvironment.new()
		we.name = "WorldEnvironment"
		var env := Environment.new()
		var sky := Sky.new()
		var sky_mat := ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = Color(0.35, 0.55, 0.85)
		sky_mat.sky_horizon_color = Color(0.75, 0.8, 0.85)
		sky_mat.ground_horizon_color = Color(0.6, 0.6, 0.55)
		sky.sky_material = sky_mat
		env.background_mode = Environment.BG_SKY
		env.sky = sky
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = 0.8
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.fog_enabled = true
		env.fog_density = 0.004
		env.fog_light_color = Color(0.75, 0.8, 0.85)
		we.environment = env
		add_child(we)
	if get_node_or_null("Sun") == null:
		var sun := DirectionalLight3D.new()
		sun.name = "Sun"
		sun.rotation_degrees = Vector3(-50, -35, 0)
		sun.shadow_enabled = true
		sun.directional_shadow_max_distance = 60.0
		add_child(sun)


func _ensure_ground() -> void:
	if get_node_or_null("Ground") != null:
		return
	var ground := _static_box("Ground", Vector3(GROUND_SIZE, 1, GROUND_SIZE),
		GROUND_CENTER + Vector3(0, -0.5, 0), Color(0.33, 0.52, 0.25))
	add_child(ground)
	# Bordas invisíveis do mapa.
	var h := GROUND_SIZE * 0.5
	var walls := [
		[Vector3(GROUND_SIZE, 10, 1), GROUND_CENTER + Vector3(0, 5, -h)],
		[Vector3(GROUND_SIZE, 10, 1), GROUND_CENTER + Vector3(0, 5, h)],
		[Vector3(1, 10, GROUND_SIZE), GROUND_CENTER + Vector3(-h, 5, 0)],
		[Vector3(1, 10, GROUND_SIZE), GROUND_CENTER + Vector3(h, 5, 0)],
	]
	for w in walls:
		var b := _static_box("Boundary", w[0], w[1], Color.WHITE, false)
		ground.add_child(b)
		b.global_position = w[1]


func _ensure_town() -> void:
	if get_node_or_null("Town") != null:
		return
	var town := Node3D.new()
	town.name = "Town"
	add_child(town)

	# Piso de pedra da cidade (apenas visual).
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(TOWN_HALF * 2.0, TOWN_HALF * 2.0)
	floor_mesh.mesh = plane
	floor_mesh.position.y = 0.02
	floor_mesh.material_override = _mat(Color(0.55, 0.52, 0.48))
	town.add_child(floor_mesh)

	# Zona segura.
	var zone := SafeZone.new()
	zone.name = "TownSafeZone"
	zone.size = Vector3(TOWN_HALF * 2.0, 10.0, TOWN_HALF * 2.0)
	zone.zone_name = "Cidade de Partida"
	town.add_child(zone)

	# Muralhas (norte, leste, oeste inteiras; sul com portão).
	var wall_h := 4.0
	var t := 1.0
	var side := TOWN_HALF * 2.0 + t
	town.add_child(_static_box("WallNorth", Vector3(side, wall_h, t), Vector3(0, wall_h * 0.5, -TOWN_HALF), Color(0.5, 0.45, 0.4)))
	town.add_child(_static_box("WallWest", Vector3(t, wall_h, side), Vector3(-TOWN_HALF, wall_h * 0.5, 0), Color(0.5, 0.45, 0.4)))
	town.add_child(_static_box("WallEast", Vector3(t, wall_h, side), Vector3(TOWN_HALF, wall_h * 0.5, 0), Color(0.5, 0.45, 0.4)))
	var seg := (TOWN_HALF * 2.0 - GATE_WIDTH) * 0.5
	var seg_x := GATE_WIDTH * 0.5 + seg * 0.5
	town.add_child(_static_box("WallSouthL", Vector3(seg, wall_h, t), Vector3(-seg_x, wall_h * 0.5, TOWN_HALF), Color(0.5, 0.45, 0.4)))
	town.add_child(_static_box("WallSouthR", Vector3(seg, wall_h, t), Vector3(seg_x, wall_h * 0.5, TOWN_HALF), Color(0.5, 0.45, 0.4)))
	# Torres do portão.
	for x: float in [-GATE_WIDTH * 0.5 - 0.75, GATE_WIDTH * 0.5 + 0.75]:
		town.add_child(_static_box("GateTower", Vector3(1.5, 6, 1.5), Vector3(x, 3, TOWN_HALF), Color(0.42, 0.38, 0.34)))

	var sign_label := Label3D.new()
	sign_label.text = "Portões da Cidade\n▼ Zona de Caça ▼"
	sign_label.font_size = 64
	sign_label.outline_size = 12
	sign_label.pixel_size = 0.01
	sign_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_label.position = Vector3(0, 7, TOWN_HALF)
	town.add_child(sign_label)


func _ensure_npcs() -> void:
	if get_node_or_null("NPCs") != null:
		return
	var npcs := Node3D.new()
	npcs.name = "NPCs"
	add_child(npcs)
	# [id, nome, tipo, posição, saudação]
	var defs := [
		["npc_general", "Vendedora Geral", Enums.ShopType.GENERAL, Vector3(-12, 0, -12),
			"Poções fresquinhas! Não saia da cidade sem elas."],
		["npc_blacksmith", "Ferreiro", Enums.ShopType.BLACKSMITH, Vector3(12, 0, -12),
			"Posso deixar seu equipamento mais forte... se a sorte ajudar. +1 até +9!"],
		["npc_armor", "Mercador de Armaduras", Enums.ShopType.ARMOR, Vector3(-12, 0, 6),
			"Armaduras, elmos, calças, luvas, botas e escudos para todas as classes."],
		["npc_weapon", "Mercador de Armas", Enums.ShopType.WEAPON, Vector3(12, 0, 6),
			"Espadas, cajados, arcos e leques. Escolha a arma da sua classe!"],
	]
	for d in defs:
		var npc := npc_scene.instantiate() as NPCShop
		npc.name = String(d[0]).to_pascal_case()
		npc.npc_id = d[0]
		npc.npc_name = d[1]
		npc.shop_type = d[2]
		npc.greeting = d[4]
		var pos: Vector3 = d[3]
		npc.position = pos
		# Vira o balcão (+Z do NPC) para o centro da cidade.
		npc.rotation.y = atan2(-pos.x, -pos.z)
		npcs.add_child(npc)


func _ensure_spawners() -> void:
	if get_node_or_null("Spawners") != null:
		return
	var root := Node3D.new()
	root.name = "Spawners"
	add_child(root)
	# [tipo, posição, quantidade, raio, nível mín, nível máx]
	var defs := [
		[EnemyDog.DogType.WILD_DOG, Vector3(0, 0, 36), 4, 8.0, 1, 2],
		[EnemyDog.DogType.WILD_DOG, Vector3(-22, 0, 42), 4, 8.0, 1, 3],
		[EnemyDog.DogType.WILD_DOG, Vector3(22, 0, 42), 4, 8.0, 2, 3],
		[EnemyDog.DogType.ALPHA_WOLF, Vector3(0, 0, 80), 3, 10.0, 4, 6],
		[EnemyDog.DogType.ALPHA_WOLF, Vector3(-35, 0, 100), 3, 10.0, 5, 8],
		[EnemyDog.DogType.ALPHA_WOLF, Vector3(35, 0, 120), 3, 10.0, 7, 10],
	]
	var i := 0
	for d in defs:
		var sp := EnemySpawner.new()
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
	if get_node_or_null("Decoration") != null:
		return
	var deco := Node3D.new()
	deco.name = "Decoration"
	add_child(deco)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345 # mapa sempre igual
	var placed := 0
	while placed < 45:
		var p := Vector3(rng.randf_range(-110, 110), 0, rng.randf_range(-50, 170))
		# Fora da cidade e longe do caminho central.
		if absf(p.x) < TOWN_HALF + 4 and p.z < TOWN_HALF + 4:
			continue
		if absf(p.x) < 5:
			continue
		deco.add_child(_make_tree(p, rng.randf_range(0.8, 1.5)))
		placed += 1


# ===========================================================================
# Utilitários
# ===========================================================================
func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	return m


## Caixa estática com colisão (camada World) e malha opcional.
func _static_box(node_name: String, box_size: Vector3, pos: Vector3, color: Color, visible_mesh: bool = true) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = Enums.LAYER_WORLD
	body.collision_mask = 0
	body.position = pos
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box_size
	cs.shape = shape
	body.add_child(cs)
	if visible_mesh:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = box_size
		mi.mesh = box
		mi.material_override = _mat(color)
		body.add_child(mi)
	return body


func _make_tree(pos: Vector3, s: float) -> StaticBody3D:
	var tree := StaticBody3D.new()
	tree.name = "Tree"
	tree.collision_layer = Enums.LAYER_WORLD
	tree.collision_mask = 0
	tree.position = pos
	tree.scale = Vector3.ONE * s
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.35
	cyl.height = 3.0
	cs.shape = cyl
	cs.position.y = 1.5
	tree.add_child(cs)
	var trunk := MeshInstance3D.new()
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.25
	trunk_mesh.bottom_radius = 0.35
	trunk_mesh.height = 3.0
	trunk.mesh = trunk_mesh
	trunk.position.y = 1.5
	trunk.material_override = _mat(Color(0.4, 0.28, 0.15))
	tree.add_child(trunk)
	var leaves := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.6
	sphere.height = 3.0
	leaves.mesh = sphere
	leaves.position.y = 3.8
	leaves.material_override = _mat(Color(0.2, 0.45, 0.18))
	tree.add_child(leaves)
	return tree
