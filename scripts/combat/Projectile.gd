## Projectile.gd
## Projétil simples (flecha, bola de fogo, leque). Persegue levemente o alvo (homing).
## Criado por código: Projectile.spawn(...)
class_name Projectile
extends Area3D

var speed: float = 18.0
var damage: int = 10
var damage_type: int = Enums.DamageType.PHYSICAL
var direction: Vector3 = Vector3.FORWARD
var target: EnemyDog = null
var max_distance: float = 25.0
var source: Node3D = null
var _travelled: float = 0.0


static func spawn(parent: Node, from: Vector3, dir: Vector3, dmg: int, dmg_type: int,
		homing_target: EnemyDog = null, color: Color = Color.WHITE, src: Node3D = null) -> Projectile:
	var p := Projectile.new()
	p.damage = dmg
	p.damage_type = dmg_type
	p.direction = dir.normalized()
	p.target = homing_target
	p.source = src
	p.collision_layer = 0
	p.collision_mask = Enums.LAYER_WORLD | Enums.LAYER_ENEMIES

	var cs := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.25
	cs.shape = sphere
	p.add_child(cs)

	var mesh := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.18
	sm.height = 0.36
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.0
	sm.material = mat
	mesh.mesh = sm
	p.add_child(mesh)

	parent.add_child(p)
	p.global_position = from
	return p


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	# Homing: corrige a direção em direção ao alvo se ele ainda estiver vivo.
	if is_instance_valid(target) and target.is_alive():
		var to_target := (target.global_position + Vector3.UP * 0.5) - global_position
		direction = direction.lerp(to_target.normalized(), clampf(delta * 8.0, 0.0, 1.0)).normalized()
	var step := speed * delta
	global_position += direction * step
	_travelled += step
	if _travelled >= max_distance:
		queue_free()


func _on_body_entered(body: Node3D) -> void:
	if body is EnemyDog:
		var enemy := body as EnemyDog
		if enemy.is_alive():
			enemy.take_damage(damage, source, damage_type)
			queue_free()
	else:
		# Qualquer outra coisa na máscara é cenário (camada World).
		queue_free()
