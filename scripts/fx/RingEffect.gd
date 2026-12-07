## RingEffect.gd
## Efeito visual de área (habilidades): círculo que expande e desaparece.
class_name RingEffect
extends Node2D

var radius: float = 64.0
var color: Color = Color.WHITE
var _t: float = 0.0
const DURATION := 0.45


static func spawn(parent: Node, world_pos: Vector2, r: float, c: Color) -> RingEffect:
	var fx: RingEffect = RingEffect.new()
	fx.radius = r
	fx.color = c
	fx.z_index = 50
	parent.add_child(fx)
	fx.global_position = world_pos
	return fx


func _process(delta: float) -> void:
	_t += delta
	if _t >= DURATION:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k: float = clampf(_t / DURATION, 0.0, 1.0)
	var r: float = radius * (0.3 + 0.7 * minf(1.0, k * 2.0))
	var a: float = 0.55 * (1.0 - k)
	draw_circle(Vector2.ZERO, r, Color(color, a * 0.5))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(color, a + 0.2), 3.0, true)
