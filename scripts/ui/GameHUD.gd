## GameHUD.gd
## HUD principal (CanvasLayer) no estilo dark fantasy. Monta por código:
##  - Superior esquerdo : HudStatusPanel (medalhão da classe, nível, HP/MP/Energia)
##                        + rastreador de missão logo abaixo (toque = abre o Diário)
##  - Superior direito  : MinimapUI (moldura ornamental) + contador de Gold
##  - Base central      : barra de habilidades 1-4 + XP fina (dentro do MobileControls)
##  - Inferior direito  : atalhos Mochila / Personagem / Diário / Opções + ataque/interação
##  - Esquerda/meio     : feed de itens coletados;  base central: mensagens do sistema
##  - Janelas           : Inventário, Loja, Diário, Personagem, Opções (DarkWindow)
## Fica no grupo "hud" para que NPCs possam abrir a loja: get_first_node_in_group("hud").
class_name GameHUD
extends CanvasLayer

const MAX_MESSAGES := 4
const MAX_FEED := 4

var controls: MobileControls
var status_panel: HudStatusPanel
var minimap: MinimapUI
var inventory_ui: InventoryUI
var shop_ui: ShopUI
var journal_ui: JournalUI
var character_ui: CharacterUI
var options_ui: OptionsUI

var _root: Control
var _quest_title: Label
var _quest_progress: Label
var _gold_label: Label
var _message_box: VBoxContainer
var _feed_box: VBoxContainer
var _zone_banner: Label
var _death_overlay: Control
var _player: Player
var _windows: Array[DarkWindow] = []


func _ready() -> void:
	layer = 5
	add_to_group("hud")
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = DarkUI.make_theme()
	add_child(_root)

	controls = MobileControls.new()
	controls.name = "MobileControls"
	_root.add_child(controls)
	controls.menu_pressed.connect(_on_menu_pressed)

	_build_top_left()
	_build_top_right()
	_build_feeds()
	_build_windows()
	_build_death_overlay()

	GameManager.gold_changed.connect(_on_gold_changed)
	EventBus.notify.connect(show_message)
	EventBus.pickup_feed.connect(_on_pickup_feed)
	EventBus.safe_zone_changed.connect(_on_safe_zone_changed)
	EventBus.player_died.connect(_on_player_died)
	EventBus.player_respawned.connect(func() -> void: _death_overlay.visible = false)
	QuestManager.quest_started.connect(func(_q: Dictionary) -> void: _refresh_quest())
	QuestManager.quest_progress.connect(func(_q: Dictionary, _c: int, _r: int) -> void: _refresh_quest())
	QuestManager.quest_completed.connect(func(_q: Dictionary) -> void: _refresh_quest())
	QuestManager.all_quests_completed.connect(_refresh_quest)

	_on_gold_changed(GameManager.gold)
	_refresh_quest()


## Liga o HUD ao jogador (barras + controles).
func bind_player(p: Player) -> void:
	_player = p
	p.hp_changed.connect(status_panel.set_hp)
	p.mp_changed.connect(status_panel.set_mp)
	p.energy_changed.connect(status_panel.set_energy)
	controls.bind_player(p)
	p.bind_controls(controls)
	status_panel.set_hp(p.hp, p.get_stat_int("max_hp"))
	status_panel.set_mp(p.mp, p.get_stat_int("max_mp"))
	status_panel.set_energy(int(p.energy), Player.MAX_ENERGY)


# ---------------------------------------------------------------------------
# Construção
# ---------------------------------------------------------------------------
func _build_top_left() -> void:
	status_panel = HudStatusPanel.new()
	status_panel.name = "StatusPanel"
	status_panel.position = Vector2(10, 8)
	_root.add_child(status_panel)

	# Rastreador de missão (toque para abrir o Diário).
	var tracker: PanelContainer = PanelContainer.new()
	tracker.name = "QuestTracker"
	tracker.position = Vector2(14, 150)
	tracker.custom_minimum_size = Vector2(290, 0)
	tracker.add_theme_stylebox_override("panel", DarkUI.box(Color(0.04, 0.035, 0.04, 0.72), Color(DarkUI.BRONZE_DARK, 0.8), 1, 2, 8.0))
	tracker.mouse_filter = Control.MOUSE_FILTER_STOP
	tracker.gui_input.connect(_on_tracker_input)
	_root.add_child(tracker)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tracker.add_child(vb)
	var header: Label = DarkUI.make_label("◆ MISSÃO", 12, DarkUI.BRONZE)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(header)
	_quest_title = DarkUI.make_label("", 16, DarkUI.GOLD)
	_quest_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_quest_title)
	_quest_progress = DarkUI.make_label("", 14, DarkUI.TEXT)
	_quest_progress.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quest_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_quest_progress)


func _build_top_right() -> void:
	minimap = MinimapUI.new()
	minimap.name = "Minimap"
	minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	minimap.offset_left = -194
	minimap.offset_right = -14
	minimap.offset_top = 12
	minimap.offset_bottom = 162
	_root.add_child(minimap)

	var gold_row: PanelContainer = PanelContainer.new()
	gold_row.name = "GoldCounter"
	gold_row.add_theme_stylebox_override("panel", DarkUI.box(Color(0.04, 0.035, 0.04, 0.78), DarkUI.BRONZE_DARK, 1, 2, 5.0))
	gold_row.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	gold_row.offset_left = -160
	gold_row.offset_right = -14
	gold_row.offset_top = 170
	gold_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(gold_row)
	_gold_label = DarkUI.make_label("", 16, DarkUI.GOLD)
	_gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	gold_row.add_child(_gold_label)

	_zone_banner = DarkUI.make_label("", 24, DarkUI.GOLD)
	_zone_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_zone_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_zone_banner.offset_left = -320
	_zone_banner.offset_right = 320
	_zone_banner.offset_top = 64
	_zone_banner.add_theme_constant_override("outline_size", 6)
	_zone_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zone_banner.modulate.a = 0.0
	_root.add_child(_zone_banner)


func _build_feeds() -> void:
	# Mensagens do sistema: acima da barra de habilidades, sem cobrir o centro.
	_message_box = VBoxContainer.new()
	_message_box.name = "Messages"
	_message_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_message_box.offset_left = -300
	_message_box.offset_right = 300
	_message_box.offset_top = -250
	_message_box.offset_bottom = -132
	_message_box.alignment = BoxContainer.ALIGNMENT_END
	_message_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_message_box)

	# Feed de coleta: lado esquerdo, meio da tela (acima da área do joystick).
	_feed_box = VBoxContainer.new()
	_feed_box.name = "PickupFeed"
	_feed_box.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_feed_box.offset_left = 14
	_feed_box.offset_right = 274
	_feed_box.offset_top = -40
	_feed_box.offset_bottom = 120
	_feed_box.add_theme_constant_override("separation", 4)
	_feed_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_feed_box)


func _build_windows() -> void:
	inventory_ui = InventoryUI.new()
	shop_ui = ShopUI.new()
	journal_ui = JournalUI.new()
	character_ui = CharacterUI.new()
	options_ui = OptionsUI.new()
	_windows = [inventory_ui, shop_ui, journal_ui, character_ui, options_ui]
	for w: DarkWindow in _windows:
		w.visible = false
		_root.add_child(w)
		w.closed.connect(_on_window_closed)


func _build_death_overlay() -> void:
	var overlay: ColorRect = ColorRect.new()
	overlay.name = "DeathOverlay"
	overlay.color = Color(0.12, 0.0, 0.0, 0.55)
	_death_overlay = overlay
	_death_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_death_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_death_overlay.visible = false
	_root.add_child(_death_overlay)
	var lbl: Label = DarkUI.make_label("VOCÊ MORREU", 48, Color(0.85, 0.15, 0.12))
	lbl.add_theme_constant_override("outline_size", 10)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.set_anchors_preset(Control.PRESET_CENTER)
	lbl.offset_left = -300
	lbl.offset_right = 300
	lbl.offset_top = -60
	lbl.offset_bottom = 0
	_death_overlay.add_child(lbl)
	var sub: Label = DarkUI.make_label("Renascendo na cidade...", 18, DarkUI.TEXT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.set_anchors_preset(Control.PRESET_CENTER)
	sub.offset_left = -300
	sub.offset_right = 300
	sub.offset_top = 4
	sub.offset_bottom = 40
	_death_overlay.add_child(sub)


# ---------------------------------------------------------------------------
# Atualizações
# ---------------------------------------------------------------------------
func _on_gold_changed(gold: int) -> void:
	_gold_label.text = "%s  Gold" % InventoryUI._format_gold(gold)


func _refresh_quest() -> void:
	var q: Dictionary = QuestManager.get_active_quest()
	if q.is_empty():
		_quest_title.text = "Nenhuma missão"
		_quest_progress.text = "Todas as missões concluídas!"
		return
	_quest_title.text = String(q["title"])
	_quest_progress.text = QuestManager.get_progress_text()


func _on_tracker_input(event: InputEvent) -> void:
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		_toggle_window(journal_ui, "journal")


func _on_safe_zone_changed(inside: bool) -> void:
	_zone_banner.text = "Cidade de Partida  •  Zona Segura" if inside else "Arredores  •  Zona de Caça (Lv 1-10)"
	_zone_banner.add_theme_color_override("font_color", Color(0.6, 0.9, 0.55) if inside else Color(0.95, 0.4, 0.3))
	var tw: Tween = _zone_banner.create_tween()
	tw.tween_property(_zone_banner, "modulate:a", 1.0, 0.4)
	tw.tween_interval(2.0)
	tw.tween_property(_zone_banner, "modulate:a", 0.0, 0.8)


func _on_player_died() -> void:
	_close_all_windows()
	_death_overlay.visible = true


## Mensagem temporária acima da barra de habilidades.
func show_message(text: String, color: Color = Color.WHITE) -> void:
	var lbl: Label = DarkUI.make_label(text, 17, color)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_constant_override("outline_size", 5)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_message_box.add_child(lbl)
	while _message_box.get_child_count() > MAX_MESSAGES:
		var oldest: Node = _message_box.get_child(0)
		_message_box.remove_child(oldest)
		oldest.queue_free()
	var tw: Tween = lbl.create_tween()
	tw.tween_interval(2.5)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.8)
	tw.tween_callback(lbl.queue_free)


## Entrada do feed de coleta: barra colorida + nome + quantidade.
func _on_pickup_feed(title_text: String, subtitle: String, amount: int, color: Color) -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", DarkUI.box(Color(0.04, 0.035, 0.04, 0.8), Color(color, 0.7), 1, 2, 6.0))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)
	var bar: ColorRect = ColorRect.new()
	bar.color = color
	bar.custom_minimum_size = Vector2(4, 30)
	row.add_child(bar)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(vb)
	vb.add_child(DarkUI.make_label(title_text, 14, color))
	vb.add_child(DarkUI.make_label(subtitle, 11, DarkUI.TEXT_DIM))
	var qty: Label = DarkUI.make_label("+%d" % amount, 16, DarkUI.TEXT)
	qty.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(qty)
	_feed_box.add_child(panel)
	while _feed_box.get_child_count() > MAX_FEED:
		var oldest: Node = _feed_box.get_child(0)
		_feed_box.remove_child(oldest)
		oldest.queue_free()
	panel.modulate.a = 0.0
	var tw: Tween = panel.create_tween()
	tw.tween_property(panel, "modulate:a", 1.0, 0.15)
	tw.tween_interval(3.0)
	tw.tween_property(panel, "modulate:a", 0.0, 0.6)
	tw.tween_callback(panel.queue_free)


# ---------------------------------------------------------------------------
# Janelas
# ---------------------------------------------------------------------------
func _on_menu_pressed(id: String) -> void:
	match id:
		"bag": _toggle_window(inventory_ui, id)
		"character": _toggle_window(character_ui, id)
		"journal": _toggle_window(journal_ui, id)
		"options": _toggle_window(options_ui, id)


func toggle_inventory() -> void:
	_toggle_window(inventory_ui, "bag")


func _toggle_window(win: DarkWindow, _id: String) -> void:
	if win.visible:
		win.close()
		return
	_close_all_windows(win)
	if win == inventory_ui:
		inventory_ui.open()
	elif win == journal_ui:
		journal_ui.open()
	elif win == character_ui:
		character_ui.open()
	elif win == options_ui:
		options_ui.open()
	_sync_window_state()


func open_shop(npc: NPCShop) -> void:
	if shop_ui.visible:
		return
	_close_all_windows(shop_ui)
	shop_ui.open(npc)
	_sync_window_state()


func _close_all_windows(except: DarkWindow = null) -> void:
	for w: DarkWindow in _windows:
		if w != except and w.visible:
			w.close()


func _on_window_closed() -> void:
	_sync_window_state()


## Atalhos acesos + modo janela (sem joystick/ataque enquanto houver janela aberta).
func _sync_window_state() -> void:
	var any_open: bool = false
	for w: DarkWindow in _windows:
		any_open = any_open or w.visible
	controls.set_panel_mode(any_open)
	controls.set_menu_toggled("bag", inventory_ui.visible)
	controls.set_menu_toggled("character", character_ui.visible)
	controls.set_menu_toggled("journal", journal_ui.visible)
	controls.set_menu_toggled("options", options_ui.visible)


func _unhandled_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_I, KEY_B: _toggle_window(inventory_ui, "bag")
		KEY_C: _toggle_window(character_ui, "character")
		KEY_L: _toggle_window(journal_ui, "journal")
		KEY_ESCAPE:
			var any_open: bool = false
			for w: DarkWindow in _windows:
				any_open = any_open or w.visible
			if any_open:
				_close_all_windows()
			else:
				_toggle_window(options_ui, "options")
