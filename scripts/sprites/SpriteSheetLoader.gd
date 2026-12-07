## SpriteSheetLoader.gd
## Monta um SpriteFrames a partir de uma pasta no formato do pacote Noru/PixelLab:
##
##   <pasta>/<nome>.json                       tamanho do quadro, fps, quadros por direção, pivô
##   <pasta>/sheets/<anim>.png                 folha: 1 linha por direção, 1 coluna por quadro
##   <pasta>/frames/<anim>/<direcao>/NN.png    os mesmos quadros em arquivos soltos
##
## Para cada animação e direção usa a FOLHA se existir; senão os QUADROS SOLTOS que
## existirem. As animações ficam com o nome "<anim>_<direcao>" (ex.: "running_east").
## Direções: south, south-east, east, north-east, north, north-west, west, south-west.
##
## Se a pasta tiver só parte das animações (ex.: só "attack" para "east"), cria um "idle"
## parado com o 1º quadro do ataque, para o personagem nunca ficar invisível.
## Resultado em cache: cada pasta é lida uma vez só.
class_name SpriteSheetLoader
extends RefCounted

const DIRECTIONS: Array[String] = ["south", "south-east", "east", "north-east",
	"north", "north-west", "west", "south-west"]
## Animações que não repetem.
const NO_LOOP: Array[String] = ["attack", "cast", "death", "hurt"]

## pasta -> Dictionary {"frames": SpriteFrames, "pivot": Vector2, "frame_size": Vector2}
static var _cache: Dictionary = {}


## Devolve {} se a pasta não tiver nenhum quadro utilizável.
static func load_folder(folder: String) -> Dictionary:
	if folder == "":
		return {}
	if _cache.has(folder):
		var cached: Dictionary = _cache[folder]
		return cached
	var result: Dictionary = _build(folder)
	_cache[folder] = result
	if not result.is_empty():
		var sf: SpriteFrames = result["frames"]
		print("[SpriteSheetLoader] %s -> %s" % [folder, ", ".join(sf.get_animation_names())])
	return result


static func _read_json(folder: String) -> Dictionary:
	var base_name: String = folder.trim_suffix("/").get_file()
	var path: String = "%s/%s.json" % [folder, base_name]
	var parsed: Variant = null
	# .json é um recurso do Godot (vai junto no export); FileAccess é o plano B.
	if ResourceLoader.exists(path):
		var res: JSON = load(path) as JSON
		if res != null:
			parsed = res.data
	if parsed == null and FileAccess.file_exists(path):
		parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		var d: Dictionary = parsed
		return d
	return {}


static func _build(folder: String) -> Dictionary:
	var info: Dictionary = _read_json(folder)
	if info.is_empty() or not info.has("animacoes"):
		return {}
	var anims: Dictionary = info["animacoes"]
	var sf: SpriteFrames = SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	var pivot: Vector2 = Vector2.ZERO
	var frame_size: Vector2 = Vector2.ZERO

	for anim_key: Variant in anims.keys():
		var anim: String = String(anim_key)
		var a: Dictionary = anims[anim_key]
		var size_arr: Array = a.get("tamanho_quadro", [0, 0])
		var fsize: Vector2 = Vector2(float(size_arr[0]), float(size_arr[1]))
		var piv_arr: Array = a.get("pivo_sugerido", [fsize.x * 0.5, fsize.y])
		var fps: float = float(a.get("fps", 8.0))
		var rows: Array = a.get("linhas", [])
		var counts: Dictionary = a.get("quadros_por_direcao", {})
		var sheet_path: String = "%s/%s" % [folder, String(a.get("sheet", "sheets/%s.png" % anim))]
		var sheet: Texture2D = null
		if ResourceLoader.exists(sheet_path):
			sheet = load(sheet_path) as Texture2D

		for row_i: int in rows.size():
			var dir: String = String(rows[row_i])
			var count: int = int(counts.get(dir, 0))
			var textures: Array[Texture2D] = []
			for i: int in count:
				var tex: Texture2D = null
				if sheet != null:
					var at: AtlasTexture = AtlasTexture.new()
					at.atlas = sheet
					at.region = Rect2(Vector2(float(i) * fsize.x, float(row_i) * fsize.y), fsize)
					tex = at
				else:
					var fpath: String = "%s/frames/%s/%s/%02d.png" % [folder, anim, dir, i]
					if ResourceLoader.exists(fpath):
						tex = load(fpath) as Texture2D
				if tex != null:
					textures.append(tex)
			if textures.is_empty():
				continue
			var anim_name: String = "%s_%s" % [anim, dir]
			sf.add_animation(anim_name)
			sf.set_animation_speed(anim_name, fps)
			sf.set_animation_loop(anim_name, not NO_LOOP.has(anim))
			for t: Texture2D in textures:
				sf.add_frame(anim_name, t)
			pivot = Vector2(float(piv_arr[0]), float(piv_arr[1]))
			frame_size = fsize

	if sf.get_animation_names().is_empty():
		return {}
	# Sem "idle": usa o 1º quadro de outra animação como pose parada.
	for dir: String in DIRECTIONS:
		if sf.has_animation("idle_" + dir):
			continue
		for src: String in ["walking", "running", "attack", "cast"]:
			var src_name: String = "%s_%s" % [src, dir]
			if sf.has_animation(src_name) and sf.get_frame_count(src_name) > 0:
				sf.add_animation("idle_" + dir)
				sf.set_animation_speed("idle_" + dir, 1.0)
				sf.add_frame("idle_" + dir, sf.get_frame_texture(src_name, 0))
				break
	return {"frames": sf, "pivot": pivot, "frame_size": frame_size}


## Quadro para retratos (HUD / criação de personagem): idle de frente, se houver.
static func portrait_of(data: Dictionary) -> Texture2D:
	if data.is_empty():
		return null
	var sf: SpriteFrames = data["frames"]
	for n: String in ["idle_south", "idle_south-east", "idle_east", "idle_south-west", "idle_west"]:
		if sf.has_animation(n) and sf.get_frame_count(n) > 0:
			return sf.get_frame_texture(n, 0)
	var names: PackedStringArray = sf.get_animation_names()
	if names.is_empty():
		return null
	return sf.get_frame_texture(names[0], 0)


## Recorte do busto (cabeça e ombros) dentro do quadro, para retratos redondos.
static func bust_region(data: Dictionary) -> Rect2:
	var fsize: Vector2 = data["frame_size"]
	var pivot: Vector2 = data["pivot"]
	var side: float = fsize.x * 0.5
	var top: float = maxf(0.0, pivot.y - fsize.y * 0.82)
	return Rect2(pivot.x - side * 0.5, top, side, side)


## Direção (8 setores de 45°) a partir de um vetor (y para baixo = south).
static func direction_from_vector(v: Vector2) -> String:
	if v.length() < 0.001:
		return "south"
	var sector: int = posmod(roundi(v.angle() / (PI / 4.0)), 8)
	# ângulo 0 = east, 1 = south-east, 2 = south ... (sentido horário com y para baixo)
	var by_sector: Array[String] = ["east", "south-east", "south", "south-west",
		"west", "north-west", "north", "north-east"]
	return by_sector[sector]


## Espelho horizontal de uma direção (east <-> west...).
static func mirror(dir: String) -> String:
	match dir:
		"east": return "west"
		"west": return "east"
		"north-east": return "north-west"
		"north-west": return "north-east"
		"south-east": return "south-west"
		"south-west": return "south-east"
	return dir
