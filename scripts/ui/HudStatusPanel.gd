## HudStatusPanel.gd
## Canto superior esquerdo: medalhão com o retrato da classe, nível em destaque
## (losango) e barras de HP (vermelha), MP (azul) e Energia (verde), com moldura escura
## e detalhes em bronze/dourado. Tudo desenhado por código.
## Para usar um retrato próprio (ex.: PixelLab), defina `portrait_texture`.
class_name HudStatusPanel
extends Control

@export var portrait_texture: Texture2D
## Recorte da textura usado no medalhão (vazio = textura inteira).
var portrait_region: Rect2 = Rect2()

var hp: int = 1
var max_hp: int = 1
var mp: int = 0
var max_mp: int = 1
var energy: int = 0
var max_energy: int = 1

const MEDAL_CENTER := Vector2(62, 62)
const MEDAL_R := 50.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	custom_minimum_size = Vector2(360, 140)
	# Retrato real da classe (pacote Noru), se existir.
	if portrait_texture == null:
		var info: Dictionary = GameManager.get_class_info()
		var data: Dictionary = SpriteSheetLoader.load_folder(String(info.get("sprite_folder", "")))
		if not data.is_empty():
			portrait_texture = SpriteSheetLoader.portrait_of(data)
			portrait_region = SpriteSheetLoader.bust_region(data)
	size = custom_minimum_size
	GameManager.level_up.connect(func(_lv: int) -> void: queue_redraw())


func set_hp(value: int, max_value: int) -> void:
	hp = value
	max_hp = maxi(1, max_value)
	queue_redraw()


func set_mp(value: int, max_value: int) -> void:
	mp = value
	max_mp = maxi(1, max_value)
	queue_redraw()


func set_energy(value: int, max_value: int) -> void:
	energy = value
	max_energy = maxi(1, max_value)
	queue_redraw()


func _draw() -> void:
	# Barras (atrás do medalhão, saindo dele para a direita).
	DarkUI.draw_bar(self, Rect2(100, 24, 220, 22), float(hp) / float(max_hp), DarkUI.HP, "%d / %d" % [hp, max_hp], 14)
	DarkUI.draw_bar(self, Rect2(100, 52, 186, 17), float(mp) / float(max_mp), DarkUI.MP, "%d / %d" % [mp, max_mp], 12)
	DarkUI.draw_bar(self, Rect2(100, 75, 150, 13), float(energy) / float(max_energy), DarkUI.ENERGY, "%d / %d" % [energy, max_energy], 10)
	DarkUI.draw_text_centered(self, Vector2(175, 102), GameManager.nickname, 12, DarkUI.TEXT_DIM)

	# Medalhão: anel de bronze com pontas.
	var c: Vector2 = MEDAL_CENTER
	for k: int in 8:
		var dir: Vector2 = Vector2.from_angle(TAU * float(k) / 8.0 - PI * 0.5)
		var spike: float = 12.0 if k % 2 == 0 else 7.0
		draw_colored_polygon(PackedVector2Array([c + dir * (MEDAL_R + spike), c + dir.rotated(0.18) * MEDAL_R,
			c + dir.rotated(-0.18) * MEDAL_R]), DarkUI.BRONZE_DARK)
	draw_circle(c, MEDAL_R + 2.0, Color(0, 0, 0, 0.8))
	draw_circle(c, MEDAL_R, DarkUI.BRONZE_DARK)
	draw_circle(c, MEDAL_R - 5.0, Color(0.06, 0.05, 0.06))
	draw_arc(c, MEDAL_R - 3.0, 0.0, TAU, 64, DarkUI.BRONZE, 2.0, true)
	draw_arc(c, MEDAL_R - 8.0, 0.0, TAU, 64, Color(DarkUI.GOLD, 0.5), 1.0, true)
	_draw_portrait(c, MEDAL_R - 9.0)

	# Nível em destaque (losango).
	var lv_center: Vector2 = c + Vector2(-30, 46)
	DarkUI.draw_diamond(self, lv_center, 22.0, DarkUI.BRONZE)
	DarkUI.draw_diamond(self, lv_center, 19.0, Color(0.07, 0.06, 0.06))
	DarkUI.draw_text_centered(self, lv_center, str(GameManager.level), 17, DarkUI.TEXT)


## Retrato provisório: busto encapuzado na cor da classe (ou a textura definida).
func _draw_portrait(c: Vector2, r: float) -> void:
	if portrait_texture != null:
		var ts: Vector2 = Vector2(r, r) * 1.9
		draw_circle(c, r, Color(0.1, 0.09, 0.1))
		if portrait_region.size != Vector2.ZERO:
			draw_texture_rect_region(portrait_texture, Rect2(c - ts * 0.5, ts), portrait_region)
		else:
			draw_texture_rect(portrait_texture, Rect2(c - ts * 0.5, ts), false)
		return
	var info: Dictionary = GameManager.get_class_info()
	var class_color: Color = info["color"]
	draw_hooded_portrait(self, c, r, class_color)


## Busto encapuzado provisório (também usado na janela Personagem e na criação).
static func draw_hooded_portrait(ci: CanvasItem, c: Vector2, r: float, class_color: Color) -> void:
	ci.draw_circle(c, r, Color(0.1, 0.09, 0.1))
	# Ombros / manto
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.85, r * 0.75), c + Vector2(-r * 0.5, r * 0.15),
		c + Vector2(r * 0.5, r * 0.15), c + Vector2(r * 0.85, r * 0.75), c + Vector2(0, r * 0.98)]), class_color.darkened(0.5))
	# Capuz
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 0.8), c + Vector2(r * 0.5, -r * 0.2),
		c + Vector2(r * 0.42, r * 0.3), c + Vector2(-r * 0.42, r * 0.3), c + Vector2(-r * 0.5, -r * 0.2)]), class_color.darkened(0.35))
	ci.draw_circle(c + Vector2(0, -r * 0.02), r * 0.26, Color(0.75, 0.6, 0.5))  # rosto
	ci.draw_circle(c + Vector2(-r * 0.09, -r * 0.05), r * 0.04, Color.BLACK)
	ci.draw_circle(c + Vector2(r * 0.09, -r * 0.05), r * 0.04, Color.BLACK)
