## GameHUD.gd
## HUD principal (CanvasLayer). Monta por código:
##  - Controles touch (MobileControls)
##  - Painel do personagem: nome/classe/nível, barras de HP, MP e XP, Gold
##  - Rastreador de missão (canto superior direito)
##  - Log de mensagens, indicador de Zona Segura, aviso de morte
##  - Janelas de Inventário e Loja
## Fica no grupo "hud" para que NPCs possam abrir a loja: get_first_node_in_group("hud").
class_name GameHUD
extends CanvasLayer

const MAX_MESSAGES := 5

var controls: MobileControls
var inventory_ui: InventoryUI
var shop_ui: ShopUI

var _root: Control
var _name_label: Label
var _hp_bar: ProgressBar
var _mp_bar: ProgressBar
var _xp_bar: ProgressBar
var _gold_label: Label
var _quest_title: Label
var _quest_desc: Label
var _quest_progress: Label
var _message_box: VBoxContainer
var _zone_label: Label
var _death_label: Label
var _player: Player
var _open_panels: int = 0


func _ready() -> void:
	layer = 5
	add_to_group("hud")
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	controls = MobileControls.new()
	controls.name = "MobileControls"
	_root.add_child(controls)

	_build_status_panel()
	_build_quest_panel()
	_build_messages()
	_build_windows()

	GameManager.gold_changed.connect(_on_gold_changed)
	GameManager.xp_changed.connect(_on_xp_changed)
	GameManager.level_up.connect(func(_lv: int) -> void: _refresh_header())
	EventBus.notify.connect(show_message)
	EventBus.safe_zone_changed.connect(_on_safe_zone_changed)
	EventBus.player_died.connect(func() -> void: _death_label.visible = true)
	EventBus.player_respawned.connect(func() -> void: _death_label.visible = false)
	QuestManager.quest_started.connect(func(_q: Dictionary) -> void: _refresh_quest())
	QuestManager.quest_progress.connect(func(_q: Dictionary, _c: int, _r: int) -> void: _refresh_quest())
	QuestManager.quest_completed.connect(func(_q: Dictionary) -> void: _refresh_quest())
	QuestManager.all_quests_completed.connect(_refresh_quest)

	_refresh_header()
	_on_gold_changed(GameManager.gold)
	_on_xp_changed(GameManager.xp, GameManager.xp_to_next_level())
	_refresh_quest()


## Liga o HUD ao jogador (barras + controles).
func bind_player(p: Player) -> void:
	_player = p
	p.hp_changed.connect(_on_hp_changed)
	p.mp_changed.connect(_on_mp_changed)
	controls.bind_player(p)
	p.bind_controls(controls)
	_on_hp_changed(p.hp, p.get_stat_int("max_hp"))
	_on_mp_changed(p.mp, p.get_stat_int("max_mp"))


# ---------------------------------------------------------------------------
# Construção
# ---------------------------------------------------------------------------
func _build_status_panel() -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(12, 12)
	panel.custom_minimum_size = Vector2(330, 0)
	panel.add_theme_stylebox_override("panel", _panel_style())
	_root.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	panel.add_child(vb)

	_name_label = Label.new()
	_name_label.add_theme_font_size_override("font_size", 18)
	vb.add_child(_name_label)
	_hp_bar = _make_bar(Color(0.8, 0.15, 0.15), 22)
	vb.add_child(_hp_bar)
	_mp_bar = _make_bar(Color(0.2, 0.35, 0.9), 18)
	vb.add_child(_mp_bar)
	_xp_bar = _make_bar(Color(0.9, 0.75, 0.2), 10)
	vb.add_child(_xp_bar)

	var row := HBoxContainer.new()
	vb.add_child(row)
	_gold_label = Label.new()
	_gold_label.add_theme_color_override("font_color", Color.GOLD)
	_gold_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_gold_label)
	var inv_btn := Button.new()
	inv_btn.text = "Inventário"
	inv_btn.custom_minimum_size = Vector2(120, 44)
	inv_btn.pressed.connect(toggle_inventory)
	row.add_child(inv_btn)

	_zone_label = Label.new()
	_zone_label.add_theme_color_override("font_color", Color.LIGHT_GREEN)
	_zone_label.text = ""
	vb.add_child(_zone_label)


func _build_quest_panel() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style())
	panel.custom_minimum_size = Vector2(300, 0)
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_root.add_child(panel)
	# PRESET_TOP_RIGHT ancora em (1,0); offsets negativos posicionam à esquerda da borda.
	panel.offset_left = -312
	panel.offset_right = -12
	panel.offset_top = 12
	var vb := VBoxContainer.new()
	panel.add_child(vb)
	var header := Label.new()
	header.text = "MISSÃO"
	header.add_theme_color_override("font_color", Color.GOLD)
	header.add_theme_font_size_override("font_size", 13)
	vb.add_child(header)
	_quest_title = Label.new()
	_quest_title.add_theme_font_size_override("font_size", 17)
	vb.add_child(_quest_title)
	_quest_desc = Label.new()
	_quest_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quest_desc.add_theme_font_size_override("font_size", 13)
	_quest_desc.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
	vb.add_child(_quest_desc)
	_quest_progress = Label.new()
	_quest_progress.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
	vb.add_child(_quest_progress)


func _build_messages() -> void:
	_message_box = VBoxContainer.new()
	_message_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_message_box.offset_left = -300
	_message_box.offset_right = 300
	_message_box.offset_top = 70
	_message_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	_message_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_message_box)

	_death_label = Label.new()
	_death_label.text = "VOCÊ MORREU\nRenascendo na cidade..."
	_death_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death_label.add_theme_font_size_override("font_size", 40)
	_death_label.add_theme_color_override("font_color", Color.TOMATO)
	_death_label.add_theme_constant_override("outline_size", 8)
	_death_label.set_anchors_preset(Control.PRESET_CENTER)
	_death_label.offset_left = -300
	_death_label.offset_right = 300
	_death_label.offset_top = -60
	_death_label.offset_bottom = 60
	_death_label.visible = false
	_root.add_child(_death_label)


func _build_windows() -> void:
	inventory_ui = InventoryUI.new()
	inventory_ui.visible = false
	inventory_ui.closed.connect(_on_panel_closed)
	_root.add_child(inventory_ui)
	shop_ui = ShopUI.new()
	shop_ui.visible = false
	shop_ui.closed.connect(_on_panel_closed)
	_root.add_child(shop_ui)


func _make_bar(color: Color, height: float) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(300, height)
	bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.6)
	bg.set_corner_radius_all(4)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	if height >= 16:
		var lbl := Label.new()
		lbl.name = "Text"
		lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 13)
		bar.add_child(lbl)
	return bar


static func _panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.08, 0.7)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(10)
	return sb


# ---------------------------------------------------------------------------
# Atualizações
# ---------------------------------------------------------------------------
func _set_bar(bar: ProgressBar, value: int, max_value: int, prefix: String) -> void:
	bar.max_value = maxi(1, max_value)
	bar.value = value
	var lbl := bar.get_node_or_null("Text") as Label
	if lbl:
		lbl.text = "%s %d / %d" % [prefix, value, max_value]


func _on_hp_changed(hp: int, max_hp: int) -> void:
	_set_bar(_hp_bar, hp, max_hp, "HP")


func _on_mp_changed(mp: int, max_mp: int) -> void:
	_set_bar(_mp_bar, mp, max_mp, "MP")


func _on_xp_changed(xp: int, to_next: int) -> void:
	_xp_bar.max_value = maxi(1, to_next)
	_xp_bar.value = xp
	_xp_bar.tooltip_text = "XP %d / %d" % [xp, to_next]


func _on_gold_changed(gold: int) -> void:
	_gold_label.text = "Gold: %d" % gold


func _refresh_header() -> void:
	_name_label.text = "%s  •  %s  •  Lv.%d" % [GameManager.nickname,
		Enums.class_display_name(GameManager.char_class), GameManager.level]


func _refresh_quest() -> void:
	var q: Dictionary = QuestManager.get_active_quest()
	if q.is_empty():
		_quest_title.text = "Nenhuma missão"
		_quest_desc.text = "Você concluiu todas as missões disponíveis."
		_quest_progress.text = ""
		return
	_quest_title.text = String(q["title"])
	_quest_desc.text = String(q["description"])
	_quest_progress.text = QuestManager.get_progress_text()


func _on_safe_zone_changed(inside: bool) -> void:
	_zone_label.text = "◆ Zona Segura" if inside else ""


## Mensagem temporária no centro superior da tela.
func show_message(text: String, color: Color = Color.WHITE) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 6)
	lbl.add_theme_font_size_override("font_size", 18)
	_message_box.add_child(lbl)
	while _message_box.get_child_count() > MAX_MESSAGES:
		var oldest := _message_box.get_child(0)
		_message_box.remove_child(oldest)
		oldest.queue_free()
	var tw := lbl.create_tween()
	tw.tween_interval(2.5)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.8)
	tw.tween_callback(lbl.queue_free)


# ---------------------------------------------------------------------------
# Janelas
# ---------------------------------------------------------------------------
func toggle_inventory() -> void:
	if inventory_ui.visible:
		inventory_ui.close()
	else:
		_open_panel(inventory_ui)
		inventory_ui.open()


func open_shop(npc: NPCShop) -> void:
	if shop_ui.visible:
		return
	_open_panel(shop_ui)
	shop_ui.open(npc)


func _open_panel(_panel: Control) -> void:
	_open_panels += 1
	controls.set_active(false)


func _on_panel_closed() -> void:
	_open_panels = maxi(0, _open_panels - 1)
	if _open_panels == 0:
		controls.set_active(true)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.physical_keycode == KEY_I:
		toggle_inventory()
