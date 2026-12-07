## EnemyDog.gd
## Monstros caninos 2D da zona de caça (Lv 1–10):
##   WILD_DOG   -> "Cão Selvagem" Lv 1–3, passivo (só ataca se for atacado)
##   ALPHA_WOLF -> "Lobo Alfa"    Lv 4–10, agressivo (ataca ao ver o jogador)
##
## IA = máquina de estados:
##   IDLE -> PATROL -> (detecta jogador) CHASE -> ATTACK
##   CHASE/ATTACK -> RETURN (jogador fugiu, entrou na cidade ou longe do spawn) -> IDLE
##   qualquer -> DEAD (XP direto + gold e chance de itens no chão)
##
## Visual provisório desenhado em _draw(). Arte própria (PixelLab etc.):
##  - defina `sprite_frames` no Inspector (idle/walk/run/attack/death, com sufixos
##    opcionais _down/_up/_side) OU adicione um filho "AnimatedSprite2D".
## Nome, barra de vida fina e olhos brilhando são desenhados no WorldOverlay (não
## escurecem com a iluminação); sem overlay, voltam a ser desenhados aqui.
class_name EnemyDog
extends CharacterBody2D

signal died(enemy: EnemyDog)

enum DogType { WILD_DOG, ALPHA_WOLF }
enum State { IDLE, PATROL, CHASE, ATTACK, RETURN, DEAD }

const TYPE_DATA := {
	DogType.WILD_DOG: {
		"id": "wild_dog", "name": "Cão Selvagem", "min_level": 1, "max_level": 3,
		"hp_base": 50, "hp_per_level": 22, "atk_base": 12, "atk_per_level": 4,
		"def_base": 1, "def_per_level": 1, "xp_base": 18, "xp_per_level": 8,
		"gold_min": 2, "gold_max": 8, "walk_speed": 60.0, "run_speed": 140.0,
		"aggressive": false, "color": Color(0.55, 0.4, 0.25), "scale": 0.9,
		"sprite_folder": "res://assets/noru/mobs/cao_selvagem",
	},
	DogType.ALPHA_WOLF: {
		"id": "alpha_wolf", "name": "Lobo Alfa", "min_level": 4, "max_level": 10,
		"hp_base": 120, "hp_per_level": 40, "atk_base": 28, "atk_per_level": 6,
		"def_base": 4, "def_per_level": 2, "xp_base": 45, "xp_per_level": 15,
		"gold_min": 8, "gold_max": 25, "walk_speed": 75.0, "run_speed": 165.0,
		"aggressive": true, "color": Color(0.38, 0.38, 0.45), "scale": 1.2,
		"sprite_folder": "res://assets/noru/mobs/lobo_alfa",
	},
}

@export var dog_type: DogType = DogType.WILD_DOG
## 0 = nível aleatório dentro da faixa do tipo.
@export var level: int = 0
@export var detection_radius: float = 260.0
## Distância máxima do ponto de spawn antes de desistir da perseguição.
@export var leash_radius: float = 700.0
@export var attack_range: float = 42.0
@export var attack_cooldown: float = 1.4
@export var patrol_radius: float = 200.0
@export_group("Arte")
## Pasta de sprites no formato Noru (<pasta>/<nome>.json + sheets/ ou frames/), com
## idle/walking/running/attack/death em 8 direções. Vazio = TYPE_DATA[tipo]["sprite_folder"].
@export_dir var sprite_folder: String = ""
## Animações do monstro (opcional). Cria o AnimatedSprite2D automaticamente.
@export var sprite_frames: SpriteFrames
## Ajuste da posição do sprite (pés na origem).
@export var sprite_offset: Vector2 = Vector2(0, -20)

var data: Dictionary = {}
var state: State = State.IDLE
var max_hp: int = 1
var hp: int = 1
var attack: int = 1
var defense: int = 0
var spawn_position: Vector2 = Vector2.ZERO
var target: Player = null

var _state_timer: float = 0.0
var _attack_timer: float = 0.0
var _patrol_point: Vector2 = Vector2.ZERO
var _knockback: Vector2 = Vector2.ZERO
var _facing_left: bool = false
var _lunge: float = 0.0
var _walk_time: float = 0.0
var _scale: float = 1.0
var _color: Color = Color.WHITE
var _anim_sprite: AnimatedSprite2D
var _name_label: Label
var _overlay_active: bool = false
var _dir_sprite: DirectionalSprite = null


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("overlay_drawable")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = Enums.LAYER_ENEMIES
	collision_mask = Enums.LAYER_WORLD
	data = TYPE_DATA[dog_type]
	_scale = float(data["scale"])
	_color = data["color"]
	if level <= 0:
		level = randi_range(int(data["min_level"]), int(data["max_level"]))
	_compute_stats()
	spawn_position = global_position
	_ensure_nodes()
	_enter_state(State.IDLE)


func _compute_stats() -> void:
	var lv: int = level - 1
	max_hp = int(data["hp_base"]) + int(data["hp_per_level"]) * lv
	hp = max_hp
	attack = int(data["atk_base"]) + int(data["atk_per_level"]) * lv
	defense = int(data["def_base"]) + int(data["def_per_level"]) * lv


func is_alive() -> bool:
	return state != State.DEAD


func get_type_id() -> String:
	var id: String = data["id"]
	return id


func get_display_name() -> String:
	var n: String = data["name"]
	return "%s Lv.%d" % [n, level]


# ===========================================================================
# Máquina de estados
# ===========================================================================
func _physics_process(delta: float) -> void:
	_state_timer -= delta
	_attack_timer = maxf(0.0, _attack_timer - delta)

	var move_dir: Vector2 = Vector2.ZERO
	var speed: float = 0.0
	var walk_speed: float = data["walk_speed"]
	var run_speed: float = data["run_speed"]

	match state:
		State.IDLE:
			_play_anim("idle")
			if not _try_detect_player() and _state_timer <= 0.0:
				_patrol_point = _random_patrol_point()
				_enter_state(State.PATROL)

		State.PATROL:
			if not _try_detect_player():
				var to_point: Vector2 = _patrol_point - global_position
				if to_point.length() < 8.0 or _state_timer <= 0.0:
					_enter_state(State.IDLE)
				else:
					move_dir = to_point.normalized()
					speed = walk_speed
					_play_anim("walk")

		State.CHASE:
			if not _target_valid() or _too_far_from_home():
				_enter_state(State.RETURN)
			else:
				var to_target: Vector2 = target.global_position - global_position
				if to_target.length() <= attack_range:
					_enter_state(State.ATTACK)
				else:
					move_dir = to_target.normalized()
					speed = run_speed
					_play_anim("run")

		State.ATTACK:
			if not _target_valid():
				_enter_state(State.RETURN)
			else:
				var to_target: Vector2 = target.global_position - global_position
				_face(to_target)
				if to_target.length() > attack_range * 1.3:
					_enter_state(State.CHASE)
				elif _attack_timer <= 0.0:
					_attack_timer = attack_cooldown
					_play_anim("attack")
					_attack_lunge()
					# Dano após um pequeno "wind-up".
					get_tree().create_timer(0.3, false).timeout.connect(_deal_damage)

		State.RETURN:
			var to_home: Vector2 = spawn_position - global_position
			if to_home.length() < 10.0:
				hp = max_hp # recupera tudo ao voltar (reset de aggro)
				queue_redraw()
				_enter_state(State.IDLE)
			else:
				move_dir = to_home.normalized()
				speed = run_speed * 1.2
				_play_anim("run")

		State.DEAD:
			return

	# Nunca entra na zona segura: se o próximo passo cair na cidade, desiste.
	if move_dir != Vector2.ZERO:
		var next_pos: Vector2 = global_position + move_dir * 24.0
		if state != State.RETURN and GameManager.is_in_safe_zone(next_pos):
			move_dir = Vector2.ZERO
			_enter_state(State.RETURN)
		else:
			_face(move_dir)
			_walk_time += delta * (speed / 40.0)

	velocity = move_dir * speed + _knockback
	_knockback = _knockback.move_toward(Vector2.ZERO, 900.0 * delta)
	move_and_slide()
	queue_redraw()


func _enter_state(new_state: State) -> void:
	state = new_state
	match new_state:
		State.IDLE:
			_state_timer = randf_range(2.0, 5.0)
			if not _target_valid():
				target = null
		State.PATROL:
			_state_timer = 8.0 # desiste se ficar preso
		State.RETURN:
			target = null


func _try_detect_player() -> bool:
	var aggressive: bool = data["aggressive"]
	if not aggressive:
		return false
	var p: Player = GameManager.player
	if p == null or p.is_dead or p.in_safe_zone:
		return false
	if global_position.distance_to(p.global_position) <= detection_radius:
		target = p
		_enter_state(State.CHASE)
		return true
	return false


func _target_valid() -> bool:
	return target != null and is_instance_valid(target) and not target.is_dead and not target.in_safe_zone


func _too_far_from_home() -> bool:
	return global_position.distance_to(spawn_position) > leash_radius


func _random_patrol_point() -> Vector2:
	for i: int in 6:
		var offset: Vector2 = Vector2.from_angle(randf() * TAU) * randf_range(48.0, patrol_radius)
		var p: Vector2 = spawn_position + offset
		if not GameManager.is_in_safe_zone(p):
			return p
	return spawn_position


func _face(dir: Vector2) -> void:
	if dir.x < -0.05:
		_facing_left = true
	elif dir.x > 0.05:
		_facing_left = false
	if _anim_sprite != null:
		_anim_sprite.flip_h = _facing_left


# ===========================================================================
# Combate
# ===========================================================================
func _deal_damage() -> void:
	if state != State.ATTACK or not _target_valid():
		return
	if global_position.distance_to(target.global_position) <= attack_range * 1.5:
		var dmg: int = int(float(attack) * randf_range(0.85, 1.15))
		target.take_damage(dmg, self)


## Recebe dano do jogador. Retorna o dano efetivo.
func take_damage(amount: int, attacker: Node2D = null, _damage_type: int = Enums.DamageType.PHYSICAL) -> int:
	if state == State.DEAD:
		return 0
	var dmg: int = maxi(1, amount - int(float(defense) * 0.5))
	hp = maxi(0, hp - dmg)
	queue_redraw()
	FloatingText.spawn(get_parent(), global_position + Vector2(0, -50), str(dmg), Color.WHITE)
	_hit_flash()
	if hp <= 0:
		_die()
		return dmg
	# Qualquer cão (mesmo passivo) revida quando atacado.
	var attacker_player: Player = attacker as Player
	if attacker_player != null and state != State.RETURN:
		target = attacker_player
		if state != State.ATTACK:
			_enter_state(State.CHASE)
	return dmg


func apply_knockback(force: Vector2) -> void:
	if state != State.DEAD:
		_knockback = force


func _die() -> void:
	_enter_state(State.DEAD)
	_play_anim("death")
	# Pode estar dentro de um callback de física: altera colisões de forma adiada.
	set_deferred("collision_layer", 0)
	remove_from_group("enemies")
	velocity = Vector2.ZERO

	# Recompensas: XP direto ao jogador; Gold e itens no chão.
	var base_xp: int = int(data["xp_base"]) + int(data["xp_per_level"]) * (level - 1)
	GameManager.add_xp(GameManager.calc_kill_xp(base_xp, level))
	EventBus.enemy_killed.emit(get_type_id(), level, global_position)
	_spawn_loot.call_deferred(global_position)
	died.emit(self)

	var tw: Tween = create_tween()
	tw.tween_interval(0.8)
	tw.tween_property(self, "modulate:a", 0.0, 0.5)
	tw.tween_callback(queue_free)


func _spawn_loot(pos: Vector2) -> void:
	var parent: Node = get_parent()
	if parent == null:
		return
	var gold: int = randi_range(int(data["gold_min"]), int(data["gold_max"])) + level
	LootDrop.spawn_gold(parent, pos, gold)
	for item: ItemData in ItemDatabase.roll_loot(level):
		LootDrop.spawn_item(parent, pos, item)


func _attack_lunge() -> void:
	var tw: Tween = create_tween()
	tw.tween_property(self, "_lunge", 10.0, 0.1)
	tw.tween_property(self, "_lunge", 0.0, 0.2)


func _hit_flash() -> void:
	var tw: Tween = create_tween()
	tw.tween_property(self, "modulate", Color(1.0, 0.45, 0.45), 0.05)
	tw.tween_property(self, "modulate", Color.WHITE, 0.15)


# ===========================================================================
# Visual: corpo provisório, nome e barra de vida
# ===========================================================================
func _ensure_nodes() -> void:
	if get_node_or_null("CollisionShape2D") == null:
		var cs: CollisionShape2D = CollisionShape2D.new()
		cs.name = "CollisionShape2D"
		var circle: CircleShape2D = CircleShape2D.new()
		circle.radius = 12.0 * _scale
		cs.shape = circle
		cs.position = Vector2(0, -6)
		add_child(cs)
	_anim_sprite = get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if _anim_sprite == null:
		var folder: String = sprite_folder if sprite_folder != "" else String(data.get("sprite_folder", ""))
		var sdata: Dictionary = SpriteSheetLoader.load_folder(folder)
		if not sdata.is_empty():
			_dir_sprite = DirectionalSprite.new()
			_dir_sprite.name = "AnimatedSprite2D"
			_dir_sprite.setup(sdata)
			add_child(_dir_sprite)
			_anim_sprite = _dir_sprite
	if _anim_sprite == null and sprite_frames != null:
		_anim_sprite = AnimatedSprite2D.new()
		_anim_sprite.name = "AnimatedSprite2D"
		_anim_sprite.sprite_frames = sprite_frames
		_anim_sprite.offset = sprite_offset
		add_child(_anim_sprite)

	_name_label = get_node_or_null("NameLabel") as Label
	if _name_label == null:
		_name_label = Label.new()
		_name_label.name = "NameLabel"
		_name_label.size = Vector2(180, 18)
		_name_label.position = Vector2(-90, -48.0 * _scale - 26.0)
		_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_name_label.add_theme_font_size_override("font_size", 12)
		_name_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_name_label.add_theme_constant_override("outline_size", 4)
		add_child(_name_label)
	_name_label.text = get_display_name()
	_name_label.add_theme_color_override("font_color", _level_color())


## Cor do nome conforme a diferença de nível (verde = fácil, vermelho = perigoso).
func _level_color() -> Color:
	var diff: int = level - GameManager.level
	if diff >= 3:
		return Color(1.0, 0.3, 0.3)
	if diff >= 1:
		return Color(1.0, 0.75, 0.3)
	if diff <= -3:
		return Color(0.65, 0.65, 0.65)
	return Color(0.5, 1.0, 0.5)


func _draw() -> void:
	var s: float = _scale
	if _anim_sprite == null:
		_draw_dog(s)
	# Barra de vida simples acima da cabeça (só sem WorldOverlay).
	if state != State.DEAD and not _overlay_active:
		var w: float = 40.0
		var top: float = -48.0 * s - 6.0
		var ratio: float = clampf(float(hp) / float(maxi(1, max_hp)), 0.0, 1.0)
		draw_rect(Rect2(-w * 0.5 - 1.0, top - 1.0, w + 2.0, 7.0), Color(0, 0, 0, 0.8))
		draw_rect(Rect2(-w * 0.5, top, w * ratio, 5.0), Color(0.9, 0.15, 0.15))


## Cachorro de perfil feito de formas simples. Frente = direita (espelha com _facing_left).
func _draw_dog(s: float) -> void:
	var flip: float = -1.0 if _facing_left else 1.0
	var c: Color = _color
	var dark: Color = c.darkened(0.3)
	var leg_swing: float = sin(_walk_time * 6.0) * 4.0 * s
	var lx: float = _lunge * flip

	draw_circle(Vector2(0, 0), 16.0 * s, Color(0, 0, 0, 0.25)) # sombra
	# Patas
	for px: float in [-10.0, -5.0, 6.0, 11.0]:
		var swing: float = leg_swing if px < 0.0 else -leg_swing
		draw_line(Vector2((px * flip) * s + lx, -14.0 * s),
			Vector2((px * flip) * s + swing * flip + lx, 0.0), dark, 3.5 * s)
	# Tronco
	draw_rect(Rect2(Vector2(-15.0 * s + lx, -24.0 * s), Vector2(30.0 * s, 12.0 * s)), c)
	# Rabo
	draw_line(Vector2(-15.0 * flip * s + lx, -21.0 * s), Vector2(-24.0 * flip * s + lx, -30.0 * s), c, 3.0 * s)
	# Cabeça, focinho e orelha
	var head: Vector2 = Vector2(17.0 * flip * s + lx, -28.0 * s)
	draw_circle(head, 8.0 * s, c)
	draw_rect(Rect2(head + Vector2((4.0 if flip > 0.0 else -12.0) * s, 0.0), Vector2(8.0 * s, 5.0 * s)), dark)
	var ear: PackedVector2Array = PackedVector2Array([
		head + Vector2(-4.0 * flip * s, -5.0 * s),
		head + Vector2(0.0, -14.0 * s),
		head + Vector2(3.0 * flip * s, -6.0 * s)])
	draw_colored_polygon(ear, dark)
	# Olho (vermelho no Lobo Alfa)
	var eye_color: Color = Color(1.0, 0.1, 0.1) if dog_type == DogType.ALPHA_WOLF else Color.BLACK
	draw_circle(head + Vector2(3.0 * flip * s, -2.0 * s), 1.6 * s, eye_color)


func _play_anim(anim_name: String) -> void:
	if _dir_sprite != null:
		var bases: Array[String] = [anim_name, "idle"]
		match anim_name:
			"walk": bases = ["walking", "running", "idle"]
			"run": bases = ["running", "walking", "idle"]
			"death": bases = ["death"]
		var dir: String = "west" if _facing_left else "east"
		if velocity.length() > 5.0:
			dir = SpriteSheetLoader.direction_from_vector(velocity)
		elif target != null and is_instance_valid(target):
			dir = SpriteSheetLoader.direction_from_vector(target.global_position - global_position)
		if anim_name == "attack" or anim_name == "death":
			_dir_sprite.restart_dir(bases, dir)
		else:
			_dir_sprite.play_dir(bases, dir)
		return
	if _anim_sprite == null or _anim_sprite.sprite_frames == null:
		return
	var sf: SpriteFrames = _anim_sprite.sprite_frames
	var chosen: String = anim_name
	if sf.has_animation(anim_name + "_side"):
		chosen = anim_name + "_side"
	if sf.has_animation(chosen) and _anim_sprite.animation != chosen:
		_anim_sprite.play(chosen)
	_anim_sprite.flip_h = _facing_left


## Desenhado pelo WorldOverlay (coordenadas globais, sem escurecer).
func draw_overlay(ci: CanvasItem) -> void:
	if not _overlay_active:
		_overlay_active = true
		if _name_label != null:
			_name_label.visible = false
		queue_redraw()
	var s: float = _scale
	var gp: Vector2 = global_position
	# Olhos brilhando no escuro
	if state != State.DEAD and _anim_sprite == null:
		var flip: float = -1.0 if _facing_left else 1.0
		var head: Vector2 = Vector2(17.0 * flip * s + _lunge * flip, -28.0 * s)
		var eye: Vector2 = gp + head + Vector2(3.0 * flip * s, -2.0 * s)
		var glow: Color = Color(1.0, 0.15, 0.1) if dog_type == DogType.ALPHA_WOLF else Color(1.0, 0.7, 0.25)
		ci.draw_circle(eye, 3.2 * s, Color(glow, 0.25))
		ci.draw_circle(eye, 1.5 * s, glow)
	if state == State.DEAD:
		return
	var top: float = -48.0 * s - 8.0
	var ratio: float = float(hp) / float(maxi(1, max_hp))
	WorldOverlay.draw_thin_bar(ci, gp + Vector2(0, top), 44.0, ratio, Color(0.8, 0.12, 0.1))
	WorldOverlay.draw_label(ci, gp + Vector2(0, top - 5.0), get_display_name(), 11, _level_color())
