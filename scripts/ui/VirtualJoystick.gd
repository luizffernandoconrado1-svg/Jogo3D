## VirtualJoystick.gd
## Joystick virtual "flutuante": aparece onde o dedo toca no lado esquerdo da tela.
## Não processa input sozinho: o MobileControls repassa os toques (start/drag/release),
## o que garante multitoque confiável (andar + atacar + usar skills ao mesmo tempo).
## (Sem class_name de propósito: evita conflito de nome com classes nativas do Godot 4.7.
## Use: const VirtualJoystickScript = preload("res://scripts/ui/VirtualJoystick.gd"))
extends Control

@export var radius: float = 110.0
@export var knob_radius: float = 48.0
@export_range(0.0, 0.9) var dead_zone: float = 0.15
## Posição de repouso (relativa ao Control) quando ninguém está tocando.
@export var rest_position: Vector2 = Vector2(200, 0)

var output: Vector2 = Vector2.ZERO
var active: bool = false
var _center: Vector2
var _knob: Vector2


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reset_position()
	resized.connect(_reset_position)


func _reset_position() -> void:
	if active:
		return
	_center = Vector2(rest_position.x, size.y - rest_position.x)
	_knob = _center
	queue_redraw()


## `global_pos` em coordenadas de tela/canvas.
func start(global_pos: Vector2) -> void:
	active = true
	_center = global_pos - global_position
	_knob = _center
	output = Vector2.ZERO
	queue_redraw()


func drag(global_pos: Vector2) -> void:
	if not active:
		return
	var offset: Vector2 = (global_pos - global_position) - _center
	offset = offset.limit_length(radius)
	_knob = _center + offset
	var v: Vector2 = offset / radius
	output = Vector2.ZERO if v.length() < dead_zone else v
	queue_redraw()


func release() -> void:
	active = false
	output = Vector2.ZERO
	_reset_position()


func _draw() -> void:
	var alpha: float = 0.55 if active else 0.3
	draw_circle(_center, radius, Color(0, 0, 0, alpha * 0.6))
	draw_arc(_center, radius, 0.0, TAU, 48, Color(1, 1, 1, alpha), 3.0, true)
	draw_circle(_knob, knob_radius, Color(1, 1, 1, alpha + 0.2))
