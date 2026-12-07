## EnemyDog.gd
## Monstros caninos da zona de caça (Lv 1–10):
##   WILD_DOG   -> "Cão Selvagem" Lv 1–3, passivo (só ataca se for atacado)
##   ALPHA_WOLF -> "Lobo Alfa"    Lv 4–10, agressivo (ataca ao ver o jogador)
##
## IA = máquina de estados:
##   IDLE -> PATROL -> (detecta jogador) CHASE -> ATTACK
##   CHASE/ATTACK -> RETURN (jogador fugiu, entrou na cidade ou longe do spawn) -> IDLE
##   qualquer -> DEAD (XP, gold e itens no chão)
##
## Árvore (criada automaticamente se faltar):
## EnemyDog (CharacterBody3D)  <- este script, grupo "enemies"
##  ├─ CollisionShape3D
##  ├─ Visual (Node3D)         <- modelo (com AnimationPlayer opcional)
##  ├─ NameLabel (Label3D)     <- "Cão Selvagem Lv.2"
##  └─ HealthBar (Sprite3D + SubViewport com ProgressBar)
class_name EnemyDog
extends CharacterBody3D

signal died(enemy: EnemyDog)

enum DogType { WILD_DOG, ALPHA_WOLF }
enum State { IDLE, PATROL, CHASE, ATTACK, RETURN, DEAD }

const TYPE_DATA := {
	DogType.WILD_DOG: {
		"id": "wild_dog", "name": "Cão Selvagem", "min_level": 1, "max_level": 3,
		"hp_base": 50, "hp_per_level": 22, "atk_base": 12, "atk_per_level": 4,
		"def_base": 1, "def_per_level": 1, "xp_base": 18, "xp_per_level": 8,
		"gold_min": 2, "gold_max": 8, "walk_speed": 2.0, "run_speed": 4.2,
		"aggressive": false, "color": Color(0.55, 0.4, 0.25), "scale": 0.85,
	},
	DogType.ALPHA_WOLF: {
		"id": "alpha_wolf", "name": "Lobo Alfa", "min_level": 4, "max_level": 10,
		"hp_base": 120, "hp_per_level": 40, "atk_base": 28, "atk_per_level": 6,
		"def_base": 4, "def_per_level": 2, "xp_base": 45, "xp_per_level": 15,
		"gold_min": 8, "gold_max": 25, "walk_speed": 2.4, "run_speed": 5.2,
		"aggressive": true, "color": Color(0.35, 0.35, 0.4), "scale": 1.15,
	},
}

@export var dog_type: DogType = DogType.WILD_DOG
## 0 = nível aleatório dentro da faixa do tipo.
@export var level: int = 0
@export var detection_radius: float = 9.0
## Distância máxima do ponto de spawn antes de desistir da perseguição.
@export var leash_radius: float = 22.0
@export var attack_range: float = 1.8
@export var attack_cooldown: float = 1.4
@export var patrol_radius: float = 6.0

var data: Dictionary
var state: State = State.IDLE
var max_hp: int = 1
var hp: int = 1
var attack: int = 1
var defense: int = 0
var spawn_position: Vector3
var target: Player = null

var _gravity: float = 9.8
var _state_timer: float = 0.0
var _attack_timer: float = 0.0
var _patrol_point: Vector3
var _knockback: Vector3 = Vector3.ZERO
var _visual: Node3D
var _anim: AnimationPlayer
var _name_label: Label3D
var _hp_bar: ProgressBar
var _bar_sprite: Sprite3D


func _ready() -> void:
	add_to_group("enemies")
	collision_layer = Enums.LAYER_ENEMIES
	collision_mask = Enums.LAYER_WORLD
	_gravity = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
	data = TYPE_DATA[dog_type]
	if level <= 0:
		level = randi_range(data.min_level, data.max_level)
	_compute_stats()
	spawn_position = global_position
	_ensure_nodes()
	_update_health_bar()
	_enter_state(State.IDLE)


func _compute_stats() -> void:
	var lv := level - 1
	max_hp = int(data.hp_base) + int(data.hp_per_level) * lv
	hp = max_hp
	attack = int(data.atk_base) + int(data.atk_per_level) * lv
	defense = int(data.def_base) + int(data.def_per_level) * lv


func is_alive() -> bool:
	return state != State.DEAD


func get_display_name() -> String:
	return "%s Lv.%d" % [data.name, level]


# ===========================================================================
# Máquina de estados
# ===========================================================================
func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = 0.0
	_state_timer -= delta
	_attack_timer = maxf(0.0, _attack_timer - delta)

	var move_dir := Vector3.ZERO
	var speed := 0.0

	match state:
		State.IDLE:
			_play_anim("idle")
			if _try_detect_player():
				pass
			elif _state_timer <= 0.0:
				_patrol_point = _random_patrol_point()
				_enter_state(State.PATROL)

		State.PATROL:
			if _try_detect_player():
				pass
			else:
				var to_point := _flat(_patrol_point - global_position)
				if to_point.length() < 0.5 or _state_timer <= 0.0:
					_enter_state(State.IDLE)
				else:
					move_dir = to_point.normalized()
					speed = data.walk_speed
					_play_anim("walk")

		State.CHASE:
			if not _target_valid() or _too_far_from_home():
				_enter_state(State.RETURN)
			else:
				var to_target := _flat(target.global_position - global_position)
				if to_target.length() <= attack_range:
					_enter_state(State.ATTACK)
				else:
					move_dir = to_target.normalized()
					speed = data.run_speed
					_play_anim("run")

		State.ATTACK:
			if not _target_valid():
				_enter_state(State.RETURN)
			else:
				var to_target := _flat(target.global_position - global_position)
				_face(to_target)
				if to_target.length() > attack_range * 1.3:
					_enter_state(State.CHASE)
				elif _attack_timer <= 0.0:
					_attack_timer = attack_cooldown
					_play_anim("attack")
					_attack_lunge()
					# O dano acontece após um pequeno "wind-up".
					get_tree().create_timer(0.3, false).timeout.connect(_deal_damage)

		State.RETURN:
			var to_home := _flat(spawn_position - global_position)
			if to_home.length() < 0.8:
				hp = max_hp # regenera totalmente ao voltar (reset de aggro)
				_update_health_bar()
				_enter_state(State.IDLE)
			else:
				move_dir = to_home.normalized()
				speed = data.run_speed * 1.2
				_play_anim("run")

		State.DEAD:
			velocity.x = 0.0
			velocity.z = 0.0
			move_and_slide()
			return

	# Nunca entra na zona segura: se o próximo passo cair na cidade, desiste.
	if move_dir != Vector3.ZERO:
		var next_pos := global_position + move_dir * 0.8
		if GameManager.is_in_safe_zone(next_pos) and state != State.RETURN:
			move_dir = Vector3.ZERO
			_enter_state(State.RETURN)
		else:
			_face(move_dir)

	velocity.x = move_dir.x * speed + _knockback.x
	velocity.z = move_dir.z * speed + _knockback.z
	_knockback = _knockback.move_toward(Vector3.ZERO, 20.0 * delta)
	move_and_slide()


func _enter_state(new_state: State) -> void:
	state = new_state
	match new_state:
		State.IDLE:
			_state_timer = randf_range(2.0, 5.0)
			target = null if not _target_valid() else target
		State.PATROL:
			_state_timer = 8.0 # desiste se ficar preso
		State.RETURN:
			target = null


func _try_detect_player() -> bool:
	if not data.aggressive:
		return false
	var p := GameManager.player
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


func _random_patrol_point() -> Vector3:
	for i in 6:
		var offset := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized() * randf_range(1.5, patrol_radius)
		var p := spawn_position + offset
		if not GameManager.is_in_safe_zone(p):
			return p
	return spawn_position


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _face(dir: Vector3) -> void:
	if dir.length() > 0.01:
		_visual.rotation.y = atan2(-dir.x, -dir.z)


# ===========================================================================
# Combate
# ===========================================================================
func _deal_damage() -> void:
	if state != State.ATTACK or not _target_valid():
		return
	if global_position.distance_to(target.global_position) <= attack_range * 1.5:
		var dmg := int(attack * randf_range(0.85, 1.15))
		target.take_damage(dmg, self)


## Recebe dano do jogador. Retorna o dano efetivo.
func take_damage(amount: int, attacker: Node3D = null, _damage_type: int = Enums.DamageType.PHYSICAL) -> int:
	if state == State.DEAD:
		return 0
	var dmg := maxi(1, amount - int(defense * 0.5))
	hp = maxi(0, hp - dmg)
	_update_health_bar()
	FloatingText.spawn(get_parent(), global_position + Vector3.UP * 1.6, str(dmg), Color.WHITE)
	_hit_flash()
	if hp <= 0:
		_die(attacker)
		return dmg
	# Qualquer cão (mesmo passivo) revida quando atacado.
	if attacker is Player and state != State.RETURN:
		target = attacker as Player
		if state != State.ATTACK:
			_enter_state(State.CHASE)
	return dmg


func apply_knockback(force: Vector3) -> void:
	if state != State.DEAD:
		_knockback = force


func _die(_killer: Node3D) -> void:
	_enter_state(State.DEAD)
	_play_anim("death")
	# Desativa colisões fora do "flush" de física (pode estar dentro de um callback).
	set_deferred("collision_layer", 0)
	remove_from_group("enemies")
	_bar_sprite.visible = false

	# Recompensas: XP direto ao jogador, Gold e itens no chão.
	# (killer fica disponível para futuras regras de party/"quem deu mais dano")
	var xp := int(data.xp_base) + int(data.xp_per_level) * (level - 1)
	GameManager.add_xp(GameManager.calc_kill_xp(xp, level))
	EventBus.enemy_killed.emit(String(data.id), level, global_position)
	_spawn_loot.call_deferred(global_position)
	died.emit(self)

	# Animação simples de morte + remoção.
	var tw := create_tween()
	tw.tween_property(_visual, "rotation:z", deg_to_rad(90.0), 0.3)
	tw.tween_interval(1.0)
	tw.tween_property(_visual, "scale", Vector3(0.01, 0.01, 0.01), 0.3)
	tw.tween_callback(queue_free)


func _spawn_loot(pos: Vector3) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var gold := randi_range(data.gold_min, data.gold_max) + level
	LootDrop.spawn_gold(parent, pos, gold)
	for item in ItemDatabase.roll_loot(level):
		LootDrop.spawn_item(parent, pos, item)


func _attack_lunge() -> void:
	if _anim != null:
		return
	var tw := create_tween()
	var body := _visual.get_node_or_null("Body") as Node3D
	if body == null:
		return
	tw.tween_property(body, "position:z", -0.35, 0.1)
	tw.tween_property(body, "position:z", 0.0, 0.2)


func _hit_flash() -> void:
	var tw := create_tween()
	tw.tween_property(_visual, "scale", Vector3.ONE * float(data.scale) * 1.15, 0.05)
	tw.tween_property(_visual, "scale", Vector3.ONE * float(data.scale), 0.1)


# ===========================================================================
# Visual: modelo placeholder, nome e barra de vida flutuante
# ===========================================================================
func _ensure_nodes() -> void:
	if get_node_or_null("CollisionShape3D") == null:
		var cs := CollisionShape3D.new()
		cs.name = "CollisionShape3D"
		var shape := CapsuleShape3D.new()
		shape.radius = 0.4 * float(data.scale)
		shape.height = 1.0 * float(data.scale)
		cs.shape = shape
		cs.position.y = 0.5 * float(data.scale)
		add_child(cs)

	_visual = get_node_or_null("Visual") as Node3D
	if _visual == null:
		_visual = Node3D.new()
		_visual.name = "Visual"
		add_child(_visual)
		_build_placeholder_dog()
	_visual.scale = Vector3.ONE * float(data.scale)
	var anims := _visual.find_children("*", "AnimationPlayer", true, false)
	if not anims.is_empty():
		_anim = anims[0] as AnimationPlayer

	var top := 1.5 * float(data.scale)
	_name_label = Label3D.new()
	_name_label.name = "NameLabel"
	_name_label.text = get_display_name()
	_name_label.font_size = 34
	_name_label.outline_size = 8
	_name_label.pixel_size = 0.006
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.position.y = top + 0.25
	_name_label.modulate = _level_color()
	add_child(_name_label)

	_build_health_bar(top)


## Cor do nome conforme a diferença de nível (verde = fácil, vermelho = perigoso).
func _level_color() -> Color:
	var diff := level - GameManager.level
	if diff >= 3:
		return Color(1.0, 0.3, 0.3)
	if diff >= 1:
		return Color(1.0, 0.75, 0.3)
	if diff <= -3:
		return Color(0.6, 0.6, 0.6)
	return Color(0.5, 1.0, 0.5)


## Barra de vida: SubViewport com ProgressBar renderizada num Sprite3D billboard.
func _build_health_bar(height: float) -> void:
	var vp := SubViewport.new()
	vp.name = "HealthBarViewport"
	vp.size = Vector2i(160, 22)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(vp)

	_hp_bar = ProgressBar.new()
	_hp_bar.show_percentage = false
	_hp_bar.size = Vector2(160, 22)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.75)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.85, 0.15, 0.15)
	_hp_bar.add_theme_stylebox_override("background", bg)
	_hp_bar.add_theme_stylebox_override("fill", fill)
	vp.add_child(_hp_bar)

	_bar_sprite = Sprite3D.new()
	_bar_sprite.name = "HealthBar"
	_bar_sprite.texture = vp.get_texture()
	_bar_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bar_sprite.pixel_size = 0.006
	_bar_sprite.position.y = height
	add_child(_bar_sprite)


func _update_health_bar() -> void:
	if _hp_bar == null:
		return
	_hp_bar.max_value = max_hp
	_hp_bar.value = hp


## Cachorro feito de caixas: corpo, cabeça, focinho, orelhas, patas e rabo. Frente = -Z.
func _build_placeholder_dog() -> void:
	var c: Color = data.color
	var body := Node3D.new()
	body.name = "Body"
	_visual.add_child(body)
	_box(body, Vector3(0.45, 0.4, 0.95), Vector3(0, 0.55, 0), c)                 # tronco
	_box(body, Vector3(0.38, 0.36, 0.38), Vector3(0, 0.8, -0.6), c)              # cabeça
	_box(body, Vector3(0.2, 0.16, 0.24), Vector3(0, 0.72, -0.86), c.darkened(0.3)) # focinho
	_box(body, Vector3(0.08, 0.16, 0.06), Vector3(0.12, 1.04, -0.55), c.darkened(0.2))
	_box(body, Vector3(0.08, 0.16, 0.06), Vector3(-0.12, 1.04, -0.55), c.darkened(0.2))
	_box(body, Vector3(0.08, 0.08, 0.45), Vector3(0, 0.7, 0.65), c.darkened(0.1)) # rabo
	for x: float in [-0.15, 0.15]:
		for z: float in [-0.32, 0.32]:
			_box(body, Vector3(0.12, 0.4, 0.12), Vector3(x, 0.2, z), c.darkened(0.25))
	# Olhos vermelhos para o Lobo Alfa.
	if dog_type == DogType.ALPHA_WOLF:
		_box(body, Vector3(0.06, 0.05, 0.02), Vector3(0.09, 0.86, -0.8), Color(1, 0.1, 0.1))
		_box(body, Vector3(0.06, 0.05, 0.02), Vector3(-0.09, 0.86, -0.8), Color(1, 0.1, 0.1))


func _box(parent: Node3D, box_size: Vector3, pos: Vector3, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = box_size
	mi.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)


func _play_anim(anim_name: String) -> void:
	if _anim and _anim.has_animation(anim_name) and _anim.current_animation != anim_name:
		_anim.play(anim_name, 0.15)
