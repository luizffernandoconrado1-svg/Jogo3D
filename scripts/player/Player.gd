## Player.gd
## Personagem jogável: movimentação mobile relativa à câmera, atributos por classe,
## combo de 3 golpes, 4 habilidades, interação, morte/renascimento e "paper doll"
## (troca visual de equipamentos no Skeleton3D).
##
## Árvore esperada (tudo que faltar é criado automaticamente como placeholder):
## Player (CharacterBody3D)  <- este script
##  ├─ CollisionShape3D       (CapsuleShape3D r=0.4 h=1.8, y=0.9)
##  ├─ Visual (Node3D)        (gira para a direção do movimento)
##  │   └─ Model (seu .glb com Skeleton3D + AnimationPlayer)  [opcional]
##  └─ NameLabel (Label3D)
class_name Player
extends CharacterBody3D

signal hp_changed(hp: int, max_hp: int)
signal mp_changed(mp: int, max_mp: int)
signal interact_target_changed(target: Node)
signal died
signal respawned

const COMBO_MULTIPLIERS: Array[float] = [1.0, 1.15, 1.6]
const BASE_ATTACK_INTERVAL := 0.55
const SKILL_COUNT := 4
const MELEE_SLOTS := [Enums.EquipSlot.WEAPON, Enums.EquipSlot.SHIELD]
## Nomes das malhas "peladas" do seu modelo que devem sumir quando o slot é equipado.
const BASE_PART_NAMES := {
	Enums.EquipSlot.ARMOR: "Base_Torso",
	Enums.EquipSlot.HELMET: "Base_Hair",
	Enums.EquipSlot.PANTS: "Base_Legs",
	Enums.EquipSlot.GLOVES: "Base_Hands",
	Enums.EquipSlot.BOOTS: "Base_Feet",
}

@export_group("Movimento")
@export var rotation_speed: float = 12.0
@export var acceleration: float = 30.0
@export_group("Combate")
@export var auto_target_range_melee: float = 6.0
@export var interact_range: float = 3.0
@export var respawn_delay: float = 4.0
@export_group("Modelo 3D (opcional)")
## Nome dos ossos usados para anexar arma/escudo (depende do seu rig).
@export var weapon_bone_name: String = "hand.R"
@export var shield_bone_name: String = "hand.L"

# --- Estado ---
var stats: Dictionary = {}
var hp: int = 1
var mp: int = 0
var is_dead: bool = false
var in_safe_zone: bool = false
var class_info: Dictionary = {}
var skills: Array = []
var skill_cooldowns: Array[float] = [0.0, 0.0, 0.0, 0.0]
## stat -> {"value": float, "time": float}
var buffs: Dictionary = {}
var controls: MobileControls = null

var _combo_step: int = 0
var _attack_timer: float = 0.0
var _combo_reset_timer: float = 0.0
var _queued_attack: bool = false
var _time_since_hit: float = 99.0
var _regen_accum: float = 0.0
var _interact_scan: float = 0.0
var _interact_target: Node = null
var _gravity: float = 9.8

var _visual: Node3D
var _skeleton: Skeleton3D
var _anim: AnimationPlayer
var _name_label: Label3D
var _equip_nodes: Dictionary = {}   # slot -> Node3D
var _hand_r: Node3D                 # pontos de encaixe dos placeholders
var _hand_l: Node3D


# ===========================================================================
# Inicialização
# ===========================================================================
func _ready() -> void:
	add_to_group("player")
	collision_layer = Enums.LAYER_PLAYER
	collision_mask = Enums.LAYER_WORLD | Enums.LAYER_NPCS
	_gravity = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
	_ensure_nodes()

	GameManager.player = self
	class_info = GameManager.get_class_info()
	skills = SkillLibrary.get_skills(GameManager.char_class)

	InventoryManager.equipment_changed.connect(_on_equipment_changed)
	GameManager.stats_changed.connect(recalculate_stats)
	GameManager.level_up.connect(_on_level_up)

	recalculate_stats()
	hp = stats.max_hp
	mp = stats.max_mp
	_emit_bars()
	for slot in Enums.EQUIP_SLOTS:
		_update_equipment_visual(slot)
	_update_name_label()


func _exit_tree() -> void:
	if GameManager.player == self:
		GameManager.player = null


## Conecta os sinais dos controles touch (chamado pelo MainWorld).
func bind_controls(c: MobileControls) -> void:
	controls = c
	c.attack_pressed.connect(try_attack)
	c.skill_pressed.connect(use_skill)
	c.interact_pressed.connect(interact)
	c.potion_pressed.connect(_on_potion_pressed)
	c.set_skill_labels(skills)


func _ensure_nodes() -> void:
	if get_node_or_null("CollisionShape3D") == null:
		var cs := CollisionShape3D.new()
		cs.name = "CollisionShape3D"
		var cap := CapsuleShape3D.new()
		cap.radius = 0.4
		cap.height = 1.8
		cs.shape = cap
		cs.position.y = 0.9
		add_child(cs)

	_visual = get_node_or_null("Visual") as Node3D
	if _visual == null:
		_visual = Node3D.new()
		_visual.name = "Visual"
		add_child(_visual)

	# Procura um Skeleton3D / AnimationPlayer em qualquer modelo importado dentro de Visual.
	var skels := _visual.find_children("*", "Skeleton3D", true, false)
	if not skels.is_empty():
		_skeleton = skels[0] as Skeleton3D
	var anims := _visual.find_children("*", "AnimationPlayer", true, false)
	if not anims.is_empty():
		_anim = anims[0] as AnimationPlayer
	if _skeleton == null:
		_build_placeholder_body()

	_name_label = get_node_or_null("NameLabel") as Label3D
	if _name_label == null:
		_name_label = Label3D.new()
		_name_label.name = "NameLabel"
		_name_label.position.y = 2.3
		_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_name_label.font_size = 36
		_name_label.outline_size = 8
		_name_label.pixel_size = 0.006
		_name_label.no_depth_test = true
		add_child(_name_label)


## Corpo provisório "pelado" (pele + roupa íntima) feito de primitivas.
func _build_placeholder_body() -> void:
	var skin := Color(0.93, 0.76, 0.62)
	var underwear := Color(0.95, 0.95, 0.95)
	_add_box(_visual, "Base_Torso", Vector3(0.55, 0.65, 0.3), Vector3(0, 1.2, 0), skin)
	_add_box(_visual, "Base_Underwear", Vector3(0.56, 0.22, 0.31), Vector3(0, 0.82, 0), underwear)
	_add_box(_visual, "Base_Legs", Vector3(0.5, 0.72, 0.26), Vector3(0, 0.36, 0), skin)
	_add_box(_visual, "Base_ArmR", Vector3(0.16, 0.62, 0.16), Vector3(0.38, 1.2, 0), skin)
	_add_box(_visual, "Base_ArmL", Vector3(0.16, 0.62, 0.16), Vector3(-0.38, 1.2, 0), skin)
	var head := _add_box(_visual, "Base_Head", Vector3(0.34, 0.36, 0.34), Vector3(0, 1.72, 0), skin)
	# "Nariz" para indicar para onde o personagem olha (-Z é a frente).
	_add_box(head, "Nose", Vector3(0.08, 0.08, 0.1), Vector3(0, 0, -0.2), skin.darkened(0.2))
	_hand_r = Node3D.new()
	_hand_r.position = Vector3(0.4, 0.9, -0.1)
	_visual.add_child(_hand_r)
	_hand_l = Node3D.new()
	_hand_l.position = Vector3(-0.45, 1.1, -0.05)
	_visual.add_child(_hand_l)


func _add_box(parent: Node3D, node_name: String, box_size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var box := BoxMesh.new()
	box.size = box_size
	mi.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


# ===========================================================================
# Atributos
# ===========================================================================
## Recalcula status: base da classe + nível + equipamentos (GameManager) + buffs.
func recalculate_stats() -> void:
	stats = GameManager.compute_stats()
	for stat in buffs.keys():
		var value: float = buffs[stat].value
		if stat == "attack_power":
			stats.attack = int(stats.attack * value)
			stats.magic_attack = int(stats.magic_attack * value)
		elif stats.has(stat):
			if typeof(stats[stat]) == TYPE_INT:
				stats[stat] = int(stats[stat] * value)
			else:
				stats[stat] = stats[stat] * value
	hp = clampi(hp, 0, stats.max_hp)
	mp = clampi(mp, 0, stats.max_mp)
	_emit_bars()


func get_attack_power(damage_type: int) -> int:
	return stats.magic_attack if damage_type == Enums.DamageType.MAGIC else stats.attack


func add_buff(stat: String, value: float, duration: float) -> void:
	buffs[stat] = {"value": value, "time": duration}
	recalculate_stats()


func _emit_bars() -> void:
	if stats.is_empty():
		return
	hp_changed.emit(hp, stats.max_hp)
	mp_changed.emit(mp, stats.max_mp)


func _on_level_up(_lv: int) -> void:
	recalculate_stats()
	hp = stats.max_hp
	mp = stats.max_mp
	_emit_bars()
	_update_name_label()
	FloatingText.spawn(get_parent(), global_position + Vector3.UP * 2.6, "LEVEL UP!", Color.GOLD, 72)


func _update_name_label() -> void:
	_name_label.text = "%s  Lv.%d" % [GameManager.nickname, GameManager.level]


func set_in_safe_zone(value: bool) -> void:
	in_safe_zone = value
	EventBus.safe_zone_changed.emit(value)


# ===========================================================================
# Loop principal
# ===========================================================================
func _physics_process(delta: float) -> void:
	_update_timers(delta)

	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = 0.0

	if is_dead:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	var input_vec := _get_move_input()
	var dir := _camera_relative(input_vec)
	var speed: float = stats.move_speed
	if _attack_timer > 0.0 and not class_info.ranged:
		speed *= 0.35 # anda devagar enquanto golpeia (sensação de peso)

	var target_vel := dir * speed
	velocity.x = move_toward(velocity.x, target_vel.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, target_vel.z, acceleration * delta)
	if dir.length() > 0.05:
		_face_direction(dir, delta)
		if _attack_timer <= 0.0:
			_play_anim("run")
	elif _attack_timer <= 0.0:
		_play_anim("idle")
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
	for i in skill_cooldowns.size():
		skill_cooldowns[i] = maxf(0.0, skill_cooldowns[i] - delta)

	# Buffs
	var expired: Array = []
	for stat in buffs.keys():
		buffs[stat].time -= delta
		if buffs[stat].time <= 0.0:
			expired.append(stat)
	if not expired.is_empty():
		for stat in expired:
			buffs.erase(stat)
		recalculate_stats()
		EventBus.message("Um efeito terminou.", Color.LIGHT_GRAY)

	# Regeneração (a cada 1 s). Mais rápida dentro da cidade / fora de combate.
	_regen_accum += delta
	if _regen_accum >= 1.0 and not is_dead:
		_regen_accum = 0.0
		var hp_rate := 0.05 if in_safe_zone else (0.015 if _time_since_hit > 6.0 else 0.0)
		var new_hp := mini(stats.max_hp, hp + int(ceil(stats.max_hp * hp_rate)))
		var new_mp := mini(stats.max_mp, mp + int(ceil(stats.max_mp * 0.02)))
		if new_hp != hp or new_mp != mp:
			hp = new_hp
			mp = new_mp
			_emit_bars()


# ===========================================================================
# Movimento
# ===========================================================================
## Vetor 2D de entrada: joystick virtual + teclado (setas/WASD) para testar no PC.
func _get_move_input() -> Vector2:
	var v := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if Input.is_physical_key_pressed(KEY_A): v.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D): v.x += 1.0
	if Input.is_physical_key_pressed(KEY_W): v.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S): v.y += 1.0
	if controls != null:
		var joy := controls.get_move_vector()
		if joy.length() > v.length():
			v = joy
	return v.limit_length(1.0)


## Converte a entrada 2D em direção 3D relativa à câmera (para frente = para onde a câmera olha).
func _camera_relative(input_vec: Vector2) -> Vector3:
	if input_vec == Vector2.ZERO:
		return Vector3.ZERO
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return Vector3(input_vec.x, 0.0, input_vec.y)
	var forward := -cam.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right := cam.global_basis.x
	right.y = 0.0
	right = right.normalized()
	return (right * input_vec.x + forward * -input_vec.y).limit_length(1.0)


func _face_direction(dir: Vector3, delta: float) -> void:
	var target_angle := atan2(-dir.x, -dir.z)
	_visual.rotation.y = lerp_angle(_visual.rotation.y, target_angle, clampf(rotation_speed * delta, 0.0, 1.0))


func _face_instant(world_point: Vector3) -> void:
	var d := world_point - global_position
	d.y = 0.0
	if d.length() > 0.01:
		_visual.rotation.y = atan2(-d.x, -d.z)


func get_forward() -> Vector3:
	return -_visual.global_basis.z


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

	var attack_range: float = class_info.attack_range
	var target := find_nearest_enemy(maxf(attack_range, auto_target_range_melee))
	if target != null:
		_face_instant(target.global_position) # auto-mira

	var interval: float = BASE_ATTACK_INTERVAL / float(stats.attack_speed)
	var step := _combo_step
	_attack_timer = interval * (1.35 if step == 2 else 1.0)
	_combo_reset_timer = _attack_timer + 0.6
	_combo_step = (_combo_step + 1) % 3

	_play_anim("attack%d" % (step + 1))
	_placeholder_attack_anim(step)
	# O dano sai no "meio" da animação.
	get_tree().create_timer(interval * 0.35, false).timeout.connect(_perform_basic_hit.bind(step, target))


func _perform_basic_hit(step: int, target: Variant) -> void:
	if is_dead:
		return
	var dmg_type: int = class_info.damage_type
	var power := get_attack_power(dmg_type)
	var mult: float = COMBO_MULTIPLIERS[step]
	if class_info.ranged:
		var enemy: EnemyDog = target if (is_instance_valid(target) and (target as EnemyDog).is_alive()) else null
		var dir := get_forward()
		if enemy != null:
			dir = (enemy.global_position + Vector3.UP * 0.5) - (global_position + Vector3.UP * 1.2)
		var color := Color(0.6, 0.6, 1.0) if dmg_type == Enums.DamageType.MAGIC else Color(0.9, 0.85, 0.6)
		var p := Projectile.spawn(get_parent(), global_position + Vector3.UP * 1.2 + get_forward() * 0.5,
			dir, roll_damage(power, mult), dmg_type, enemy, color, self)
		p.max_distance = float(class_info.attack_range) + 4.0
	else:
		var forward := get_forward()
		for e: EnemyDog in get_enemies_in_radius(global_position, class_info.attack_range):
			var to_e := e.global_position - global_position
			to_e.y = 0.0
			# Cone frontal de ~140° (dot > 0.35) ou inimigo colado no jogador.
			if to_e.length() < 0.8 or forward.dot(to_e.normalized()) > 0.35:
				e.take_damage(roll_damage(power, mult), self, dmg_type)
				if step == 2:
					e.apply_knockback(to_e.normalized() * 6.0)


## Dano com variação de ±10% e 8% de chance de crítico (x1.5).
func roll_damage(power: int, mult: float) -> int:
	var dmg := power * mult * randf_range(0.9, 1.1)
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
	if mp < int(sk.mp_cost):
		EventBus.message("MP insuficiente!", Color(0.5, 0.6, 1.0))
		return
	mp -= int(sk.mp_cost)
	skill_cooldowns[index] = sk.cooldown
	_emit_bars()
	FloatingText.spawn(get_parent(), global_position + Vector3.UP * 2.6, sk.name, Color(1, 0.9, 0.5), 40)
	_execute_skill(sk)


func get_skill_cooldown_ratio(index: int) -> float:
	if index < 0 or index >= skills.size():
		return 0.0
	return skill_cooldowns[index] / float(skills[index].cooldown)


func _execute_skill(sk: Dictionary) -> void:
	var dmg_type: int = sk.get("damage_type", class_info.damage_type)
	var power := get_attack_power(dmg_type)
	var target := find_nearest_enemy(float(sk.get("range", class_info.attack_range + 8.0)))
	if target != null:
		_face_instant(target.global_position)
	_play_anim("skill")

	match String(sk.type):
		"aoe_self":
			_placeholder_attack_anim(2)
			_damage_area(global_position, sk.radius, power, sk.damage_mult, dmg_type)
			_spawn_ring(global_position, sk.radius, Color(1.0, 0.6, 0.2))
		"dash_aoe":
			var dir := get_forward()
			move_and_collide(dir * float(sk.dash_distance)) # para ao bater em paredes
			_damage_area(global_position, sk.radius, power, sk.damage_mult, dmg_type)
			_spawn_ring(global_position, sk.radius, Color(1.0, 0.4, 0.2))
		"projectile":
			_fire_skill_projectile(target, power, sk)
		"multi_projectile":
			for k in int(sk.count):
				get_tree().create_timer(0.15 * k, false).timeout.connect(_fire_skill_projectile.bind(target, power, sk))
		"aoe_target":
			var center := global_position + get_forward() * 4.0
			if target != null:
				center = target.global_position
			_damage_area(center, sk.radius, power, sk.damage_mult, dmg_type)
			_spawn_ring(center, sk.radius, Color(0.6, 0.5, 1.0) if dmg_type == Enums.DamageType.MAGIC else Color(1, 1, 0.5))
		"heal":
			var amount := int(stats.max_hp * float(sk.heal_percent) + stats.magic_attack * float(sk.heal_magic_mult))
			heal(amount, 0)
			_spawn_ring(global_position, 2.0, Color(0.4, 1.0, 0.5))
		"buff":
			add_buff(sk.stat, sk.value, sk.duration)
			_spawn_ring(global_position, 1.5, Color(0.5, 0.9, 1.0))
			EventBus.message("%s ativo por %ds" % [sk.name, int(sk.duration)], Color(0.5, 0.9, 1.0))


func _fire_skill_projectile(target: Variant, power: int, sk: Dictionary) -> void:
	if is_dead:
		return
	var enemy: EnemyDog = target if (is_instance_valid(target) and (target as EnemyDog).is_alive()) else null
	var origin := global_position + Vector3.UP * 1.2 + get_forward() * 0.5
	var dir := get_forward()
	if enemy != null:
		dir = (enemy.global_position + Vector3.UP * 0.5) - origin
	var p := Projectile.spawn(get_parent(), origin, dir, roll_damage(power, sk.damage_mult),
		sk.damage_type, enemy, sk.get("color", Color.WHITE), self)
	p.speed = 22.0


func _damage_area(center: Vector3, radius: float, power: int, mult: float, dmg_type: int) -> void:
	for e: EnemyDog in get_enemies_in_radius(center, radius):
		e.take_damage(roll_damage(power, mult), self, dmg_type)


## Efeito visual simples: anel no chão que expande e some.
func _spawn_ring(center: Vector3, radius: float, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = 0.05
	mi.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color, 0.5)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	get_parent().add_child(mi)
	mi.global_position = center + Vector3.UP * 0.05
	mi.scale = Vector3(0.2, 1, 0.2)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE, 0.25)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.35)
	tw.tween_callback(mi.queue_free)


# ===========================================================================
# Busca de inimigos
# ===========================================================================
func find_nearest_enemy(max_range: float) -> EnemyDog:
	var best: EnemyDog = null
	var best_d := max_range
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as EnemyDog
		if e == null or not e.is_alive():
			continue
		var d := global_position.distance_to(e.global_position)
		if d <= best_d:
			best_d = d
			best = e
	return best


func get_enemies_in_radius(center: Vector3, radius: float) -> Array[EnemyDog]:
	var result: Array[EnemyDog] = []
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as EnemyDog
		if e != null and e.is_alive() and center.distance_to(e.global_position) <= radius:
			result.append(e)
	return result


# ===========================================================================
# Dano / cura / morte
# ===========================================================================
## Retorna o dano efetivo recebido.
func take_damage(amount: int, _attacker: Node3D = null) -> int:
	if is_dead or in_safe_zone:
		return 0
	var dmg := maxi(1, amount - int(stats.defense * 0.5))
	hp = maxi(0, hp - dmg)
	_time_since_hit = 0.0
	_emit_bars()
	FloatingText.spawn(get_parent(), global_position + Vector3.UP * 2.0, str(dmg), Color(1.0, 0.3, 0.3))
	_hit_flash()
	if hp <= 0:
		die()
	return dmg


func heal(hp_amount: int, mp_amount: int) -> void:
	if is_dead:
		return
	if hp_amount > 0:
		hp = mini(stats.max_hp, hp + hp_amount)
		FloatingText.spawn(get_parent(), global_position + Vector3.UP * 2.0, "+%d" % hp_amount, Color(0.3, 1.0, 0.4))
	if mp_amount > 0:
		mp = mini(stats.max_mp, mp + mp_amount)
		FloatingText.spawn(get_parent(), global_position + Vector3.UP * 2.2, "+%d" % mp_amount, Color(0.4, 0.6, 1.0))
	_emit_bars()


func die() -> void:
	if is_dead:
		return
	is_dead = true
	hp = 0
	_emit_bars()
	_play_anim("death")
	if _anim == null:
		create_tween().tween_property(_visual, "rotation:x", deg_to_rad(-90.0), 0.4)
	EventBus.message("Você morreu! Renascendo na cidade...", Color.TOMATO)
	EventBus.player_died.emit()
	died.emit()
	get_tree().create_timer(respawn_delay).timeout.connect(respawn)


func respawn() -> void:
	global_position = GameManager.respawn_position
	velocity = Vector3.ZERO
	_visual.rotation = Vector3.ZERO
	is_dead = false
	buffs.clear()
	recalculate_stats()
	hp = stats.max_hp
	mp = stats.max_mp
	_emit_bars()
	_play_anim("idle")
	EventBus.player_respawned.emit()
	respawned.emit()


func _hit_flash() -> void:
	var tw := create_tween()
	tw.tween_property(_visual, "scale", Vector3(1.1, 0.9, 1.1), 0.05)
	tw.tween_property(_visual, "scale", Vector3.ONE, 0.1)


func is_alive() -> bool:
	return not is_dead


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


func get_interact_target() -> Node:
	return _interact_target


func _update_interact_target() -> void:
	var best: Node3D = null
	var best_d := interact_range
	for node in get_tree().get_nodes_in_group("interactable"):
		var n := node as Node3D
		if n == null:
			continue
		var d := global_position.distance_to(n.global_position)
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
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_SPACE, KEY_J: try_attack()
		KEY_1: use_skill(0)
		KEY_2: use_skill(1)
		KEY_3: use_skill(2)
		KEY_4: use_skill(3)
		KEY_E: interact()
		KEY_Q: _on_potion_pressed(true)
		KEY_R: _on_potion_pressed(false)


# ===========================================================================
# Equipamentos (paper doll)
# ===========================================================================
func _on_equipment_changed(slot: int) -> void:
	recalculate_stats()
	_update_equipment_visual(slot)


## Troca o visual do slot:
##  - Com Skeleton3D + item.equip_scene/equip_mesh: anexa a malha real ao esqueleto.
##  - Sem arte 3D: cria uma peça provisória colorida (placeholder).
func _update_equipment_visual(slot: int) -> void:
	if _equip_nodes.has(slot):
		var old: Node = _equip_nodes[slot]
		if is_instance_valid(old):
			old.queue_free()
		_equip_nodes.erase(slot)

	var item := InventoryManager.get_equipped(slot)
	_set_base_part_visible(slot, item == null)
	if item == null:
		return

	var node: Node3D = null
	if _skeleton != null:
		if slot in MELEE_SLOTS and item.equip_scene != null:
			node = _attach_to_bone(item.equip_scene, weapon_bone_name if slot == Enums.EquipSlot.WEAPON else shield_bone_name)
		elif item.equip_scene != null:
			node = _attach_skinned_scene(item.equip_scene)
		elif item.equip_mesh != null:
			var mi := MeshInstance3D.new()
			mi.mesh = item.equip_mesh
			_skeleton.add_child(mi)
			mi.skeleton = mi.get_path_to(_skeleton)
			node = mi
	if node == null:
		node = _build_placeholder_equipment(slot, item)
	_equip_nodes[slot] = node


## Arma/escudo: cena anexada a um osso via BoneAttachment3D.
func _attach_to_bone(scene: PackedScene, bone: String) -> Node3D:
	var ba := BoneAttachment3D.new()
	ba.bone_name = bone
	_skeleton.add_child(ba)
	ba.add_child(scene.instantiate())
	return ba


## Armadura/elmo/etc.: .glb exportado com o MESMO rig. Copiamos as MeshInstance3D
## para dentro do nosso Skeleton3D, mantendo o Skin (pesos dos ossos).
func _attach_skinned_scene(scene: PackedScene) -> Node3D:
	var holder := Node3D.new()
	holder.name = "EquipHolder"
	_skeleton.add_child(holder)
	var inst := scene.instantiate()
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var src := m as MeshInstance3D
		var copy := MeshInstance3D.new()
		copy.mesh = src.mesh
		copy.skin = src.skin
		copy.material_override = src.material_override
		holder.add_child(copy)
		copy.skeleton = copy.get_path_to(_skeleton)
	inst.free()
	return holder


func _set_base_part_visible(slot: int, visible_value: bool) -> void:
	if not BASE_PART_NAMES.has(slot):
		return
	var part := _visual.find_child(BASE_PART_NAMES[slot], true, false) as Node3D
	# No placeholder as peças-base ficam sempre visíveis (a armadura cobre por fora).
	if part != null and _skeleton != null:
		part.visible = visible_value


func _build_placeholder_equipment(slot: int, item: ItemData) -> Node3D:
	var c := item.placeholder_color
	# Com modelo real (sem os pontos _hand_r/_hand_l), os placeholders vão no Visual.
	var hand_r: Node3D = _hand_r if _hand_r != null else _visual
	var hand_l: Node3D = _hand_l if _hand_l != null else _visual
	var root := Node3D.new()
	root.name = "Equip_%d" % slot
	match slot:
		Enums.EquipSlot.WEAPON:
			hand_r.add_child(root)
			match item.weapon_type:
				Enums.WeaponType.SWORD:
					_add_box(root, "Blade", Vector3(0.08, 0.08, 1.0), Vector3(0, 0, -0.5), c)
					_add_box(root, "Guard", Vector3(0.3, 0.06, 0.06), Vector3.ZERO, Color(0.5, 0.4, 0.2))
				Enums.WeaponType.STAFF:
					_add_box(root, "Shaft", Vector3(0.07, 1.5, 0.07), Vector3(0, 0.3, 0), Color(0.45, 0.3, 0.15))
					_add_box(root, "Orb", Vector3(0.2, 0.2, 0.2), Vector3(0, 1.1, 0), c)
				Enums.WeaponType.BOW:
					_add_box(root, "Bow", Vector3(0.06, 1.2, 0.08), Vector3(0, 0.2, -0.15), Color(0.5, 0.35, 0.15))
					_add_box(root, "String", Vector3(0.01, 1.15, 0.01), Vector3(0, 0.2, 0.0), Color.WHITE)
				_:
					_add_box(root, "Fan", Vector3(0.45, 0.35, 0.03), Vector3(0, 0.2, -0.1), c)
		Enums.EquipSlot.SHIELD:
			hand_l.add_child(root)
			_add_box(root, "Shield", Vector3(0.08, 0.6, 0.5), Vector3(-0.05, 0, 0), c)
		Enums.EquipSlot.ARMOR:
			_visual.add_child(root)
			_add_box(root, "Chest", Vector3(0.62, 0.62, 0.36), Vector3(0, 1.22, 0), c)
			_add_box(root, "Pauldron", Vector3(0.95, 0.14, 0.38), Vector3(0, 1.5, 0), c.darkened(0.2))
		Enums.EquipSlot.HELMET:
			_visual.add_child(root)
			_add_box(root, "Helmet", Vector3(0.4, 0.24, 0.4), Vector3(0, 1.86, 0), c)
		Enums.EquipSlot.PANTS:
			_visual.add_child(root)
			_add_box(root, "Pants", Vector3(0.54, 0.62, 0.3), Vector3(0, 0.5, 0), c.darkened(0.3))
		Enums.EquipSlot.GLOVES:
			_visual.add_child(root)
			_add_box(root, "GloveR", Vector3(0.2, 0.2, 0.2), Vector3(0.38, 0.88, 0), c)
			_add_box(root, "GloveL", Vector3(0.2, 0.2, 0.2), Vector3(-0.38, 0.88, 0), c)
		Enums.EquipSlot.BOOTS:
			_visual.add_child(root)
			_add_box(root, "BootR", Vector3(0.24, 0.2, 0.34), Vector3(0.13, 0.1, -0.03), c.darkened(0.4))
			_add_box(root, "BootL", Vector3(0.24, 0.2, 0.34), Vector3(-0.13, 0.1, -0.03), c.darkened(0.4))
	return root


# ===========================================================================
# Animação
# ===========================================================================
## Toca uma animação se o AnimationPlayer do modelo a possuir (nomes: idle, run,
## attack1, attack2, attack3, skill, death). Ignora silenciosamente se não existir.
func _play_anim(anim_name: String) -> void:
	if _anim == null or not _anim.has_animation(anim_name):
		return
	if _anim.current_animation != anim_name:
		_anim.play(anim_name, 0.15)


## Feedback visual provisório de golpe (sem modelo animado).
func _placeholder_attack_anim(step: int) -> void:
	if _anim != null or _hand_r == null:
		return
	var tw := create_tween()
	if step == 2:
		# 3º golpe: giro completo.
		var start := _visual.rotation.y
		tw.tween_property(_visual, "rotation:y", start + TAU, 0.25)
	else:
		var swing := -1.4 if step == 0 else 1.4
		tw.tween_property(_hand_r, "rotation:y", swing, 0.08)
		tw.tween_property(_hand_r, "rotation:y", 0.0, 0.15)
