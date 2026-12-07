## InventoryUI.gd
## Janela de Inventário + Equipamentos (7 slots) + atributos do personagem.
## Toque num item para ver detalhes; use os botões de ação para Equipar/Usar/Desequipar.
class_name InventoryUI
extends PanelContainer

signal closed

const COLUMNS := 6
const SLOT_SIZE := Vector2(78, 64)

var _equip_buttons: Dictionary = {}       # slot -> Button
var _inv_buttons: Array[Button] = []
var _details: Label
var _stats_label: Label
var _action_btn: Button
var _unequip_btn: Button
var _selected_index: int = -1             # índice no inventário
var _selected_slot: int = Enums.EquipSlot.NONE


func _ready() -> void:
	set_anchors_preset(Control.PRESET_CENTER)
	custom_minimum_size = Vector2(1060, 600)
	offset_left = -530
	offset_right = 530
	offset_top = -300
	offset_bottom = 300
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.07, 0.1, 0.95)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(14)
	sb.border_color = Color(0.6, 0.5, 0.3)
	sb.set_border_width_all(2)
	add_theme_stylebox_override("panel", sb)
	_build()
	InventoryManager.inventory_changed.connect(_refresh_if_visible)
	InventoryManager.equipment_changed.connect(func(_s: int) -> void: _refresh_if_visible())
	GameManager.stats_changed.connect(_refresh_if_visible)


func _build() -> void:
	var root := HBoxContainer.new()
	root.add_theme_constant_override("separation", 16)
	add_child(root)

	# --- Coluna 1: equipamentos + atributos ---
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(300, 0)
	root.add_child(left)
	left.add_child(_title("Equipamentos"))
	for slot in Enums.EQUIP_SLOTS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(300, 46)
		b.clip_text = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(_on_equip_slot_pressed.bind(slot))
		left.add_child(b)
		_equip_buttons[slot] = b
	_stats_label = Label.new()
	_stats_label.add_theme_font_size_override("font_size", 14)
	left.add_child(_stats_label)

	# --- Coluna 2: grade do inventário ---
	var mid := VBoxContainer.new()
	root.add_child(mid)
	mid.add_child(_title("Inventário"))
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	mid.add_child(grid)
	for i in InventoryManager.INVENTORY_SIZE:
		var b := Button.new()
		b.custom_minimum_size = SLOT_SIZE
		b.clip_text = true
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(_on_inventory_pressed.bind(i))
		grid.add_child(b)
		_inv_buttons.append(b)

	# --- Coluna 3: detalhes e ações ---
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(220, 0)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(right)
	right.add_child(_title("Detalhes"))
	_details = Label.new()
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_details.add_theme_font_size_override("font_size", 14)
	right.add_child(_details)
	_action_btn = _big_button("Usar / Equipar", _on_action_pressed)
	right.add_child(_action_btn)
	_unequip_btn = _big_button("Desequipar", _on_unequip_pressed)
	right.add_child(_unequip_btn)
	right.add_child(_big_button("Fechar", close))


func _title(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", Color.GOLD)
	return l


func _big_button(t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(200, 56)
	b.pressed.connect(cb)
	return b


# ---------------------------------------------------------------------------
func open() -> void:
	visible = true
	_selected_index = -1
	_selected_slot = Enums.EquipSlot.NONE
	refresh()


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _refresh_if_visible() -> void:
	if visible:
		refresh()


func refresh() -> void:
	for slot in Enums.EQUIP_SLOTS:
		var it := InventoryManager.get_equipped(slot)
		var b: Button = _equip_buttons[slot]
		b.text = "%s: %s" % [Enums.slot_display_name(slot), it.get_display_name() if it else "—"]
		b.modulate = it.placeholder_color.lightened(0.5) if it else Color.WHITE
	for i in _inv_buttons.size():
		var it := InventoryManager.get_item(i)
		var b: Button = _inv_buttons[i]
		b.text = _short_name(it) if it else ""
		b.tooltip_text = it.get_tooltip() if it else ""
		b.modulate = it.placeholder_color.lightened(0.55) if it else Color(1, 1, 1, 0.7)
	_update_details()
	_update_stats()


func _short_name(it: ItemData) -> String:
	var n: String = it.display_name.split(" ")[0]
	if it.upgrade_level > 0:
		n += "+%d" % it.upgrade_level
	if it.stackable:
		n += " x%d" % it.quantity
	return n


func _update_details() -> void:
	var it: ItemData = null
	if _selected_index >= 0:
		it = InventoryManager.get_item(_selected_index)
	elif _selected_slot != Enums.EquipSlot.NONE:
		it = InventoryManager.get_equipped(_selected_slot)
	_details.text = it.get_tooltip() if it else "Toque em um item para ver os detalhes."
	_action_btn.disabled = it == null or _selected_index < 0
	_action_btn.text = "Equipar" if (it and it.is_equipment()) else "Usar"
	_unequip_btn.disabled = _selected_slot == Enums.EquipSlot.NONE or it == null


func _update_stats() -> void:
	var p: Player = GameManager.player
	if p == null:
		return
	var s: Dictionary = p.stats
	_stats_label.text = "Ataque: %d   Mágico: %d\nDefesa: %d   HP: %d   MP: %d\nVel. Ataque: %.2f   Vel. Mov.: %d" % [
		int(s["attack"]), int(s["magic_attack"]), int(s["defense"]), int(s["max_hp"]), int(s["max_mp"]),
		float(s["attack_speed"]), int(s["move_speed"])]


func _on_inventory_pressed(index: int) -> void:
	# Toque duplo no mesmo item = usar/equipar rapidamente.
	if _selected_index == index and InventoryManager.get_item(index) != null:
		_on_action_pressed()
		return
	_selected_index = index
	_selected_slot = Enums.EquipSlot.NONE
	_update_details()


func _on_equip_slot_pressed(slot: int) -> void:
	_selected_slot = slot
	_selected_index = -1
	_update_details()


func _on_action_pressed() -> void:
	if _selected_index < 0:
		return
	InventoryManager.use_item(_selected_index)
	_selected_index = -1
	refresh()


func _on_unequip_pressed() -> void:
	if _selected_slot == Enums.EquipSlot.NONE:
		return
	InventoryManager.unequip(_selected_slot)
	_selected_slot = Enums.EquipSlot.NONE
	refresh()
