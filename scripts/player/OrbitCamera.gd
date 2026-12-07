## OrbitCamera.gd
## Câmera orbital em 3ª pessoa. Segue o alvo (jogador) e gira com o arraste do dedo
## no lado direito da tela (MobileControls.camera_drag) ou com o mouse no PC.
##
## Árvore (criada automaticamente se faltar):
## OrbitCamera (Node3D, top_level)   <- yaw (giro horizontal)
##  └─ Pitch (Node3D)                 <- pitch (inclinação vertical)
##      └─ SpringArm3D                <- evita atravessar paredes
##          └─ Camera3D
class_name OrbitCamera
extends Node3D

@export var target: Node3D
@export var height_offset: float = 1.6
@export var distance: float = 7.0
@export var min_distance: float = 3.0
@export var max_distance: float = 12.0
@export var min_pitch_deg: float = -70.0
@export var max_pitch_deg: float = 10.0
## Graus por pixel arrastado.
@export var touch_sensitivity: float = 0.3
@export var follow_speed: float = 12.0

var _pitch_node: Node3D
var _spring: SpringArm3D
var _camera: Camera3D
var _yaw: float = 0.0
var _pitch: float = deg_to_rad(-25.0)


func _ready() -> void:
	top_level = true # não herda a rotação do jogador
	_pitch_node = get_node_or_null("Pitch") as Node3D
	if _pitch_node == null:
		_pitch_node = Node3D.new()
		_pitch_node.name = "Pitch"
		add_child(_pitch_node)
	_spring = _pitch_node.get_node_or_null("SpringArm3D") as SpringArm3D
	if _spring == null:
		_spring = SpringArm3D.new()
		_spring.name = "SpringArm3D"
		_pitch_node.add_child(_spring)
	_spring.spring_length = distance
	_spring.collision_mask = Enums.LAYER_WORLD
	_spring.margin = 0.2
	var sphere := SphereShape3D.new()
	sphere.radius = 0.25
	_spring.shape = sphere
	_camera = _spring.get_node_or_null("Camera3D") as Camera3D
	if _camera == null:
		_camera = Camera3D.new()
		_camera.name = "Camera3D"
		_spring.add_child(_camera)
	_camera.current = true
	_camera.fov = 65.0
	_apply_rotation()
	if target:
		global_position = target.global_position + Vector3.UP * height_offset


func set_target(t: Node3D) -> void:
	target = t
	if target is CollisionObject3D:
		_spring.add_excluded_object((target as CollisionObject3D).get_rid())
	global_position = target.global_position + Vector3.UP * height_offset


func _physics_process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var goal := target.global_position + Vector3.UP * height_offset
	global_position = global_position.lerp(goal, clampf(follow_speed * delta, 0.0, 1.0))


## Recebe o deslocamento do dedo (pixels) e gira a câmera.
func apply_drag(relative: Vector2) -> void:
	_yaw -= deg_to_rad(relative.x * touch_sensitivity)
	_pitch -= deg_to_rad(relative.y * touch_sensitivity)
	_pitch = clampf(_pitch, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
	_apply_rotation()


## Zoom (roda do mouse ou pinça).
func zoom(amount: float) -> void:
	distance = clampf(distance + amount, min_distance, max_distance)
	_spring.spring_length = distance


func _apply_rotation() -> void:
	rotation = Vector3(0.0, _yaw, 0.0)
	_pitch_node.rotation = Vector3(_pitch, 0.0, 0.0)


## Suporte a PC: arrastar com botão direito e zoom com a roda.
func _unhandled_input(event: InputEvent) -> void:
	var mm := event as InputEventMouseMotion
	if mm and (mm.button_mask & MOUSE_BUTTON_MASK_RIGHT):
		apply_drag(mm.relative)
	var mb := event as InputEventMouseButton
	if mb and mb.pressed:
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom(-0.8)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom(0.8)
