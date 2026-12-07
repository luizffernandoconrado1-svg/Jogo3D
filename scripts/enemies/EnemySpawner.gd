## EnemySpawner.gd
## Mantém uma quantidade fixa de cães numa área e os renasce após morrerem.
## Coloque os spawners na zona de caça (fora da SafeZone). Ative `y_sort_enabled`
## no spawner para os cães ficarem na ordem certa com o jogador.
class_name EnemySpawner
extends Node2D

@export var enemy_scene: PackedScene = preload("res://scenes/enemies/EnemyDog.tscn")
@export var dog_type: EnemyDog.DogType = EnemyDog.DogType.WILD_DOG
@export var max_alive: int = 4
@export var spawn_radius: float = 220.0
@export var respawn_time: float = 10.0
## 0 = usa a faixa padrão do tipo. Útil para criar áreas Lv 4–6 e Lv 7–10.
@export var min_level: int = 0
@export var max_level: int = 0

var _alive: int = 0


func _ready() -> void:
	y_sort_enabled = true
	for i: int in max_alive:
		_spawn_one()


func _spawn_one() -> void:
	if _alive >= max_alive or enemy_scene == null:
		return
	var enemy: EnemyDog = enemy_scene.instantiate() as EnemyDog
	if enemy == null:
		push_error("EnemySpawner: enemy_scene precisa ter EnemyDog.gd na raiz.")
		return
	enemy.dog_type = dog_type
	if min_level > 0 and max_level >= min_level:
		enemy.level = randi_range(min_level, max_level)
	# Posição local antes de entrar na árvore: o cão usa isso como "casa".
	enemy.position = _random_point()
	enemy.died.connect(_on_enemy_died)
	add_child(enemy)
	_alive += 1


func _random_point() -> Vector2:
	for i: int in 8:
		var local: Vector2 = Vector2.from_angle(randf() * TAU) * (sqrt(randf()) * spawn_radius)
		if not GameManager.is_in_safe_zone(to_global(local)):
			return local
	return Vector2.ZERO


func _on_enemy_died(_enemy: EnemyDog) -> void:
	_alive -= 1
	get_tree().create_timer(respawn_time, false).timeout.connect(_spawn_one)
