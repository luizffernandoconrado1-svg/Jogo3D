## LightFactory.gd
## Cria PointLight2D quentes (tochas, postes, janelas, braseiros) com uma textura radial
## gerada por código e compartilhada (não precisa de nenhuma imagem no projeto).
## A escuridão vem do CanvasModulate do MainWorld; estas luzes "somam" cor por cima.
class_name LightFactory
extends RefCounted

const WARM := Color(1.0, 0.62, 0.28)
const CANDLE := Color(1.0, 0.78, 0.45)
const COLD := Color(0.55, 0.7, 1.0)

static var _radial: GradientTexture2D = null


## Textura radial suave (branco no centro -> transparente na borda), 256 px.
static func radial_texture() -> GradientTexture2D:
	if _radial == null:
		var g: Gradient = Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.7),
			Color(1, 1, 1, 0.22), Color(1, 1, 1, 0)])
		var t: GradientTexture2D = GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 256
		t.height = 256
		_radial = t
	return _radial


## `scale` 1.0 = 256 px de diâmetro.
static func make_light(color: Color, energy: float, scale: float) -> PointLight2D:
	var l: PointLight2D = PointLight2D.new()
	l.texture = radial_texture()
	l.color = color
	l.energy = energy
	l.texture_scale = scale
	l.blend_mode = Light2D.BLEND_MODE_ADD
	l.shadow_enabled = false
	return l
