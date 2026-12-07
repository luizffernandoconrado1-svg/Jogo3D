## Projectile.gd
## Projétil 2D (flecha, bola de fogo, leque) com leve perseguição ao alvo.
class_name Projectile
extends Area2D

var speed: float = 520.0
var damage: int = 10
var damage_type: int = Enums.DamageType.PHYSICAL
var direction: Vector2 = Vector2.RIGHT
var target: EnemyDog = null
var max_distance: float = 500.0
var source: Node2D = null
var color: Color = Color.WHITE
var _travelled: float = 0.0


static func spawn(parent: Node, from: Vector2, dir: Vector2, dmg: int, dmg_type: int,
		homing_target: EnemyDog = null, c: Color = Color.WHITE, src: Node2D = null) -> Projectile:
	var p: Projectile = Projectile.new()
	p.damage = dmg
	p.damage_type = dmg_type
	p.direction = dir.normalized() if dir.length() > 0.001 else Vector2.RIGHT
	p.target = homing_target
	p.source = src
	p.color = c
	p.collision_layer = 0
	p.collision_mask = Enums.LAYER_WORLD | Enums.LAYER_ENEMIES
	p.z_index = 20
	var cs: CollisionShape2D = CollisionShape2D.new()
	var circle: CircleShape2D = CircleShape2D.new()
	circle.radius = 7.0
	cs.shape = circle
	p.add_child(cs)
	parent.add_child(p)
	p.global_position = from
	return p


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	rotation = direction.angle()


func _physics_process(delta: float) -> void:
	if is_instance_valid(target) and target.is_alive():
		var to_target: Vector2 = target.global_position + Vector2(0, -12) - global_position
		direction = direction.lerp(to_target.normalized(), clampf(delta * 8.0, 0.0, 1.0)).normalized()
		rotation = direction.angle()
	var step: float = speed * delta
	global_position += direction * step
	_travelled += step
	if _travelled >= max_distance:
		queue_free()


func _draw() -> void:
	# Corpo alongado na direção do movimento (rotation já aponta para frente).
	draw_line(Vector2(-12, 0), Vector2(6, 0), Color(color, 0.5), 6.0)
	draw_circle(Vector2(6, 0), 6.0, color)
	draw_circle(Vector2(6, 0), 3.0, Color.WHITE)


func _on_body_entered(body: Node2D) -> void:
	if body is EnemyDog:
		var enemy: EnemyDog = body as EnemyDog
		if enemy.is_alive():
			enemy.take_damage(damage, source, damage_type)
			queue_free()
	else:
		queue_free() # cenário (camada World)
