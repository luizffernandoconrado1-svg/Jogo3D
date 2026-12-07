## CharacterLayer.gd
## Uma "camada" visual do personagem 2D (paper doll): corpo base ou uma peça de
## equipamento. O Player empilha uma camada por slot, na ordem de desenho correta.
##
## - Se `texture` estiver definida (ItemData.equip_texture), desenha o sprite com os
##   PÉS na origem (camadas de corpo) ou CENTRALIZADO (arma/escudo).
## - Caso contrário, desenha uma forma provisória colorida.
## O personagem é desenhado olhando para a DIREITA; o Player espelha o nó pai (scale.x).
class_name CharacterLayer
extends Node2D

enum Part { BODY, SHIELD, PANTS, BOOTS, ARMOR, GLOVES, HELMET, WEAPON }

const SKIN := Color(0.93, 0.76, 0.62)
const HAIR := Color(0.35, 0.22, 0.12)
const UNDERWEAR := Color(0.95, 0.95, 0.95)

var part: int = Part.BODY:
	set(v):
		part = v
		queue_redraw()
var color: Color = Color.GRAY:
	set(v):
		color = v
		queue_redraw()
var texture: Texture2D = null:
	set(v):
		texture = v
		queue_redraw()
var weapon_type: int = Enums.WeaponType.NONE:
	set(v):
		weapon_type = v
		queue_redraw()
## Só para a camada BODY: o cabelo some quando há elmo.
var show_hair: bool = true:
	set(v):
		show_hair = v
		queue_redraw()


func _draw() -> void:
	if texture != null:
		var tsize: Vector2 = texture.get_size()
		if part == Part.WEAPON or part == Part.SHIELD:
			draw_texture(texture, -tsize * 0.5)
		else:
			draw_texture(texture, Vector2(-tsize.x * 0.5, -tsize.y))
		return
	match part:
		Part.BODY: _draw_body()
		Part.SHIELD: _draw_shield()
		Part.PANTS: _draw_pants()
		Part.BOOTS: _draw_boots()
		Part.ARMOR: _draw_armor()
		Part.GLOVES: _draw_gloves()
		Part.HELMET: _draw_helmet()
		Part.WEAPON: _draw_weapon()


func _draw_body() -> void:
	draw_circle(Vector2(0, 0), 11.0, Color(0, 0, 0, 0.25))           # sombra
	draw_rect(Rect2(-7, -20, 6, 20), SKIN)                          # pernas
	draw_rect(Rect2(1, -20, 6, 20), SKIN)
	draw_rect(Rect2(-8, -25, 16, 7), UNDERWEAR)                     # roupa íntima
	draw_rect(Rect2(-9, -41, 18, 17), SKIN)                         # tronco
	draw_rect(Rect2(-13, -40, 4, 16), SKIN.darkened(0.08))          # braços
	draw_rect(Rect2(9, -40, 4, 16), SKIN.darkened(0.08))
	draw_circle(Vector2(0, -49), 9.0, SKIN)                         # cabeça
	draw_circle(Vector2(4, -50), 1.6, Color.BLACK)                  # olho (frente = direita)
	if show_hair:
		draw_rect(Rect2(-9, -59, 17, 6), HAIR)
		draw_rect(Rect2(-9, -55, 5, 6), HAIR)


func _draw_shield() -> void:
	# Fica atrás do corpo, no braço esquerdo.
	draw_rect(Rect2(-19, -42, 10, 24), color)
	draw_rect(Rect2(-19, -42, 10, 24), color.darkened(0.4), false, 2.0)
	draw_circle(Vector2(-14, -30), 2.5, Color(0.9, 0.85, 0.5))


func _draw_pants() -> void:
	var c: Color = color.darkened(0.25)
	draw_rect(Rect2(-8, -25, 7, 19), c)
	draw_rect(Rect2(1, -25, 7, 19), c)


func _draw_boots() -> void:
	var c: Color = color.darkened(0.45)
	draw_rect(Rect2(-8, -7, 8, 7), c)
	draw_rect(Rect2(1, -7, 9, 7), c)


func _draw_armor() -> void:
	draw_rect(Rect2(-10, -42, 20, 19), color)
	draw_rect(Rect2(-10, -26, 20, 3), color.darkened(0.4))           # cinto
	draw_circle(Vector2(-10, -40), 4.5, color.lightened(0.15))      # ombreiras
	draw_circle(Vector2(10, -40), 4.5, color.lightened(0.15))


func _draw_gloves() -> void:
	draw_rect(Rect2(-14, -27, 6, 6), color)
	draw_rect(Rect2(8, -27, 6, 6), color)


func _draw_helmet() -> void:
	draw_rect(Rect2(-10, -60, 20, 9), color)
	draw_circle(Vector2(0, -58), 6.0, color.lightened(0.1))
	draw_rect(Rect2(-10, -52, 20, 2), color.darkened(0.4))


## A camada da arma fica posicionada na mão direita; desenha relativo à mão.
func _draw_weapon() -> void:
	match weapon_type:
		Enums.WeaponType.SWORD:
			draw_line(Vector2(0, 2), Vector2(0, -30), color, 4.0)
			draw_line(Vector2(-5, -2), Vector2(5, -2), Color(0.5, 0.4, 0.2), 3.0)
		Enums.WeaponType.STAFF:
			draw_line(Vector2(0, 10), Vector2(0, -34), Color(0.45, 0.3, 0.15), 3.0)
			draw_circle(Vector2(0, -37), 5.0, color)
		Enums.WeaponType.BOW:
			draw_arc(Vector2(-4, -8), 18.0, -PI * 0.45, PI * 0.45, 16, Color(0.5, 0.35, 0.15), 3.0)
			draw_line(Vector2(-1, -26), Vector2(-1, 10), Color.WHITE, 1.0)
		_:
			var pts: PackedVector2Array = PackedVector2Array([
				Vector2(0, 0), Vector2(-12, -18), Vector2(12, -18)])
			draw_colored_polygon(pts, color)
