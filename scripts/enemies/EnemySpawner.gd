## EnemySpawner.gd
## Mantém uma quantidade fixa de monstros numa área e os renasce após morrerem.
## Coloque vários spawners na zona de caça (nunca dentro da SafeZone).
class_name EnemySpawner
extends Node3D

@export var enemy_scene: PackedScene = preload("res://scenes/enemies/EnemyDog.tscn")
@export var dog_type: EnemyDog.DogType = EnemyDog.DogType.WILD_DOG
@export var max_alive: int = 4
@export var spawn_radius: float = 8.0
@export var respawn_time: float = 10.0
## 0 = usa a faixa padrão do tipo. Útil para criar áreas Lv 4–6 e Lv 7–10.
@export var min_level: int = 0
@export var max_level: int = 0

var _alive: int = 0


func _ready() -> void:
	for i in max_alive:
		_spawn_one()


func _spawn_one() -> void:
	if _alive >= max_alive or enemy_scene == null:
		return
	var enemy := enemy_scene.instantiate() as EnemyDog
	enemy.dog_type = dog_type
	if min_level > 0 and max_level >= min_level:
		enemy.level = randi_range(min_level, max_level)
	# Posição local antes de entrar na árvore: o inimigo usa isso como "casa".
	enemy.position = _random_point()
	enemy.died.connect(_on_enemy_died)
	add_child(enemy)
	_alive += 1


func _random_point() -> Vector3:
	for i in 8:
		var angle := randf() * TAU
		var r := sqrt(randf()) * spawn_radius
		var local := Vector3(cos(angle) * r, 0.5, sin(angle) * r)
		if not is_inside_tree() or not GameManager.is_in_safe_zone(to_global(local)):
			return local
	return Vector3(0, 0.5, 0)


func _on_enemy_died(_enemy: EnemyDog) -> void:
	_alive -= 1
	get_tree().create_timer(respawn_time, false).timeout.connect(_spawn_one)
