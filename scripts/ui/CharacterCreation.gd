## CharacterCreation.gd
## Tela inicial (dark fantasy): digitar Nickname e escolher uma das 4 classes.
## Monta a interface por código (pode ser substituída por uma cena feita no editor).
extends Control

const NICK_MIN := 3
const NICK_MAX := 16

var _nick_edit: LineEdit
var _error_label: Label
var _desc_label: Label
var _class_buttons: Dictionary = {} # classe (int) -> _ClassCard
var _selected_class: int = Enums.CharClass.ARCHER


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = DarkUI.make_theme()

	var bg: _Backdrop = _Backdrop.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var frame: _Frame = _Frame.new()
	center.add_child(frame)
	var margin: MarginContainer = MarginContainer.new()
	for side: String in ["margin_left", "margin_right"]:
		margin.add_theme_constant_override(side, 34)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 26)
	frame.add_child(margin)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.custom_minimum_size = Vector2(900, 0)
	vb.add_theme_constant_override("separation", 12)
	margin.add_child(vb)

	var title: Label = DarkUI.make_label("CRIAR PERSONAGEM", 34, DarkUI.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_constant_override("outline_size", 6)
	vb.add_child(title)

	_nick_edit = LineEdit.new()
	_nick_edit.placeholder_text = "Digite seu Nickname"
	_nick_edit.max_length = NICK_MAX
	_nick_edit.text = "Conrado"
	_nick_edit.custom_minimum_size = Vector2(0, 56)
	_nick_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_nick_edit.add_theme_font_size_override("font_size", 22)
	_nick_edit.text_submitted.connect(func(_t: String) -> void: _on_start_pressed())
	vb.add_child(_nick_edit)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	vb.add_child(grid)
	var group: ButtonGroup = ButtonGroup.new()
	for key: Variant in GameManager.CLASS_DATA.keys():
		var c: int = int(key)
		var info: Dictionary = GameManager.CLASS_DATA[c]
		var card: _ClassCard = _ClassCard.new()
		card.toggle_mode = true
		card.button_group = group
		card.class_name_text = String(info["name"])
		card.class_color = info["color"]
		card.custom_minimum_size = Vector2(214, 170)
		var sprite_data: Dictionary = SpriteSheetLoader.load_folder(String(info.get("sprite_folder", "")))
		if not sprite_data.is_empty():
			card.portrait = SpriteSheetLoader.portrait_of(sprite_data)
			card.portrait_region = SpriteSheetLoader.bust_region(sprite_data)
		card.pressed.connect(_select_class.bind(c))
		grid.add_child(card)
		_class_buttons[c] = card

	var desc_panel: PanelContainer = PanelContainer.new()
	desc_panel.add_theme_stylebox_override("panel", DarkUI.box(DarkUI.INSET, DarkUI.BRONZE_DARK, 1, 2, 10.0))
	vb.add_child(desc_panel)
	_desc_label = DarkUI.make_label("", 16, DarkUI.TEXT)
	_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desc_label.custom_minimum_size = Vector2(0, 76)
	desc_panel.add_child(_desc_label)

	_error_label = DarkUI.make_label("", 15, Color(1.0, 0.4, 0.3))
	_error_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_error_label)

	var start: Button = DarkUI.make_button("ENTRAR NO MUNDO", Vector2(0, 64))
	start.add_theme_font_size_override("font_size", 24)
	start.add_theme_stylebox_override("normal", DarkUI.box(Color(0.25, 0.08, 0.05), DarkUI.BRONZE, 2, 3, 8.0))
	start.add_theme_stylebox_override("hover", DarkUI.box(Color(0.35, 0.1, 0.06), DarkUI.GOLD, 2, 3, 8.0))
	start.pressed.connect(_on_start_pressed)
	vb.add_child(start)

	var first: _ClassCard = _class_buttons[_selected_class]
	first.button_pressed = true
	_select_class(_selected_class)


func _select_class(c: int) -> void:
	_selected_class = c
	var info: Dictionary = GameManager.CLASS_DATA[c]
	var base: Dictionary = info["base"]
	_desc_label.text = "%s\nVIT %d  •  INT %d  •  FOR %d  •  DES %d\nVocê começa sem equipamentos, Nível 1 e %d Gold." % [
		String(info["description"]), int(base["vit"]), int(base["int"]), int(base["str"]), int(base["dex"]),
		GameManager.STARTING_GOLD]


func _on_start_pressed() -> void:
	var nick: String = _nick_edit.text.strip_edges()
	if nick.length() < NICK_MIN:
		_error_label.text = "O nickname precisa ter pelo menos %d caracteres." % NICK_MIN
		return
	var regex: RegEx = RegEx.create_from_string("^[A-Za-z0-9_]+$")
	if regex.search(nick) == null:
		_error_label.text = "Use apenas letras, números e _ (sem espaços)."
		return
	GameManager.create_character(nick, _selected_class)
	GameManager.start_game()


# ---------------------------------------------------------------------------
# Peças desenhadas
# ---------------------------------------------------------------------------
## Fundo: gradiente escuro com brilho quente (fogueira) e vinheta.
class _Backdrop extends Control:
	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.03, 0.03, 0.045))
		var c: Vector2 = Vector2(size.x * 0.5, size.y * 1.05)
		for i: int in 10:
			var t: float = float(i) / 10.0
			draw_circle(c, size.y * (1.1 - t * 0.9), Color(0.35, 0.14, 0.05, 0.035 + t * 0.01))
		# Vinheta: faixas escuras nas bordas.
		for i: int in 6:
			var m: float = float(i) * 18.0
			draw_rect(Rect2(m, m, size.x - m * 2.0, size.y - m * 2.0), Color(0, 0, 0, 0.12), false, 18.0)


## Moldura ornamentada do painel central.
class _Frame extends PanelContainer:
	func _ready() -> void:
		add_theme_stylebox_override("panel", StyleBoxEmpty.new())

	func _draw() -> void:
		DarkUI.draw_frame(self, Rect2(Vector2.ZERO, size), DarkUI.BG, true)


## Cartão de classe: medalhão com retrato encapuzado na cor da classe + nome.
class _ClassCard extends Button:
	var class_name_text: String = ""
	var class_color: Color = Color.GRAY
	## Sprite real da classe (pacote Noru), se existir.
	var portrait: Texture2D = null
	var portrait_region: Rect2 = Rect2()

	func _ready() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var empty: StyleBoxEmpty = StyleBoxEmpty.new()
		for st: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			add_theme_stylebox_override(st, empty)
		toggled.connect(func(_on: bool) -> void: queue_redraw())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		var sel: bool = button_pressed
		draw_rect(r, Color(0.07, 0.06, 0.06) if not sel else class_color.darkened(0.75))
		draw_rect(r, DarkUI.GOLD if sel else (DarkUI.BRONZE if is_hovered() else DarkUI.BRONZE_DARK), false, 3.0 if sel else 2.0)
		var c: Vector2 = Vector2(size.x * 0.5, 66)
		draw_circle(c, 50.0, DarkUI.BRONZE_DARK)
		draw_circle(c, 46.0, Color(0.05, 0.04, 0.05))
		draw_arc(c, 47.0, 0.0, TAU, 48, DarkUI.GOLD if sel else DarkUI.BRONZE, 2.0, true)
		if portrait != null:
			draw_texture_rect_region(portrait, Rect2(c - Vector2(40, 40), Vector2(80, 80)), portrait_region)
		else:
			HudStatusPanel.draw_hooded_portrait(self, c, 42.0, class_color)
		DarkUI.draw_text_centered(self, Vector2(size.x * 0.5, size.y - 26.0), class_name_text, 20,
			DarkUI.GOLD if sel else DarkUI.TEXT)
		if sel:
			DarkUI.draw_diamond(self, Vector2(size.x * 0.5, 2.0), 6.0, DarkUI.GOLD)
