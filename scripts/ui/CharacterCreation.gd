## CharacterCreation.gd
## Tela inicial: digitar Nickname e escolher uma das 4 classes.
## Monta a interface por código (pode ser substituída por uma cena feita no editor).
extends Control

const NICK_MIN := 3
const NICK_MAX := 16

var _nick_edit: LineEdit
var _error_label: Label
var _desc_label: Label
var _class_buttons: Dictionary = {} # classe -> Button
var _selected_class: int = Enums.CharClass.WARRIOR


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.08, 0.12)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(900, 0)
	vb.add_theme_constant_override("separation", 14)
	center.add_child(vb)

	var title := Label.new()
	title.text = "Criar Personagem"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", Color.GOLD)
	vb.add_child(title)

	_nick_edit = LineEdit.new()
	_nick_edit.placeholder_text = "Digite seu Nickname"
	_nick_edit.max_length = NICK_MAX
	_nick_edit.custom_minimum_size = Vector2(0, 60)
	_nick_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_nick_edit.add_theme_font_size_override("font_size", 24)
	_nick_edit.text_submitted.connect(func(_t: String) -> void: _on_start_pressed())
	vb.add_child(_nick_edit)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	vb.add_child(grid)
	var group := ButtonGroup.new()
	for c in GameManager.CLASS_DATA.keys():
		var info: Dictionary = GameManager.CLASS_DATA[c]
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = group
		b.text = info.name
		b.custom_minimum_size = Vector2(215, 110)
		b.add_theme_font_size_override("font_size", 22)
		var sb := StyleBoxFlat.new()
		sb.bg_color = (info.color as Color).darkened(0.5)
		sb.set_corner_radius_all(10)
		var sb_pressed := sb.duplicate() as StyleBoxFlat
		sb_pressed.bg_color = info.color
		sb_pressed.set_border_width_all(4)
		sb_pressed.border_color = Color.GOLD
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
		b.add_theme_stylebox_override("pressed", sb_pressed)
		b.add_theme_stylebox_override("hover_pressed", sb_pressed)
		b.pressed.connect(_select_class.bind(c))
		grid.add_child(b)
		_class_buttons[c] = b

	_desc_label = Label.new()
	_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desc_label.custom_minimum_size = Vector2(0, 90)
	_desc_label.add_theme_font_size_override("font_size", 18)
	vb.add_child(_desc_label)

	_error_label = Label.new()
	_error_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_error_label.add_theme_color_override("font_color", Color.TOMATO)
	vb.add_child(_error_label)

	var start := Button.new()
	start.text = "Entrar no Mundo"
	start.custom_minimum_size = Vector2(0, 70)
	start.add_theme_font_size_override("font_size", 26)
	start.pressed.connect(_on_start_pressed)
	vb.add_child(start)

	(_class_buttons[_selected_class] as Button).button_pressed = true
	_select_class(_selected_class)


func _select_class(c: int) -> void:
	_selected_class = c
	var info: Dictionary = GameManager.CLASS_DATA[c]
	var base: Dictionary = info.base
	_desc_label.text = "%s\nVIT %d  •  INT %d  •  FOR %d  •  DES %d\nVocê começa sem equipamentos, Nível 1 e %d Gold." % [
		info.description, base["vit"], base["int"], base["str"], base["dex"], GameManager.STARTING_GOLD]


func _on_start_pressed() -> void:
	var nick := _nick_edit.text.strip_edges()
	if nick.length() < NICK_MIN:
		_error_label.text = "O nickname precisa ter pelo menos %d caracteres." % NICK_MIN
		return
	var regex := RegEx.create_from_string("^[A-Za-z0-9_]+$")
	if regex.search(nick) == null:
		_error_label.text = "Use apenas letras, números e _ (sem espaços)."
		return
	GameManager.create_character(nick, _selected_class)
	GameManager.start_game()
