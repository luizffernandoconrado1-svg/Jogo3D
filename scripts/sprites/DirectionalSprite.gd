## DirectionalSprite.gd
## AnimatedSprite2D que entende animações em 8 direções ("<anim>_<direcao>").
## Se a direção pedida não existir, usa (nesta ordem):
##   1. a direção espelhada com flip_h (west <- east, ...)
##   2. outra direção do mesmo lado (leste/oeste), espelhando se preciso
##   3. qualquer direção da animação
## Usado pelo jogador (corpo e camadas de equipamento), cães e NPCs.
class_name DirectionalSprite
extends AnimatedSprite2D

var current_base: String = ""
var current_dir: String = "south"


## Prepara o sprite com o resultado de SpriteSheetLoader.load_folder().
func setup(data: Dictionary) -> void:
	sprite_frames = data["frames"]
	var pivot: Vector2 = data["pivot"]
	var fsize: Vector2 = data["frame_size"]
	centered = true
	offset = fsize * 0.5 - pivot      # pés (pivô) na origem do nó
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func has_base(base: String) -> bool:
	if sprite_frames == null:
		return false
	for n: String in sprite_frames.get_animation_names():
		if n.begins_with(base + "_"):
			return true
	return false


## Toca a primeira animação disponível da lista `bases` na direção `dir`.
## Devolve o nome base usado ("" se nenhuma existir).
func play_dir(bases: Array[String], dir: String) -> String:
	if sprite_frames == null:
		return ""
	for base: String in bases:
		var pick: Dictionary = _resolve(base, dir)
		if pick.is_empty():
			continue
		var anim_name: String = pick["name"]
		flip_h = bool(pick["flip"])
		if animation != anim_name or not is_playing():
			# Animações sem loop que já terminaram só recomeçam se mudar a animação.
			if animation != anim_name or sprite_frames.get_animation_loop(anim_name):
				play(anim_name)
		current_base = base
		current_dir = dir
		return base
	return ""


## Força recomeçar (ex.: um novo golpe).
func restart_dir(bases: Array[String], dir: String) -> String:
	var used: String = play_dir(bases, dir)
	if used != "":
		frame = 0
		play()
	return used


func _resolve(base: String, dir: String) -> Dictionary:
	var exact: String = "%s_%s" % [base, dir]
	if sprite_frames.has_animation(exact):
		return {"name": exact, "flip": false}
	var mir: String = "%s_%s" % [base, SpriteSheetLoader.mirror(dir)]
	if sprite_frames.has_animation(mir):
		return {"name": mir, "flip": true}
	var wants_west: bool = dir.contains("west")
	var wants_east: bool = dir.contains("east")
	var any_name: String = ""
	for d: String in SpriteSheetLoader.DIRECTIONS:
		var n: String = "%s_%s" % [base, d]
		if not sprite_frames.has_animation(n):
			continue
		if any_name == "":
			any_name = n
		if wants_east and d.contains("east"):
			return {"name": n, "flip": false}
		if wants_west and d.contains("west"):
			return {"name": n, "flip": false}
		if wants_west and d.contains("east"):
			return {"name": n, "flip": true}
		if wants_east and d.contains("west"):
			return {"name": n, "flip": true}
	if any_name != "":
		return {"name": any_name, "flip": false}
	return {}
