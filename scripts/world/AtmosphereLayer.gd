## AtmosphereLayer.gd
## Camada de atmosfera por cima do mundo e ABAIXO da HUD:
##  - Neblina animada + vinheta escura nas bordas (shader canvas_item gerado por código).
##  - Chuva opcional em espaço de tela (liga/desliga em Opções -> EventBus.rain_toggled).
## A neblina fica mais densa fora da cidade (EventBus.safe_zone_changed).
class_name AtmosphereLayer
extends CanvasLayer

const FOG_SHADER := """
shader_type canvas_item;
uniform float fog_amount : hint_range(0.0, 1.0) = 0.25;
uniform float vignette : hint_range(0.0, 2.0) = 0.9;
uniform vec4 fog_color : source_color = vec4(0.42, 0.46, 0.55, 1.0);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}
void fragment() {
	vec2 q = UV * vec2(3.2, 1.8);
	float f = fbm(q + vec2(TIME * 0.035, TIME * 0.012)) * fbm(q * 0.6 - vec2(TIME * 0.02, 0.0));
	float fog = smoothstep(0.08, 0.55, f) * fog_amount;
	float d = distance(UV, vec2(0.5));
	float vig = clamp(smoothstep(0.32, 0.85, d) * vignette, 0.0, 1.0);
	vec3 col = mix(fog_color.rgb, vec3(0.0), vig);
	COLOR = vec4(col, clamp(fog * (1.0 - vig) + vig * 0.85, 0.0, 0.95));
}
"""

const RAIN_DROPS := 170

@export var town_fog: float = 0.14
@export var wild_fog: float = 0.32

var _fog_rect: ColorRect
var _fog_mat: ShaderMaterial
var _rain: _Rain


func _ready() -> void:
	layer = 3
	add_to_group("atmosphere")
	_fog_rect = ColorRect.new()
	_fog_rect.name = "FogVignette"
	_fog_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fog_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh: Shader = Shader.new()
	sh.code = FOG_SHADER
	_fog_mat = ShaderMaterial.new()
	_fog_mat.shader = sh
	_fog_mat.set_shader_parameter("fog_amount", town_fog)
	_fog_rect.material = _fog_mat
	add_child(_fog_rect)

	_rain = _Rain.new()
	_rain.name = "Rain"
	_rain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rain)
	_rain.visible = GameManager.rain_enabled

	EventBus.rain_toggled.connect(func(on: bool) -> void: _rain.visible = on)
	EventBus.safe_zone_changed.connect(_on_safe_zone_changed)


func _on_safe_zone_changed(inside: bool) -> void:
	var target: float = town_fog if inside else wild_fog
	var from: float = float(_fog_mat.get_shader_parameter("fog_amount"))
	var tw: Tween = create_tween()
	tw.tween_method(func(v: float) -> void: _fog_mat.set_shader_parameter("fog_amount", v), from, target, 1.5)


## Chuva desenhada em espaço de tela (barata: só linhas).
class _Rain extends Control:
	var _drops: PackedVector3Array = PackedVector3Array()   # x, y, velocidade
	var _splashes: Array[Vector3] = []                       # x, y, vida

	func _ready() -> void:
		for i: int in 170:
			_drops.append(Vector3(randf() * 1400.0, randf() * 800.0, randf_range(650.0, 950.0)))

	func _process(delta: float) -> void:
		if not visible:
			return
		var s: Vector2 = size
		for i: int in _drops.size():
			var d: Vector3 = _drops[i]
			d.y += d.z * delta
			d.x -= d.z * 0.18 * delta
			if d.y > s.y or d.x < -20.0:
				if randf() < 0.35:
					_splashes.append(Vector3(d.x, minf(d.y, s.y - 4.0) - randf() * s.y * 0.4, 0.25))
				d = Vector3(randf() * (s.x + 200.0), -randf() * 60.0, randf_range(650.0, 950.0))
			_drops[i] = d
		var alive: Array[Vector3] = []
		for sp: Vector3 in _splashes:
			var n: Vector3 = Vector3(sp.x, sp.y, sp.z - delta)
			if n.z > 0.0:
				alive.append(n)
		_splashes = alive
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.13, 0.2, 0.08))
		var c: Color = Color(0.65, 0.72, 0.85, 0.32)
		for d: Vector3 in _drops:
			draw_line(Vector2(d.x, d.y), Vector2(d.x + d.z * 0.018, d.y - d.z * 0.022), c, 1.0)
		for sp: Vector3 in _splashes:
			var r: float = (0.25 - sp.z) * 24.0
			draw_arc(Vector2(sp.x, sp.y), r, PI, TAU, 8, Color(0.7, 0.78, 0.9, sp.z * 1.4), 1.0)
