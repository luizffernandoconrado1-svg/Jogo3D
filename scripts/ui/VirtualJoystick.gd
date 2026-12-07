## VirtualJoystick.gd
## Joystick virtual "flutuante": aparece onde o dedo toca no lado esquerdo da tela.
## Não processa input sozinho: o MobileControls repassa os toques (start/drag/release),
## o que garante multitoque confiável (andar + atacar + usar skills ao mesmo tempo).
## (Sem class_name de propósito: evita conflito de nome com classes nativas do Godot 4.7.
## Use: const VirtualJoystickScript = preload("res://scripts/ui/VirtualJoystick.gd"))
extends Control

@export var radius: float = 84.0
@export var knob_radius: float = 34.0
@export_range(0.0, 0.9) var dead_zone: float = 0.15
## Posição de repouso (relativa ao Control) quando ninguém está tocando.
@export var rest_position: Vector2 = Vector2(150, 150)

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
	_center = Vector2(rest_position.x, size.y - rest_position.y)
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
	# Estilo dark fantasy: base escura com aro de bronze e pino com brilho dourado.
	var alpha: float = 0.85 if active else 0.55
	draw_circle(_center, radius, Color(0.03, 0.025, 0.03, 0.55 * alpha))
	draw_arc(_center, radius, 0.0, TAU, 56, Color(0.28, 0.18, 0.1, alpha), 4.0, true)
	draw_arc(_center, radius - 5.0, 0.0, TAU, 56, Color(0.55, 0.38, 0.2, alpha * 0.8), 1.5, true)
	for k: int in 4:
		var dir: Vector2 = Vector2.from_angle(TAU * float(k) / 4.0)
		var tip: Vector2 = _center + dir * (radius - 14.0)
		draw_colored_polygon(PackedVector2Array([tip + dir * 6.0, tip + dir.orthogonal() * 5.0,
			tip - dir.orthogonal() * 5.0]), Color(0.93, 0.74, 0.38, alpha * 0.7))
	draw_circle(_knob, knob_radius, Color(0.14, 0.1, 0.08, alpha))
	draw_arc(_knob, knob_radius, 0.0, TAU, 40, Color(0.93, 0.74, 0.38, alpha), 2.5, true)
	draw_circle(_knob, knob_radius * 0.45, Color(0.55, 0.38, 0.2, alpha))
