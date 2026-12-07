## VirtualJoystick.gd
## Joystick virtual de movimento, SEMPRE visível no canto inferior esquerdo.
##  - Tocar perto do joystick: o pino segue o dedo a partir do centro fixo.
##  - Tocar em outro ponto da metade esquerda: o joystick "pula" para o dedo
##    (modo flutuante) e volta para o canto ao soltar.
## Não processa input sozinho: o MobileControls repassa os toques (start/drag/release),
## o que garante multitoque confiável (andar + atacar + usar skills ao mesmo tempo).
## (Sem class_name de propósito: evita conflito de nome com classes nativas do Godot 4.7.
## Use: const VirtualJoystickScript = preload("res://scripts/ui/VirtualJoystick.gd"))
extends Control

## Emitido sempre que a direção muda (Vector2 de comprimento 0..1).
signal moved(direction: Vector2)

@export var radius: float = 80.0
@export var knob_radius: float = 34.0
@export_range(0.0, 0.9) var dead_zone: float = 0.12
## Distância do centro de repouso até as bordas ESQUERDA e INFERIOR do Control.
@export var margin: Vector2 = Vector2(36, 36)
## Toques até esta distância do centro fixo usam o centro fixo (sem "pular").
@export var home_grab_factor: float = 1.7

var output: Vector2 = Vector2.ZERO
var active: bool = false
var _center: Vector2
var _knob: Vector2


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reset_position()
	resized.connect(_reset_position)


## Centro de repouso (coordenadas locais): canto inferior esquerdo, nunca cortado.
func home_center() -> Vector2:
	return Vector2(margin.x + radius, size.y - margin.y - radius)


## Centro de repouso em coordenadas de tela.
func home_global() -> Vector2:
	return global_position + home_center()


func _reset_position() -> void:
	if active:
		return
	_center = home_center()
	_knob = _center
	queue_redraw()


## `global_pos` em coordenadas de tela/canvas.
func start(global_pos: Vector2) -> void:
	active = true
	var local: Vector2 = global_pos - global_position
	if local.distance_to(home_center()) <= radius * home_grab_factor:
		_center = home_center()
	else:
		# Mantém o joystick inteiro dentro da área (não corta nas bordas).
		_center = Vector2(clampf(local.x, radius + 8.0, maxf(radius + 8.0, size.x - radius - 8.0)),
			clampf(local.y, radius + 8.0, maxf(radius + 8.0, size.y - radius - 8.0)))
	_knob = _center
	output = Vector2.ZERO
	drag(global_pos)


func drag(global_pos: Vector2) -> void:
	if not active:
		return
	var offset: Vector2 = (global_pos - global_position) - _center
	offset = offset.limit_length(radius)
	_knob = _center + offset
	var v: Vector2 = offset / radius
	var new_output: Vector2 = Vector2.ZERO if v.length() < dead_zone else v
	if not new_output.is_equal_approx(output):
		output = new_output
		moved.emit(output)
	queue_redraw()


func release() -> void:
	active = false
	if output != Vector2.ZERO:
		output = Vector2.ZERO
		moved.emit(output)
	_reset_position()


func _draw() -> void:
	# Base bem visível sobre o mapa escuro: disco escuro + aro duplo de bronze/ouro.
	var a: float = 1.0 if active else 0.82
	var bronze: Color = Color(0.62, 0.43, 0.22, a)
	var gold: Color = Color(0.95, 0.77, 0.42, a)
	draw_circle(_center, radius + 6.0, Color(0, 0, 0, 0.35 * a))
	draw_circle(_center, radius, Color(0.08, 0.065, 0.07, 0.62 * a))
	draw_circle(_center, radius * 0.55, Color(0.14, 0.11, 0.1, 0.35 * a))
	draw_arc(_center, radius, 0.0, TAU, 64, Color(0.2, 0.13, 0.07, a), 6.0, true)
	draw_arc(_center, radius - 1.0, 0.0, TAU, 64, bronze, 2.5, true)
	draw_arc(_center, radius - 9.0, 0.0, TAU, 64, Color(gold, 0.35 * a), 1.0, true)
	# Setas nas 4 direções
	for k: int in 4:
		var dir: Vector2 = Vector2.from_angle(TAU * float(k) / 4.0)
		var tip: Vector2 = _center + dir * (radius - 16.0)
		draw_colored_polygon(PackedVector2Array([tip + dir * 9.0, tip + dir.orthogonal() * 8.0,
			tip - dir.orthogonal() * 8.0]), gold)
	# Pino
	if active:
		draw_line(_center, _knob, Color(gold, 0.35), 6.0)
	draw_circle(_knob + Vector2(0, 3), knob_radius, Color(0, 0, 0, 0.45))
	draw_circle(_knob, knob_radius, Color(0.24, 0.17, 0.11, a))
	draw_arc(_knob, knob_radius, 0.0, TAU, 40, gold, 3.0, true)
	draw_circle(_knob, knob_radius * 0.5, bronze)
	draw_circle(_knob - Vector2(knob_radius * 0.2, knob_radius * 0.25), knob_radius * 0.18, Color(1, 0.95, 0.8, 0.5 * a))
