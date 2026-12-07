## InventoryUI.gd
## Janela "INVENTÁRIO" no estilo dark fantasy:
##  - Esquerda: silhuetas dos 7 slots de equipamento em volta de um "boneco" (paper doll).
##  - Direita: grelha de itens (30 slots), barra de capacidade/peso e contador de Gold.
##  - Base: painel de detalhes do item selecionado + botões Equipar/Usar e Desequipar.
## Toque duplo num item da grelha = usar/equipar rapidamente.
class_name InventoryUI
extends DarkWindow

const COLUMNS := 5
const SLOT := 56.0
const DOLL_SLOT := 54.0

## Posições dos slots em volta do boneco (relativas ao painel de equipamento 200x300).
const DOLL_POS := {
	Enums.EquipSlot.HELMET: Vector2(73, 8),
	Enums.EquipSlot.WEAPON: Vector2(6, 78),
	Enums.EquipSlot.ARMOR: Vector2(73, 78),
	Enums.EquipSlot.SHIELD: Vector2(140, 78),
	Enums.EquipSlot.GLOVES: Vector2(6, 148),
	Enums.EquipSlot.PANTS: Vector2(73, 148),
	Enums.EquipSlot.BOOTS: Vector2(73, 218),
}

var _equip_slots: Dictionary = {}          # slot (int) -> ItemSlotUI
var _inv_slots: Array[ItemSlotUI] = []
var _details: Label
var _action_btn: Button
var _unequip_btn: Button
var _weight_bar: Control
var _gold_label: Label
var _selected_index: int = -1
var _selected_slot: int = Enums.EquipSlot.NONE


func _init() -> void:
	title = "INVENTÁRIO"
	placement = "right"
	window_size = Vector2(660, 560)


func _build_content() -> void:
	var root: HBoxContainer = HBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	body.add_child(root)

	# --- Esquerda: equipamento (paper doll) ---
	var left: VBoxContainer = VBoxContainer.new()
	left.add_theme_constant_override("separation", 6)
	root.add_child(left)
	left.add_child(DarkWindow.section_title("EQUIPAMENTO"))
	var doll: Control = _PaperDoll.new()
	doll.custom_minimum_size = Vector2(200, 290)
	left.add_child(doll)
	for slot: int in Enums.EQUIP_SLOTS:
		var s: ItemSlotUI = ItemSlotUI.new()
		s.equip_slot = slot
		s.custom_minimum_size = Vector2(DOLL_SLOT, DOLL_SLOT)
		s.size = s.custom_minimum_size
		var p: Vector2 = DOLL_POS[slot]
		s.position = p
		s.caption = Enums.slot_display_name(slot)
		s.pressed.connect(_on_equip_slot_pressed.bind(slot))
		doll.add_child(s)
		_equip_slots[slot] = s

	# Detalhes do item (abaixo do boneco)
	var det_panel: PanelContainer = DarkWindow.inset_panel()
	det_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	det_panel.custom_minimum_size = Vector2(200, 80)
	left.add_child(det_panel)
	var det_scroll: ScrollContainer = ScrollContainer.new()
	det_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	det_panel.add_child(det_scroll)
	_details = DarkUI.make_label("", 12, DarkUI.TEXT)
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details.custom_minimum_size = Vector2(180, 0)
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	det_scroll.add_child(_details)

	# --- Direita: grelha + peso + gold + ações ---
	var right: VBoxContainer = VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(right)
	right.add_child(DarkWindow.section_title("MOCHILA"))

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(scroll)
	var grid: GridContainer = GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	scroll.add_child(grid)
	for i: int in InventoryManager.INVENTORY_SIZE:
		var s: ItemSlotUI = ItemSlotUI.new()
		s.custom_minimum_size = Vector2(SLOT, SLOT)
		s.pressed.connect(_on_inventory_pressed.bind(i))
		grid.add_child(s)
		_inv_slots.append(s)

	# Peso / capacidade
	_weight_bar = _WeightBar.new()
	_weight_bar.custom_minimum_size = Vector2(0, 22)
	right.add_child(_weight_bar)

	# Gold + botões
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	right.add_child(row)
	var coin: Control = _CoinIcon.new()
	coin.custom_minimum_size = Vector2(26, 26)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(coin)
	_gold_label = DarkUI.make_label("0", 18, DarkUI.GOLD)
	_gold_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_gold_label)
	_action_btn = DarkUI.make_button("Usar", Vector2(110, 46))
	_action_btn.pressed.connect(_on_action_pressed)
	row.add_child(_action_btn)
	_unequip_btn = DarkUI.make_button("Desequipar", Vector2(120, 46))
	_unequip_btn.pressed.connect(_on_unequip_pressed)
	row.add_child(_unequip_btn)

	InventoryManager.inventory_changed.connect(_refresh_if_visible)
	InventoryManager.equipment_changed.connect(func(_s: int) -> void: _refresh_if_visible())
	GameManager.gold_changed.connect(func(_g: int) -> void: _refresh_if_visible())


# ---------------------------------------------------------------------------
func open() -> void:
	_selected_index = -1
	_selected_slot = Enums.EquipSlot.NONE
	open_window()
	refresh()


func _refresh_if_visible() -> void:
	if visible:
		refresh()


func refresh() -> void:
	for slot: int in Enums.EQUIP_SLOTS:
		var s: ItemSlotUI = _equip_slots[slot]
		s.item = InventoryManager.get_equipped(slot)
		s.selected = slot == _selected_slot
	for i: int in _inv_slots.size():
		var s: ItemSlotUI = _inv_slots[i]
		s.item = InventoryManager.get_item(i)
		s.selected = i == _selected_index
	_gold_label.text = _format_gold(GameManager.gold)
	_weight_bar.queue_redraw()
	_update_details()


static func _format_gold(g: int) -> String:
	var s: String = str(g)
	var out: String = ""
	var n: int = 0
	for i: int in range(s.length() - 1, -1, -1):
		out = s[i] + out
		n += 1
		if n % 3 == 0 and i > 0:
			out = "." + out
	return out


func _update_details() -> void:
	var it: ItemData = null
	if _selected_index >= 0:
		it = InventoryManager.get_item(_selected_index)
	elif _selected_slot != Enums.EquipSlot.NONE:
		it = InventoryManager.get_equipped(_selected_slot)
	if it != null:
		_details.text = it.get_tooltip()
		_details.add_theme_color_override("font_color", DarkUI.TEXT)
	else:
		_details.text = "Toque em um item para ver os detalhes.\nToque duplo: usar/equipar."
		_details.add_theme_color_override("font_color", DarkUI.TEXT_DIM)
	_action_btn.disabled = it == null or _selected_index < 0
	_action_btn.text = "Equipar" if (it != null and it.is_equipment()) else "Usar"
	_unequip_btn.disabled = _selected_slot == Enums.EquipSlot.NONE or it == null


func _on_inventory_pressed(index: int) -> void:
	if _selected_index == index and InventoryManager.get_item(index) != null:
		_on_action_pressed()
		return
	_selected_index = index
	_selected_slot = Enums.EquipSlot.NONE
	refresh()


func _on_equip_slot_pressed(slot: int) -> void:
	if _selected_slot == slot and InventoryManager.get_equipped(slot) != null:
		_on_unequip_pressed()
		return
	_selected_slot = slot
	_selected_index = -1
	refresh()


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


# ---------------------------------------------------------------------------
# Peças desenhadas
# ---------------------------------------------------------------------------
## Silhueta do personagem atrás dos slots de equipamento.
class _PaperDoll extends Control:
	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		draw_rect(r, DarkUI.INSET)
		draw_rect(r, DarkUI.BRONZE_DARK, false, 1.0)
		var c: Color = Color(0.13, 0.11, 0.1)
		var cx: float = r.size.x * 0.5
		# cabeça, tronco, braços e pernas (vultos)
		draw_circle(Vector2(cx, 44), 26.0, c)
		draw_rect(Rect2(cx - 38.0, 78, 76, 96), c)
		draw_rect(Rect2(cx - 62.0, 84, 22, 84), c)
		draw_rect(Rect2(cx + 40.0, 84, 22, 84), c)
		draw_rect(Rect2(cx - 34.0, 176, 30, 100), c)
		draw_rect(Rect2(cx + 4.0, 176, 30, 100), c)
		# linhas de ligação entre os slots
		var line: Color = Color(DarkUI.BRONZE_DARK, 0.8)
		draw_line(Vector2(cx, 62), Vector2(cx, 78), line, 2.0)
		draw_line(Vector2(60, 105), Vector2(73, 105), line, 2.0)
		draw_line(Vector2(127, 105), Vector2(140, 105), line, 2.0)
		draw_line(Vector2(cx, 132), Vector2(cx, 148), line, 2.0)
		draw_line(Vector2(cx, 202), Vector2(cx, 218), line, 2.0)


## Barra de capacidade/peso da mochila.
class _WeightBar extends Control:
	func _draw() -> void:
		var w: float = InventoryManager.get_total_weight()
		var m: float = InventoryManager.MAX_WEIGHT
		var ratio: float = w / maxf(1.0, m)
		var fill: Color = DarkUI.ENERGY if ratio < 0.7 else (DarkUI.XP if ratio < 0.9 else DarkUI.HP)
		var used: int = 0
		for it: ItemData in InventoryManager.items:
			if it != null:
				used += 1
		var label: String = "Peso %.1f / %d   •   Espaços %d / %d" % [w, int(m), used, InventoryManager.INVENTORY_SIZE]
		DarkUI.draw_bar(self, Rect2(2, 3, size.x - 16.0, size.y - 6.0), ratio, fill, label, 12)


## Moeda de ouro desenhada.
class _CoinIcon extends Control:
	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.45
		draw_circle(c, r, DarkUI.BRONZE_DARK)
		draw_circle(c, r - 2.0, DarkUI.GOLD)
		draw_circle(c, r - 5.0, DarkUI.GOLD.darkened(0.2))
		draw_arc(c, r - 5.0, PI * 1.1, PI * 1.7, 8, Color(1, 1, 0.8, 0.8), 1.5)
