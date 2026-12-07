## CharacterUI.gd
## Janela "PERSONAGEM": retrato/classe/nível, XP e atributos finais (classe + nível +
## equipamentos). Atualiza quando os atributos ou equipamentos mudam.
class_name CharacterUI
extends DarkWindow

var _header: Label
var _xp_label: Label
var _attr_grid: GridContainer


func _init() -> void:
	title = "PERSONAGEM"
	placement = "right"
	window_size = Vector2(520, 520)


func _build_content() -> void:
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	body.add_child(vb)

	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	vb.add_child(top)
	var medal: _Medal = _Medal.new()
	medal.custom_minimum_size = Vector2(110, 110)
	top.add_child(medal)
	var info: VBoxContainer = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(info)
	_header = DarkUI.make_label("", 20, DarkUI.GOLD)
	info.add_child(_header)
	_xp_label = DarkUI.make_label("", 14, DarkUI.TEXT)
	info.add_child(_xp_label)

	var panel: PanelContainer = DarkWindow.inset_panel()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(panel)
	_attr_grid = GridContainer.new()
	_attr_grid.columns = 2
	_attr_grid.add_theme_constant_override("h_separation", 30)
	_attr_grid.add_theme_constant_override("v_separation", 6)
	panel.add_child(_attr_grid)

	GameManager.stats_changed.connect(_refresh_if_visible)
	GameManager.xp_changed.connect(func(_x: int, _n: int) -> void: _refresh_if_visible())
	InventoryManager.equipment_changed.connect(func(_s: int) -> void: _refresh_if_visible())


func open() -> void:
	open_window()
	refresh()


func _refresh_if_visible() -> void:
	if visible:
		refresh()


func refresh() -> void:
	_header.text = "%s\n%s  •  Nível %d" % [GameManager.nickname,
		Enums.class_display_name(GameManager.char_class), GameManager.level]
	_xp_label.text = "XP: %d / %d" % [GameManager.xp, GameManager.xp_to_next_level()]
	for c: Node in _attr_grid.get_children():
		_attr_grid.remove_child(c)
		c.queue_free()
	var s: Dictionary = GameManager.compute_stats()
	if GameManager.player != null:
		s = GameManager.player.stats
	var rows: Array = [
		["Vitalidade", str(int(s.get("vit", 0)))],
		["Inteligência", str(int(s.get("int", 0)))],
		["Força", str(int(s.get("str", 0)))],
		["Destreza", str(int(s.get("dex", 0)))],
		["HP Máximo", str(int(s.get("max_hp", 0)))],
		["MP Máximo", str(int(s.get("max_mp", 0)))],
		["Ataque", str(int(s.get("attack", 0)))],
		["Ataque Mágico", str(int(s.get("magic_attack", 0)))],
		["Defesa", str(int(s.get("defense", 0)))],
		["Vel. Ataque", "%.2f" % float(s.get("attack_speed", 1.0))],
		["Vel. Movimento", str(int(s.get("move_speed", 0)))],
	]
	for row: Variant in rows:
		var pair: Array = row
		_attr_grid.add_child(DarkUI.make_label(String(pair[0]), 15, DarkUI.TEXT_DIM))
		_attr_grid.add_child(DarkUI.make_label(String(pair[1]), 15, DarkUI.TEXT))


## Medalhão com o retrato da classe (mesmo desenho da HUD).
class _Medal extends Control:
	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.45
		draw_circle(c, r + 4.0, DarkUI.BRONZE_DARK)
		draw_circle(c, r, Color(0.06, 0.05, 0.05))
		draw_arc(c, r, 0.0, TAU, 48, DarkUI.BRONZE, 2.0, true)
		var info: Dictionary = GameManager.get_class_info()
		var col: Color = info.get("color", Color.GRAY)
		HudStatusPanel.draw_hooded_portrait(self, c, r * 0.9, col)
