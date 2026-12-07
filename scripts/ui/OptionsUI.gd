## OptionsUI.gd
## Janela "OPÇÕES": chuva liga/desliga, neblina/vinheta, tamanho dos controles e
## voltar ao menu de criação de personagem.
class_name OptionsUI
extends DarkWindow

var _rain_btn: Button


func _init() -> void:
	title = "OPÇÕES"
	placement = "right"
	window_size = Vector2(440, 360)


func _build_content() -> void:
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	body.add_child(vb)
	vb.add_child(DarkWindow.section_title("AMBIENTE"))
	_rain_btn = DarkUI.make_button("", Vector2(0, 52))
	_rain_btn.pressed.connect(_toggle_rain)
	vb.add_child(_rain_btn)
	vb.add_child(DarkWindow.section_title("JOGO"))
	var menu_btn: Button = DarkUI.make_button("Voltar ao Menu", Vector2(0, 52))
	menu_btn.pressed.connect(_back_to_menu)
	vb.add_child(menu_btn)
	var hint: Label = DarkUI.make_label("PC: WASD move • Espaço ataca • E interage • 1-4 habilidades • I mochila", 12, DarkUI.TEXT_DIM)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(hint)
	_update_labels()


func open() -> void:
	open_window()
	_update_labels()


func _update_labels() -> void:
	_rain_btn.text = "Chuva: %s" % ("LIGADA" if GameManager.rain_enabled else "DESLIGADA")


func _toggle_rain() -> void:
	GameManager.rain_enabled = not GameManager.rain_enabled
	EventBus.rain_toggled.emit(GameManager.rain_enabled)
	_update_labels()


func _back_to_menu() -> void:
	close()
	get_tree().change_scene_to_file(GameManager.CHARACTER_CREATION_SCENE)
