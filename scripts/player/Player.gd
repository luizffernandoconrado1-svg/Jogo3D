## Player.gd
## Personagem jogável 2D (top-down): movimentação por joystick/teclado, atributos
## por classe, combo de 3 golpes, 4 habilidades, interação, morte/renascimento e
## camadas visuais de equipamento (paper doll 2D com CharacterLayer).
##
## Árvore esperada (o que faltar é criado em código, SEM alterar posições que você
## definiu no editor):
## Player (CharacterBody2D)  <- este script
##  ├─ CollisionShape2D      (CircleShape2D r=10 nos pés)
##  ├─ Visual (Node2D)       (espelhado com scale.x para olhar esquerda/direita)
##  │   ├─ AnimatedSprite2D  [opcional: animações idle/run/attack/death]
##  │   └─ Layers (Node2D)   (camadas: Shield, Body, Pants, Boots, Armor, Gloves, Helmet, Weapon)
##  ├─ NameLabel (Label)
##  └─ Camera2D
class_name Player
extends CharacterBody2D

signal hp_changed(hp: int, max_hp: int)
signal mp_changed(mp: int, max_mp: int)
## Energia (barra verde): gasta por golpes básicos, regenera rápido.
signal energy_changed(energy: int, max_energy: int)
signal interact_target_changed(target: Node)
signal died
signal respawned

const COMBO_MULTIPLIERS: Array[float] = [1.0, 1.15, 1.6]
const BASE_ATTACK_INTERVAL := 0.55
const WEAPON_HAND_POS := Vector2(10, -28)
const MAX_ENERGY := 100
const ATTACK_ENERGY_COST := 3.0
const ENERGY_REGEN_PER_SEC := 12.0
## Sem energia o golpe não é bloqueado, apenas fica mais lento.
const LOW_ENERGY_SLOWDOWN := 1.6
## Ordem de desenho das camadas (de trás para frente) e o slot de cada uma.
const LAYER_ORDER: Array[int] = [
	CharacterLayer.Part.SHIELD, CharacterLayer.Part.BODY, CharacterLayer.Part.PANTS,
	CharacterLayer.Part.BOOTS, CharacterLayer.Part.ARMOR, CharacterLayer.Part.GLOVES,
	CharacterLayer.Part.HELMET, CharacterLayer.Part.WEAPON,
]
const SLOT_TO_PART := {
	Enums.EquipSlot.WEAPON: CharacterLayer.Part.WEAPON,
	Enums.EquipSlot.ARMOR: CharacterLayer.Part.ARMOR,
	Enums.EquipSlot.HELMET: CharacterLayer.Part.HELMET,
	Enums.EquipSlot.PANTS: CharacterLayer.Part.PANTS,
	Enums.EquipSlot.GLOVES: CharacterLayer.Part.GLOVES,
	Enums.EquipSlot.BOOTS: CharacterLayer.Part.BOOTS,
	Enums.EquipSlot.SHIELD: CharacterLayer.Part.SHIELD,
}

@export_group("Movimento")
@export var acceleration: float = 1600.0
@export_group("Combate")
@export var auto_target_range_melee: float = 180.0
@export var interact_range: float = 90.0
@export var respawn_delay: float = 4.0
@export_group("Sprites")
## Pasta de sprites do corpo (formato Noru: <pasta>/<nome>.json + sheets/ ou frames/).
## Vazio = usa a pasta da classe (GameManager.CLASS_DATA[classe]["sprite_folder"]).
@export_dir var sprite_folder: String = ""
@export_group("Câmera")
## 1.0 mantém a pixel art nítida (sem escala fracionada).
@export var camera_zoom: float = 1.0
@export_group("Luz")
## Pequena luz quente em volta do jogador (ajuda a ver no escuro fora da cidade).
@export var player_light_energy: float = 0.55
@export var player_light_scale: float = 2.2

# --- Estado ---
var stats: Dictionary = {}
var hp: int = 1
var mp: int = 0
var energy: float = float(MAX_ENERGY)
var _last_energy_int: int = MAX_ENERGY
var is_dead: bool = false
var in_safe_zone: bool = false
var class_info: Dictionary = {}
var skills: Array = []
var skill_cooldowns: Array[float] = [0.0, 0.0, 0.0, 0.0]
## stat -> {"value": float, "time": float}
var buffs: Dictionary = {}
var controls: MobileControls = null
## Direção para onde o personagem olha/ataca.
var facing: Vector2 = Vector2.RIGHT

var _combo_step: int = 0
var _attack_timer: float = 0.0
var _combo_reset_timer: float = 0.0
var _queued_attack: bool = false
var _time_since_hit: float = 99.0
var _regen_accum: float = 0.0
var _interact_scan: float = 0.0
var _interact_target: Node2D = null

var _visual: Node2D
var _layers_root: Node2D
var _layers: Dictionary = {}        # CharacterLayer.Part -> CharacterLayer
var _anim_sprite: AnimatedSprite2D
## true quando o corpo usa sprites reais (pasta Noru): sem espelhar o Visual,
## camadas de equipamento só aparecem se também tiverem sprite.
var _sprite_mode: bool = false
var _bob_time: float = 0.0
## Última direção recebida do joystick virtual (MobileControls.move_input_changed).
var _joystick_dir: Vector2 = Vector2.ZERO
## Alvo de "andar até" (toque num NPC longe): o jogador caminha e interage ao chegar.
var _walk_target: Node2D = null
var _walk_timeout: float = 0.0
var _name_label: Label


# ===========================================================================
# Inicialização
# ===========================================================================
func _ready() -> void:
	add_to_group("player")
	add_to_group("overlay_drawable")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING # top-down, sem gravidade
	collision_layer = Enums.LAYER_PLAYER
	collision_mask = Enums.LAYER_WORLD | Enums.LAYER_NPCS
	_ensure_nodes()

	GameManager.player = self
	class_info = GameManager.get_class_info()
	skills = SkillLibrary.get_skills(GameManager.char_class)

	InventoryManager.equipment_changed.connect(_on_equipment_changed)
	GameManager.stats_changed.connect(recalculate_stats)
	GameManager.level_up.connect(_on_level_up)

	recalculate_stats()
	hp = int(stats["max_hp"])
	mp = int(stats["max_mp"])
	_emit_bars()
	for slot: int in Enums.EQUIP_SLOTS:
		_update_equipment_visual(slot)
	_update_name_label()


func _exit_tree() -> void:
	if GameManager.player == self:
		GameManager.player = null


## Conecta os sinais dos controles touch (chamado pelo GameHUD).
func bind_controls(c: MobileControls) -> void:
	controls = c
	c.attack_pressed.connect(try_attack)
	c.skill_pressed.connect(use_skill)
	c.interact_pressed.connect(interact)
	c.potion_pressed.connect(_on_potion_pressed)
	# Joystick virtual -> movimento (ligação explícita).
	c.move_input_changed.connect(_on_joystick_moved)
	c.set_skill_labels(skills)


## Cria apenas os nós que faltam. Nunca reposiciona nós já existentes na cena.
func _ensure_nodes() -> void:
	if get_node_or_null("CollisionShape2D") == null:
		var cs: CollisionShape2D = CollisionShape2D.new()
		cs.name = "CollisionShape2D"
		var circle: CircleShape2D = CircleShape2D.new()
		circle.radius = 10.0
		cs.shape = circle
		cs.position = Vector2(0, -6)
		add_child(cs)

	_visual = get_node_or_null("Visual") as Node2D
	if _visual == null:
		_visual = Node2D.new()
		_visual.name = "Visual"
		add_child(_visual)
	_anim_sprite = _visual.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D

	_layers_root = _visual.get_node_or_null("Layers") as Node2D
	if _layers_root == null:
		_layers_root = Node2D.new()
		_layers_root.name = "Layers"
		_visual.add_child(_layers_root)
	for part: int in LAYER_ORDER:
		var layer_name: String = "Layer_%s" % CharacterLayer.Part.keys()[part].capitalize()
		var layer: CharacterLayer = _layers_root.get_node_or_null(layer_name) as CharacterLayer
		if layer == null:
			layer = CharacterLayer.new()
			layer.name = layer_name
			if part == CharacterLayer.Part.WEAPON:
				layer.position = WEAPON_HAND_POS
			_layers_root.add_child(layer)
		layer.part = part
		_layers[part] = layer
	# Com arte própria (AnimatedSprite2D), o corpo provisório fica escondido.
	var body_layer: CharacterLayer = _layers[CharacterLayer.Part.BODY]
	body_layer.visible = _anim_sprite == null
	# Sprites reais da classe (pasta Noru/PixelLab) na camada do corpo.
	if _anim_sprite == null:
		var folder: String = sprite_folder
		if folder == "":
			var info: Dictionary = GameManager.get_class_info()
			folder = String(info.get("sprite_folder", ""))
		var data: Dictionary = SpriteSheetLoader.load_folder(folder)
		if not data.is_empty():
			body_layer.set_sprite_data(data)
			_sprite_mode = true

	_name_label = get_node_or_null("NameLabel") as Label
	if _name_label == null:
		_name_label = Label.new()
		_name_label.name = "NameLabel"
		_name_label.size = Vector2(200, 20)
		_name_label.position = Vector2(-100, -112 if _sprite_mode else -84)
		_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_name_label.add_theme_font_size_override("font_size", 13)
		_name_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_name_label.add_theme_constant_override("outline_size", 4)
		add_child(_name_label)

	if get_node_or_null("Camera2D") == null:
		var cam: Camera2D = Camera2D.new()
		cam.name = "Camera2D"
		cam.zoom = Vector2(camera_zoom, camera_zoom)
		cam.position_smoothing_enabled = true
		cam.position_smoothing_speed = 8.0
		add_child(cam)
		cam.make_current()

	if get_node_or_null("PlayerLight") == null:
		var light: PointLight2D = LightFactory.make_light(Color(1.0, 0.82, 0.6), player_light_energy, player_light_scale)
		light.name = "PlayerLight"
		light.position = Vector2(0, -20)
		add_child(light)


## Limites da câmera (chamado pelo MainWorld com o tamanho do mapa).
func set_camera_limits(rect: Rect2) -> void:
	var cam: Camera2D = get_node_or_null("Camera2D") as Camera2D
	if cam == null:
		return
	cam.limit_left = int(rect.position.x)
	cam.limit_top = int(rect.position.y)
	cam.limit_right = int(rect.end.x)
	cam.limit_bottom = int(rect.end.y)


# ===========================================================================
# Atributos
# ===========================================================================
## classe + nível + equipamentos (GameManager) + buffs ativos.
func recalculate_stats() -> void:
	stats = GameManager.compute_stats()
	for stat: String in buffs.keys():
		var buff: Dictionary = buffs[stat]
		var value: float = buff["value"]
		if stat == "attack_power":
			stats["attack"] = int(float(stats["attack"]) * value)
			stats["magic_attack"] = int(float(stats["magic_attack"]) * value)
		elif stats.has(stat):
			if typeof(stats[stat]) == TYPE_INT:
				stats[stat] = int(float(stats[stat]) * value)
			else:
				stats[stat] = float(stats[stat]) * value
	hp = clampi(hp, 0, int(stats["max_hp"]))
	mp = clampi(mp, 0, int(stats["max_mp"]))
	_emit_bars()


func get_stat_int(key: String) -> int:
	return int(stats.get(key, 0))


func get_stat_float(key: String) -> float:
	return float(stats.get(key, 0.0))


func get_attack_power(damage_type: int) -> int:
	if damage_type == Enums.DamageType.MAGIC:
		return get_stat_int("magic_attack")
	return get_stat_int("attack")


func add_buff(stat: String, value: float, duration: float) -> void:
	buffs[stat] = {"value": value, "time": duration}
	recalculate_stats()


func _emit_bars() -> void:
	if stats.is_empty():
		return
	hp_changed.emit(hp, get_stat_int("max_hp"))
	mp_changed.emit(mp, get_stat_int("max_mp"))
	energy_changed.emit(int(energy), MAX_ENERGY)


## Nome acima da cabeça, desenhado pelo WorldOverlay (não escurece com a iluminação).
func draw_overlay(ci: CanvasItem) -> void:
	if _name_label == null:
		return
	if _name_label.visible:
		_name_label.visible = false
	var anchor: Vector2 = _name_label.global_position + Vector2(_name_label.size.x * 0.5, 15.0)
	WorldOverlay.draw_label(ci, anchor, _name_label.text, 13, Color(0.95, 0.9, 0.78))


func _sync_energy() -> void:
	var e: int = int(energy)
	if e != _last_energy_int:
		_last_energy_int = e
		energy_changed.emit(e, MAX_ENERGY)


func _on_level_up(_lv: int) -> void:
	recalculate_stats()
	hp = get_stat_int("max_hp")
	mp = get_stat_int("max_mp")
	_emit_bars()
	_update_name_label()
	FloatingText.spawn(get_parent(), global_position + Vector2(0, -90), "LEVEL UP!", Color.GOLD, 26)


func _update_name_label() -> void:
	_name_label.text = "%s  Lv.%d" % [GameManager.nickname, GameManager.level]


func set_in_safe_zone(value: bool) -> void:
	in_safe_zone = value
	EventBus.safe_zone_changed.emit(value)


func is_alive() -> bool:
	return not is_dead


# ===========================================================================
# Loop principal
# ===========================================================================
func _physics_process(delta: float) -> void:
	_update_timers(delta)

	if is_dead:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	var dir: Vector2 = _get_move_input()
	var speed: float = get_stat_float("move_speed")
	var ranged: bool = class_info["ranged"]
	if _attack_timer > 0.0 and not ranged:
		speed *= 0.35 # anda devagar enquanto golpeia

	velocity = velocity.move_toward(dir * speed, acceleration * delta)
	if dir.length() > 0.05:
		_set_facing(dir)
		if _attack_timer <= 0.0:
			_play_anim("run")
	elif _attack_timer <= 0.0:
		_play_anim("idle")
	_update_bob(delta, dir.length() > 0.05)
	move_and_slide()

	# Segurar o botão de ataque = combo contínuo.
	if (controls != null and controls.is_attack_held()) or _queued_attack:
		try_attack()

	_interact_scan -= delta
	if _interact_scan <= 0.0:
		_interact_scan = 0.15
		_update_interact_target()


func _update_timers(delta: float) -> void:
	_attack_timer = maxf(0.0, _attack_timer - delta)
	_combo_reset_timer = maxf(0.0, _combo_reset_timer - delta)
	_time_since_hit += delta
	for i: int in skill_cooldowns.size():
		skill_cooldowns[i] = maxf(0.0, skill_cooldowns[i] - delta)

	# Energia: regenera continuamente (mais devagar enquanto ataca).
	if not is_dead and energy < float(MAX_ENERGY):
		var regen: float = ENERGY_REGEN_PER_SEC * (0.4 if _attack_timer > 0.0 else 1.0)
		energy = minf(float(MAX_ENERGY), energy + regen * delta)
		_sync_energy()

	# Buffs
	var expired: Array[String] = []
	for stat: String in buffs.keys():
		var buff: Dictionary = buffs[stat]
		var t: float = float(buff["time"]) - delta
		buff["time"] = t
		if t <= 0.0:
			expired.append(stat)
	if not expired.is_empty():
		for stat: String in expired:
			buffs.erase(stat)
		recalculate_stats()
		EventBus.message("Um efeito terminou.", Color.LIGHT_GRAY)

	# Regeneração (a cada 1 s). Mais rápida dentro da cidade / fora de combate.
	_regen_accum += delta
	if _regen_accum >= 1.0 and not is_dead:
		_regen_accum = 0.0
		var max_hp: int = get_stat_int("max_hp")
		var max_mp: int = get_stat_int("max_mp")
		var hp_rate: float = 0.0
		if in_safe_zone:
			hp_rate = 0.05
		elif _time_since_hit > 6.0:
			hp_rate = 0.015
		var new_hp: int = mini(max_hp, hp + ceili(float(max_hp) * hp_rate))
		var new_mp: int = mini(max_mp, mp + ceili(float(max_mp) * 0.02))
		if new_hp != hp or new_mp != mp:
			hp = new_hp
			mp = new_mp
			_emit_bars()


# ===========================================================================
# Movimento
# ===========================================================================
## Joystick virtual + teclado (setas/WASD) para testar no PC.
func _get_move_input() -> Vector2:
	var v: Vector2 = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if Input.is_physical_key_pressed(KEY_A): v.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D): v.x += 1.0
	if Input.is_physical_key_pressed(KEY_W): v.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S): v.y += 1.0
	var joy: Vector2 = _joystick_dir
	if controls != null and joy == Vector2.ZERO:
		joy = controls.get_move_vector()
	if joy.length() > v.length():
		v = joy
	# Andar automático até um NPC tocado (qualquer input manual cancela).
	if v.length() > 0.05:
		_walk_target = null
	elif _walk_target != null:
		v = _auto_walk_vector()
	return v.limit_length(1.0)


func _on_joystick_moved(direction: Vector2) -> void:
	_joystick_dir = direction


## Toque em um NPC/objeto: interage se estiver perto; senão caminha até ele e interage.
func walk_to_and_interact(target: Node2D) -> void:
	if is_dead or target == null:
		return
	if global_position.distance_to(target.global_position) <= interact_range + 30.0:
		_walk_target = null
		_face_point(target.global_position)
		target.call("interact", self)
	elif _walk_target != target:
		_walk_target = target
		_walk_timeout = 6.0
		var label: String = String(target.name)
		if "npc_name" in target:
			label = String(target.get("npc_name"))
		EventBus.message("Indo até %s..." % label, Color(0.85, 0.8, 0.7))


func _auto_walk_vector() -> Vector2:
	_walk_timeout -= get_physics_process_delta_time()
	if not is_instance_valid(_walk_target) or _walk_timeout <= 0.0:
		_walk_target = null   # caminho bloqueado: desiste (use o joystick)
		return Vector2.ZERO
	var to: Vector2 = _walk_target.global_position + Vector2(0, 40) - global_position
	if to.length() <= interact_range * 0.8:
		var t: Node2D = _walk_target
		_walk_target = null
		_face_point(t.global_position)
		t.call("interact", self)
		return Vector2.ZERO
	return to.normalized()


func _set_facing(dir: Vector2) -> void:
	if dir.length() < 0.01:
		return
	facing = dir.normalized()
	if _sprite_mode:
		_visual.scale.x = 1.0   # o DirectionalSprite escolhe a direção / espelha sozinho
		return
	# O desenho olha para a direita; espelha quando anda para a esquerda.
	if facing.x < -0.1:
		_visual.scale.x = -1.0
	elif facing.x > 0.1:
		_visual.scale.x = 1.0


func _face_point(world_point: Vector2) -> void:
	_set_facing(world_point - global_position)


# ===========================================================================
# Combate: ataque básico (combo de 3 golpes)
# ===========================================================================
func try_attack() -> void:
	if is_dead:
		return
	if _attack_timer > 0.0:
		_queued_attack = true # buffer de input: encadeia o próximo golpe
		return
	_queued_attack = false
	if _combo_reset_timer <= 0.0:
		_combo_step = 0

	var attack_range: float = class_info["attack_range"]
	var target: EnemyDog = find_nearest_enemy(maxf(attack_range, auto_target_range_melee))
	if target != null:
		_face_point(target.global_position) # auto-mira

	var interval: float = BASE_ATTACK_INTERVAL / maxf(0.1, get_stat_float("attack_speed"))
	if energy < ATTACK_ENERGY_COST:
		interval *= LOW_ENERGY_SLOWDOWN
	energy = maxf(0.0, energy - ATTACK_ENERGY_COST)
	_sync_energy()
	var step: int = _combo_step
	_attack_timer = interval * (1.35 if step == 2 else 1.0)
	_combo_reset_timer = _attack_timer + 0.6
	_combo_step = (_combo_step + 1) % 3

	_play_anim("attack", true)
	_weapon_swing(step)
	# O dano sai no "meio" do golpe.
	get_tree().create_timer(interval * 0.35, false).timeout.connect(_perform_basic_hit.bind(step, target))


func _perform_basic_hit(step: int, target: Variant) -> void:
	if is_dead:
		return
	var dmg_type: int = class_info["damage_type"]
	var power: int = get_attack_power(dmg_type)
	var mult: float = COMBO_MULTIPLIERS[step]
	var ranged: bool = class_info["ranged"]
	var attack_range: float = class_info["attack_range"]
	if ranged:
		var enemy: EnemyDog = _valid_enemy(target)
		var origin: Vector2 = global_position + Vector2(0, -28)
		var dir: Vector2 = facing
		if enemy != null:
			dir = (enemy.global_position + Vector2(0, -12)) - origin
		var c: Color = Color(0.6, 0.6, 1.0) if dmg_type == Enums.DamageType.MAGIC else Color(0.95, 0.85, 0.55)
		var p: Projectile = Projectile.spawn(get_parent(), origin, dir, roll_damage(power, mult),
			dmg_type, enemy, c, self)
		p.max_distance = attack_range + 120.0
	else:
		for e: EnemyDog in get_enemies_in_radius(global_position, attack_range):
			var to_e: Vector2 = e.global_position - global_position
			# Cone frontal de ~140° (dot > 0.35) ou inimigo colado no jogador.
			if to_e.length() < 24.0 or facing.dot(to_e.normalized()) > 0.35:
				e.take_damage(roll_damage(power, mult), self, dmg_type)
				if step == 2:
					e.apply_knockback(to_e.normalized() * 320.0)


func _valid_enemy(target: Variant) -> EnemyDog:
	if target == null or not is_instance_valid(target):
		return null
	var enemy: EnemyDog = target as EnemyDog
	if enemy != null and enemy.is_alive():
		return enemy
	return null


## Dano com variação de ±10% e 8% de chance de crítico (x1.5).
func roll_damage(power: int, mult: float) -> int:
	var dmg: float = float(power) * mult * randf_range(0.9, 1.1)
	if randf() < 0.08:
		dmg *= 1.5
	return maxi(1, int(dmg))


# ===========================================================================
# Combate: habilidades
# ===========================================================================
func use_skill(index: int) -> void:
	if is_dead or index < 0 or index >= skills.size():
		return
	if skill_cooldowns[index] > 0.0:
		EventBus.message("Habilidade em recarga (%.1fs)" % skill_cooldowns[index], Color.ORANGE)
		return
	var sk: Dictionary = skills[index]
	var cost: int = int(sk["mp_cost"])
	if mp < cost:
		EventBus.message("MP insuficiente!", Color(0.5, 0.6, 1.0))
		return
	mp -= cost
	skill_cooldowns[index] = float(sk["cooldown"])
	_emit_bars()
	var skill_name: String = sk["name"]
	FloatingText.spawn(get_parent(), global_position + Vector2(0, -80), skill_name, Color(1, 0.9, 0.5), 16)
	_execute_skill(sk)


func get_skill_cooldown_ratio(index: int) -> float:
	if index < 0 or index >= skills.size():
		return 0.0
	var sk: Dictionary = skills[index]
	return skill_cooldowns[index] / maxf(0.01, float(sk["cooldown"]))


func _execute_skill(sk: Dictionary) -> void:
	var default_type: int = class_info["damage_type"]
	var dmg_type: int = int(sk.get("damage_type", default_type))
	var power: int = get_attack_power(dmg_type)
	var default_range: float = float(class_info["attack_range"]) + 250.0
	var skill_range: float = float(sk.get("range", default_range))
	var target: EnemyDog = find_nearest_enemy(skill_range)
	if target != null:
		_face_point(target.global_position)
	_play_anim("cast", true)

	var type: String = sk["type"]
	var mult: float = float(sk.get("damage_mult", 1.0))
	var radius: float = float(sk.get("radius", 0.0))
	match type:
		"aoe_self":
			_weapon_swing(2)
			_damage_area(global_position, radius, power, mult, dmg_type)
			RingEffect.spawn(get_parent(), global_position, radius, Color(1.0, 0.6, 0.2))
		"dash_aoe":
			move_and_collide(facing * float(sk["dash_distance"])) # para ao bater em paredes
			_damage_area(global_position, radius, power, mult, dmg_type)
			RingEffect.spawn(get_parent(), global_position, radius, Color(1.0, 0.4, 0.2))
		"projectile":
			_fire_skill_projectile(target, power, sk)
		"multi_projectile":
			var count: int = int(sk.get("count", 1))
			for k: int in count:
				get_tree().create_timer(0.15 * float(k), false).timeout.connect(
					_fire_skill_projectile.bind(target, power, sk))
		"aoe_target":
			var center: Vector2 = global_position + facing * 120.0
			if target != null:
				center = target.global_position
			_damage_area(center, radius, power, mult, dmg_type)
			var c: Color = Color(0.6, 0.5, 1.0) if dmg_type == Enums.DamageType.MAGIC else Color(1, 1, 0.5)
			RingEffect.spawn(get_parent(), center, radius, c)
		"heal":
			var amount: int = int(float(get_stat_int("max_hp")) * float(sk["heal_percent"])
				+ float(get_stat_int("magic_attack")) * float(sk["heal_magic_mult"]))
			heal(amount, 0)
			RingEffect.spawn(get_parent(), global_position, 70.0, Color(0.4, 1.0, 0.5))
		"buff":
			var stat: String = sk["stat"]
			var duration: float = float(sk["duration"])
			add_buff(stat, float(sk["value"]), duration)
			RingEffect.spawn(get_parent(), global_position, 50.0, Color(0.5, 0.9, 1.0))
			EventBus.message("%s ativo por %ds" % [String(sk["name"]), int(duration)], Color(0.5, 0.9, 1.0))


func _fire_skill_projectile(target: Variant, power: int, sk: Dictionary) -> void:
	if is_dead:
		return
	var enemy: EnemyDog = _valid_enemy(target)
	var origin: Vector2 = global_position + Vector2(0, -28)
	var dir: Vector2 = facing
	if enemy != null:
		dir = (enemy.global_position + Vector2(0, -12)) - origin
	var mult: float = float(sk.get("damage_mult", 1.0))
	var dmg_type: int = int(sk.get("damage_type", Enums.DamageType.PHYSICAL))
	var c: Color = sk.get("color", Color.WHITE)
	var p: Projectile = Projectile.spawn(get_parent(), origin, dir, roll_damage(power, mult),
		dmg_type, enemy, c, self)
	p.speed = 620.0
	p.max_distance = 700.0


func _damage_area(center: Vector2, radius: float, power: int, mult: float, dmg_type: int) -> void:
	for e: EnemyDog in get_enemies_in_radius(center, radius):
		e.take_damage(roll_damage(power, mult), self, dmg_type)


# ===========================================================================
# Busca de inimigos
# ===========================================================================
func find_nearest_enemy(max_range: float) -> EnemyDog:
	var best: EnemyDog = null
	var best_d: float = max_range
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		var e: EnemyDog = node as EnemyDog
		if e == null or not e.is_alive():
			continue
		var d: float = global_position.distance_to(e.global_position)
		if d <= best_d:
			best_d = d
			best = e
	return best


func get_enemies_in_radius(center: Vector2, radius: float) -> Array[EnemyDog]:
	var result: Array[EnemyDog] = []
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		var e: EnemyDog = node as EnemyDog
		if e != null and e.is_alive() and center.distance_to(e.global_position) <= radius:
			result.append(e)
	return result


# ===========================================================================
# Dano / cura / morte
# ===========================================================================
func take_damage(amount: int, _attacker: Node2D = null) -> int:
	if is_dead or in_safe_zone:
		return 0
	var dmg: int = maxi(1, amount - int(float(get_stat_int("defense")) * 0.5))
	hp = maxi(0, hp - dmg)
	_time_since_hit = 0.0
	_emit_bars()
	FloatingText.spawn(get_parent(), global_position + Vector2(0, -64), str(dmg), Color(1.0, 0.3, 0.3))
	_hit_flash()
	if hp <= 0:
		die()
	return dmg


func heal(hp_amount: int, mp_amount: int) -> void:
	if is_dead:
		return
	if hp_amount > 0:
		hp = mini(get_stat_int("max_hp"), hp + hp_amount)
		FloatingText.spawn(get_parent(), global_position + Vector2(0, -64), "+%d" % hp_amount, Color(0.3, 1.0, 0.4))
	if mp_amount > 0:
		mp = mini(get_stat_int("max_mp"), mp + mp_amount)
		FloatingText.spawn(get_parent(), global_position + Vector2(0, -76), "+%d" % mp_amount, Color(0.4, 0.6, 1.0))
	_emit_bars()


func die() -> void:
	if is_dead:
		return
	is_dead = true
	hp = 0
	_emit_bars()
	_play_anim("death", true)
	if _anim_sprite == null and not _body_has("death"):
		create_tween().tween_property(_visual, "rotation", deg_to_rad(-90.0), 0.3)
	EventBus.message("Você morreu! Renascendo na cidade...", Color.TOMATO)
	EventBus.player_died.emit()
	died.emit()
	get_tree().create_timer(respawn_delay).timeout.connect(respawn)


func respawn() -> void:
	global_position = GameManager.respawn_position
	velocity = Vector2.ZERO
	_visual.rotation = 0.0
	is_dead = false
	buffs.clear()
	recalculate_stats()
	hp = get_stat_int("max_hp")
	mp = get_stat_int("max_mp")
	energy = float(MAX_ENERGY)
	_emit_bars()
	_play_anim("idle")
	EventBus.player_respawned.emit()
	respawned.emit()


func _hit_flash() -> void:
	var tw: Tween = create_tween()
	tw.tween_property(_visual, "modulate", Color(1.0, 0.4, 0.4), 0.05)
	tw.tween_property(_visual, "modulate", Color.WHITE, 0.15)


# ===========================================================================
# Interação (NPCs, loot)
# ===========================================================================
func interact() -> void:
	if is_dead:
		return
	_update_interact_target()
	if _interact_target != null and _interact_target.has_method("interact"):
		_interact_target.call("interact", self)
	else:
		EventBus.message("Nada para interagir aqui.", Color.LIGHT_GRAY)


func get_interact_target() -> Node2D:
	return _interact_target


func _update_interact_target() -> void:
	var best: Node2D = null
	var best_d: float = interact_range
	for node: Node in get_tree().get_nodes_in_group("interactable"):
		var n: Node2D = node as Node2D
		if n == null:
			continue
		var d: float = global_position.distance_to(n.global_position)
		if d <= best_d:
			best_d = d
			best = n
	if best != _interact_target:
		_interact_target = best
		interact_target_changed.emit(best)


func _on_potion_pressed(is_hp: bool) -> void:
	InventoryManager.use_first("potion_hp_s" if is_hp else "potion_mp_s")


## Atalhos de teclado para testar no PC.
func _unhandled_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_SPACE, KEY_J:
			try_attack()
		KEY_1:
			use_skill(0)
		KEY_2:
			use_skill(1)
		KEY_3:
			use_skill(2)
		KEY_4:
			use_skill(3)
		KEY_E:
			interact()
		KEY_Q:
			_on_potion_pressed(true)
		KEY_R:
			_on_potion_pressed(false)


# ===========================================================================
# Equipamentos (camadas visuais)
# ===========================================================================
func _on_equipment_changed(slot: int) -> void:
	recalculate_stats()
	_update_equipment_visual(slot)


## Mostra/esconde e colore a camada do slot. Com `equip_texture`, usa o sprite do item.
func _update_equipment_visual(slot: int) -> void:
	if not SLOT_TO_PART.has(slot):
		return
	var part: int = SLOT_TO_PART[slot]
	var layer: CharacterLayer = _layers.get(part) as CharacterLayer
	if layer == null:
		return
	var item: ItemData = InventoryManager.get_equipped(slot)
	layer.apply_item(item)
	# Com sprites reais no corpo, peças sem sprite não desenham o placeholder por cima.
	layer.visible = item != null and (not _sprite_mode or layer.has_sprite())
	if slot == Enums.EquipSlot.HELMET:
		var body: CharacterLayer = _layers[CharacterLayer.Part.BODY]
		body.show_hair = item == null


# ===========================================================================
# Animação
# ===========================================================================
## Toca uma animação do AnimatedSprite2D (se existir): idle, run, attack, death.
## As camadas de equipamento com SpriteFrames tocam a MESMA animação (com sufixo de
## direção "_down", "_up" ou "_side" se existir), mantendo o paper doll sincronizado.
func _play_anim(anim_name: String, restart: bool = false) -> void:
	var suffix: String = get_facing_suffix()
	var dir8: String = SpriteSheetLoader.direction_from_vector(facing)
	var bases: Array[String] = _anim_bases(anim_name)
	for part: int in _layers.keys():
		var layer: CharacterLayer = _layers[part]
		layer.play_anim(bases, dir8, suffix, restart)
	if _anim_sprite == null or _anim_sprite.sprite_frames == null:
		return
	var sf: SpriteFrames = _anim_sprite.sprite_frames
	var dir_name: String = "%s_%s" % [anim_name, suffix]
	var chosen: String = dir_name if sf.has_animation(dir_name) else anim_name
	if not sf.has_animation(chosen):
		return
	if _anim_sprite.animation != chosen or not _anim_sprite.is_playing():
		_anim_sprite.play(chosen)


## Nomes aceitos (em ordem) para cada animação do jogo, no padrão do pacote Noru.
func _anim_bases(anim_name: String) -> Array[String]:
	var list: Array[String] = []
	match anim_name:
		"run": list = ["running", "walking", "run", "idle"]
		"attack": list = ["attack", "idle"]
		"cast": list = ["cast", "attack", "idle"]
		"death": list = ["death"]
		_: list = [anim_name, "idle"]
	return list


func _body_has(base: String) -> bool:
	var body: CharacterLayer = _layers.get(CharacterLayer.Part.BODY) as CharacterLayer
	return body != null and body.has_anim_base(base)


## Sem animação de corrida no sprite: um leve "pulo" ao andar para não parecer deslizar.
func _update_bob(delta: float, moving: bool) -> void:
	if not _sprite_mode or _body_has("running") or _body_has("walking"):
		_layers_root.position.y = 0.0
		return
	if moving:
		_bob_time += delta
		_layers_root.position.y = -absf(sin(_bob_time * 12.0)) * 3.0
	else:
		_bob_time = 0.0
		_layers_root.position.y = 0.0


## "down", "up" ou "side" de acordo com `facing` (para spritesheets de 3 direções).
func get_facing_suffix() -> String:
	if absf(facing.y) > absf(facing.x) * 1.2:
		return "down" if facing.y > 0.0 else "up"
	return "side"


## Golpe visual: gira a camada da arma (3º golpe gira o corpo inteiro).
func _weapon_swing(step: int) -> void:
	if _sprite_mode:
		return # a animação "attack" do sprite já mostra o golpe
	var weapon: CharacterLayer = _layers.get(CharacterLayer.Part.WEAPON) as CharacterLayer
	var tw: Tween = create_tween()
	if step == 2:
		tw.tween_property(_layers_root, "rotation", TAU, 0.22).from(0.0)
		tw.tween_callback(func() -> void: _layers_root.rotation = 0.0)
	elif weapon != null:
		var swing: float = 1.6 if step == 0 else -0.6
		tw.tween_property(weapon, "rotation", swing, 0.08).from(0.0)
		tw.tween_property(weapon, "rotation", 0.0, 0.14)
