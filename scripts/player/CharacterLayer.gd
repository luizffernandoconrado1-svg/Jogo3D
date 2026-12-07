## CharacterLayer.gd
## Uma "camada" visual do personagem 2D (paper doll): corpo base ou uma peça de
## equipamento. O Player empilha uma camada por slot, na ordem de desenho correta.
##
## Prioridade do visual (pronto para sprites do PixelLab / pacote Noru):
##   0. `sprite_data` (SpriteSheetLoader.load_folder) -> DirectionalSprite em 8 direções
##      ("idle_south", "running_east"...). É como o corpo do arqueiro é carregado.
##   1. `frames` (SpriteFrames)  -> AnimatedSprite2D filho, sincronizado com o corpo.
##      Animações: idle, run, attack, death — com sufixo de direção opcional
##      ("run_down", "run_up", "run_side"). Sem sufixo, usa a animação base.
##   2. `texture` + `sheet_hframes`/`sheet_vframes` > 1 -> spritesheet em loop (Sprite2D).
##   3. `texture` simples -> desenhada com os PÉS na origem (corpo) ou centrada (arma/escudo).
##   4. Nada -> desenho provisório (placeholder) no tom escuro do jogo.
## O personagem é desenhado olhando para a DIREITA; o Player espelha o nó pai (scale.x).
class_name CharacterLayer
extends Node2D

enum Part { BODY, SHIELD, PANTS, BOOTS, ARMOR, GLOVES, HELMET, WEAPON }

const SKIN := Color(0.78, 0.62, 0.5)
const HAIR := Color(0.2, 0.13, 0.08)
const UNDERWEAR := Color(0.55, 0.5, 0.45)
const OUTLINE := Color(0.03, 0.02, 0.02, 0.9)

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
		_apply_sprite()
var frames: SpriteFrames = null:
	set(v):
		frames = v
		_apply_sprite()
var sheet_hframes: int = 1
var sheet_vframes: int = 1
var sheet_fps: float = 8.0
var sprite_offset: Vector2 = Vector2.ZERO
var weapon_type: int = Enums.WeaponType.NONE:
	set(v):
		weapon_type = v
		queue_redraw()
## Só para a camada BODY: o cabelo some quando há elmo.
var show_hair: bool = true:
	set(v):
		show_hair = v
		queue_redraw()

## Pasta raiz dos sprites de equipamento: <raiz>/<id_do_item>/<id_do_item>.json + sheets/frames.
const EQUIP_SPRITE_ROOT := "res://assets/noru/equipamentos"

## Resultado de SpriteSheetLoader.load_folder() (vazio = não usa).
var sprite_data: Dictionary = {}
var _anim: DirectionalSprite = null
var _sheet: Sprite2D = null
var _sheet_time: float = 0.0
var _current_anim: String = ""


## Define todos os dados visuais de um ItemData de uma vez.
func apply_item(item: ItemData) -> void:
	if item == null:
		sprite_data = {}
		frames = null
		texture = null
		return
	# Pasta de sprites do item (formato Noru): ItemData.sprite_folder ou <raiz>/<id>.
	var folder: String = item.sprite_folder if item.sprite_folder != "" else "%s/%s" % [EQUIP_SPRITE_ROOT, item.id]
	sprite_data = SpriteSheetLoader.load_folder(folder)
	color = item.placeholder_color
	weapon_type = item.weapon_type
	sheet_hframes = maxi(1, item.sheet_hframes)
	sheet_vframes = maxi(1, item.sheet_vframes)
	sheet_fps = item.sheet_fps
	sprite_offset = item.sprite_offset
	frames = item.equip_frames
	texture = item.equip_texture


func has_sprite() -> bool:
	return not sprite_data.is_empty() or frames != null or texture != null


## Define o visual a partir de uma pasta já carregada (ex.: corpo do personagem).
func set_sprite_data(data: Dictionary) -> void:
	sprite_data = data
	_apply_sprite()


## A camada tem a animação `base` em alguma direção?
func has_anim_base(base: String) -> bool:
	return _anim != null and _anim.visible and _anim.has_base(base)


func _is_centered_part() -> bool:
	return part == Part.WEAPON or part == Part.SHIELD


func _ensure_anim() -> void:
	if _anim == null:
		_anim = DirectionalSprite.new()
		_anim.name = "Anim"
		add_child(_anim)


func _apply_sprite() -> void:
	# Pasta no formato Noru (8 direções)
	if not sprite_data.is_empty():
		_ensure_anim()
		_anim.setup(sprite_data)
		_anim.visible = true
		if _sheet != null:
			_sheet.visible = false
		set_process(false)
		queue_redraw()
		return
	# AnimatedSprite2D (SpriteFrames)
	if frames != null:
		_ensure_anim()
		_anim.sprite_frames = frames
		_anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_anim.visible = true
		_anim.centered = true
		_anim.offset = sprite_offset
		if not _is_centered_part():
			var ftex: Texture2D = _first_frame(frames)
			if ftex != null:
				_anim.offset = Vector2(0, -ftex.get_size().y * 0.5) + sprite_offset
		var idle_list: Array[String] = ["idle"]
		play_anim(idle_list, "south", "")
	elif _anim != null:
		_anim.visible = false

	# Spritesheet simples em loop
	var use_sheet: bool = frames == null and texture != null and sheet_hframes * sheet_vframes > 1
	if use_sheet:
		if _sheet == null:
			_sheet = Sprite2D.new()
			_sheet.name = "Sheet"
			add_child(_sheet)
		_sheet.texture = texture
		_sheet.hframes = sheet_hframes
		_sheet.vframes = sheet_vframes
		_sheet.visible = true
		var fh: float = texture.get_size().y / float(sheet_vframes)
		_sheet.offset = sprite_offset if _is_centered_part() else Vector2(0, -fh * 0.5) + sprite_offset
	elif _sheet != null:
		_sheet.visible = false
	set_process(use_sheet)
	queue_redraw()


static func _first_frame(sf: SpriteFrames) -> Texture2D:
	var names: PackedStringArray = sf.get_animation_names()
	for n: String in names:
		if sf.get_frame_count(n) > 0:
			return sf.get_frame_texture(n, 0)
	return null


func _process(delta: float) -> void:
	if _sheet == null or not _sheet.visible:
		return
	_sheet_time += delta
	var total: int = sheet_hframes * sheet_vframes
	_sheet.frame = int(_sheet_time * sheet_fps) % total


## Chamado pelo Player junto com a animação do corpo.
## `bases`: nomes aceitos em ordem (ex.: ["running", "walking", "idle"]);
## `dir8`: direção de 8 setores; `dir_suffix`: "down"/"up"/"side" (formato antigo).
func play_anim(bases: Array[String], dir8: String, dir_suffix: String, restart: bool = false) -> void:
	if bases.is_empty():
		return
	_current_anim = bases[0]
	if _anim == null or not _anim.visible:
		return
	var used: String = _anim.restart_dir(bases, dir8) if restart else _anim.play_dir(bases, dir8)
	if used != "" or frames == null:
		return
	var base_name: String = bases[0]
	var candidates: Array[String] = []
	if dir_suffix != "":
		candidates.append("%s_%s" % [base_name, dir_suffix])
	candidates.append(base_name)
	for n: String in candidates:
		if frames.has_animation(n):
			if _anim.animation != n or not _anim.is_playing():
				_anim.play(n)
			return


func _draw() -> void:
	if not sprite_data.is_empty():
		if part == Part.BODY:   # sombra suave sob o sprite
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.38))
			draw_circle(Vector2.ZERO, 18.0, Color(0, 0, 0, 0.45))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	if frames != null:
		return
	if texture != null:
		if sheet_hframes * sheet_vframes > 1:
			return
		var tsize: Vector2 = texture.get_size()
		if _is_centered_part():
			draw_texture(texture, -tsize * 0.5 + sprite_offset)
		else:
			draw_texture(texture, Vector2(-tsize.x * 0.5, -tsize.y) + sprite_offset)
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


# ---------------------------------------------------------------------------
# Placeholders (estilo escuro, contorno preto para destacar no chão)
# ---------------------------------------------------------------------------
func _orect(r: Rect2, c: Color) -> void:
	draw_rect(r.grow(1.0), OUTLINE)
	draw_rect(r, c)
	draw_rect(Rect2(r.position, Vector2(r.size.x, maxf(1.0, r.size.y * 0.3))), c.lightened(0.12))


func _draw_body() -> void:
	draw_set_transform(Vector2(0, 0), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 14.0, Color(0, 0, 0, 0.45))           # sombra
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_orect(Rect2(-7, -20, 6, 20), SKIN.darkened(0.1))               # pernas
	_orect(Rect2(1, -20, 6, 20), SKIN.darkened(0.1))
	_orect(Rect2(-8, -25, 16, 7), UNDERWEAR)                        # roupa de baixo
	_orect(Rect2(-9, -41, 18, 17), SKIN)                            # tronco
	_orect(Rect2(-13, -40, 4, 16), SKIN.darkened(0.15))             # braços
	_orect(Rect2(9, -40, 4, 16), SKIN.darkened(0.15))
	draw_circle(Vector2(0, -49), 10.0, OUTLINE)
	draw_circle(Vector2(0, -49), 9.0, SKIN)                         # cabeça
	draw_circle(Vector2(4, -50), 1.6, Color.BLACK)                  # olho (frente = direita)
	if show_hair:
		draw_rect(Rect2(-9, -59, 17, 6), HAIR)
		draw_rect(Rect2(-9, -55, 5, 7), HAIR)


func _draw_shield() -> void:
	# Fica atrás do corpo, no braço esquerdo.
	var pts: PackedVector2Array = PackedVector2Array([Vector2(-20, -43), Vector2(-8, -43),
		Vector2(-8, -24), Vector2(-14, -16), Vector2(-20, -24)])
	draw_colored_polygon(pts, color.darkened(0.2))
	var outline: PackedVector2Array = pts.duplicate()
	outline.append(pts[0])
	draw_polyline(outline, OUTLINE, 2.0)
	draw_polyline(outline, Color(0.75, 0.55, 0.3, 0.7), 1.0)
	draw_circle(Vector2(-14, -31), 2.5, Color(0.9, 0.75, 0.4))


func _draw_pants() -> void:
	var c: Color = color.darkened(0.35)
	_orect(Rect2(-8, -25, 7, 19), c)
	_orect(Rect2(1, -25, 7, 19), c)


func _draw_boots() -> void:
	var c: Color = color.darkened(0.5)
	_orect(Rect2(-8, -8, 8, 8), c)
	_orect(Rect2(1, -8, 9, 8), c)


func _draw_armor() -> void:
	var c: Color = color.darkened(0.15)
	_orect(Rect2(-10, -42, 20, 19), c)
	draw_rect(Rect2(-10, -27, 20, 3), Color(0.25, 0.16, 0.08))      # cinto
	draw_rect(Rect2(-2, -27, 4, 3), Color(0.85, 0.7, 0.35))          # fivela
	draw_circle(Vector2(-10, -40), 5.5, OUTLINE)                     # ombreiras
	draw_circle(Vector2(10, -40), 5.5, OUTLINE)
	draw_circle(Vector2(-10, -40), 4.5, c.lightened(0.15))
	draw_circle(Vector2(10, -40), 4.5, c.lightened(0.15))


func _draw_gloves() -> void:
	_orect(Rect2(-14, -27, 6, 6), color.darkened(0.2))
	_orect(Rect2(8, -27, 6, 6), color.darkened(0.2))


func _draw_helmet() -> void:
	var c: Color = color.darkened(0.1)
	draw_circle(Vector2(0, -55), 11.0, OUTLINE)
	draw_circle(Vector2(0, -55), 10.0, c)
	draw_rect(Rect2(-10, -55, 20, 5), c)
	draw_rect(Rect2(2, -52, 8, 2), Color(0.05, 0.04, 0.04))          # viseira
	draw_rect(Rect2(-1, -66, 2, 6), Color(0.6, 0.15, 0.1))           # crista


## A camada da arma fica posicionada na mão direita; desenha relativo à mão.
func _draw_weapon() -> void:
	match weapon_type:
		Enums.WeaponType.SWORD:
			draw_line(Vector2(0, 2), Vector2(0, -31), OUTLINE, 6.0)
			draw_line(Vector2(0, 2), Vector2(0, -30), color.lightened(0.2), 4.0)
			draw_line(Vector2(-6, -2), Vector2(6, -2), Color(0.55, 0.4, 0.2), 3.0)
		Enums.WeaponType.STAFF:
			draw_line(Vector2(0, 10), Vector2(0, -34), OUTLINE, 5.0)
			draw_line(Vector2(0, 10), Vector2(0, -34), Color(0.35, 0.22, 0.1), 3.0)
			draw_circle(Vector2(0, -37), 6.0, OUTLINE)
			draw_circle(Vector2(0, -37), 5.0, color)
			draw_circle(Vector2(-1.5, -38.5), 1.8, color.lightened(0.6))
		Enums.WeaponType.BOW:
			draw_arc(Vector2(-4, -8), 18.0, -PI * 0.45, PI * 0.45, 16, OUTLINE, 5.0)
			draw_arc(Vector2(-4, -8), 18.0, -PI * 0.45, PI * 0.45, 16, Color(0.45, 0.3, 0.12), 3.0)
			draw_line(Vector2(-1, -26), Vector2(-1, 10), Color(0.85, 0.85, 0.8), 1.0)
		_:
			var pts: PackedVector2Array = PackedVector2Array([
				Vector2(0, 0), Vector2(-12, -18), Vector2(12, -18)])
			draw_colored_polygon(pts, color)
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]), OUTLINE, 1.5)
