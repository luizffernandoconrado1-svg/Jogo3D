## ShopUI.gd
## Interface básica de loja usada por TODOS os NPCs (NPCShop):
##  - Aba "Comprar": estoque do NPC
##  - Aba "Vender":  itens do inventário do jogador
##  - Aba "Refinar": apenas no Ferreiro (+1 até +9, custo em Gold e chance de falha)
## A lógica (gold, inventário, chance) fica no NPCShop; aqui é só apresentação.
class_name ShopUI
extends PanelContainer

signal closed

var _npc: NPCShop
var _title: Label
var _greeting: Label
var _gold_label: Label
var _tabs: TabContainer
var _buy_list: VBoxContainer
var _sell_list: VBoxContainer
var _upgrade_list: VBoxContainer
var _refresh_pending: bool = false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_CENTER)
	custom_minimum_size = Vector2(820, 600)
	offset_left = -410
	offset_right = 410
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
	GameManager.gold_changed.connect(func(_g: int) -> void: _refresh_if_visible())
	InventoryManager.inventory_changed.connect(_refresh_if_visible)
	InventoryManager.equipment_changed.connect(func(_s: int) -> void: _refresh_if_visible())


func _build() -> void:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	add_child(vb)

	var header := HBoxContainer.new()
	vb.add_child(header)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 24)
	_title.add_theme_color_override("font_color", Color.GOLD)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)
	_gold_label = Label.new()
	_gold_label.add_theme_color_override("font_color", Color.GOLD)
	_gold_label.add_theme_font_size_override("font_size", 18)
	header.add_child(_gold_label)
	var close_btn := Button.new()
	close_btn.text = "  X  "
	close_btn.custom_minimum_size = Vector2(56, 48)
	close_btn.pressed.connect(close)
	header.add_child(close_btn)

	_greeting = Label.new()
	_greeting.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_greeting.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
	vb.add_child(_greeting)

	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_tabs)
	_buy_list = _make_tab("Comprar")
	_sell_list = _make_tab("Vender")
	_upgrade_list = _make_tab("Refinar")


func _make_tab(tab_name: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = tab_name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	return list


# ---------------------------------------------------------------------------
func open(npc: NPCShop) -> void:
	_npc = npc
	visible = true
	_title.text = npc.npc_name
	_greeting.text = npc.greeting
	var has_stock := not npc.get_stock().is_empty()
	var is_smith := npc.shop_type == Enums.ShopType.BLACKSMITH
	_tabs.set_tab_hidden(0, not has_stock)
	_tabs.set_tab_hidden(1, not npc.can_buy_from_player)
	_tabs.set_tab_hidden(2, not is_smith)
	_tabs.current_tab = 2 if is_smith else (0 if has_stock else 1)
	refresh()


func close() -> void:
	if not visible:
		return
	visible = false
	_npc = null
	closed.emit()


## Reconstrói as listas no fim do frame (evita apagar o botão que acabou de ser clicado
## no meio do próprio sinal `pressed`).
func _refresh_if_visible() -> void:
	if visible and _npc != null and not _refresh_pending:
		_refresh_pending = true
		refresh.call_deferred()


func refresh() -> void:
	_refresh_pending = false
	if _npc == null:
		return
	_gold_label.text = "Gold: %d   " % GameManager.gold
	_fill_buy()
	_fill_sell()
	_fill_upgrade()


func _clear(list: Container) -> void:
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()


## Linha padrão: texto à esquerda + botão de ação à direita.
func _add_row(list: VBoxContainer, text: String, color: Color, btn_text: String,
		enabled: bool, cb: Callable) -> void:
	var row := HBoxContainer.new()
	list.add_child(row)
	var lbl := Label.new()
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_color_override("font_color", color)
	row.add_child(lbl)
	var b := Button.new()
	b.text = btn_text
	b.custom_minimum_size = Vector2(170, 52)
	b.disabled = not enabled
	b.pressed.connect(cb)
	row.add_child(b)


func _fill_buy() -> void:
	_clear(_buy_list)
	for id: String in _npc.get_stock():
		var it := ItemDatabase.get_item(id)
		if it == null:
			continue
		var usable: bool = not it.is_equipment() or it.allowed_classes.is_empty() \
			or it.allowed_classes.has(GameManager.char_class)
		var color := Color.WHITE if usable else Color(0.6, 0.6, 0.6)
		var info: String = "%s  [Lv %d]  %s" % [it.display_name, it.required_level, _short_stats(it)]
		_add_row(_buy_list, info, color, "Comprar  %d G" % it.buy_price,
			GameManager.gold >= it.buy_price, _npc.buy_item.bind(id, 1))


func _fill_sell() -> void:
	_clear(_sell_list)
	var any := false
	for i in InventoryManager.INVENTORY_SIZE:
		var it := InventoryManager.get_item(i)
		if it == null:
			continue
		any = true
		var total := it.get_sell_price() * it.quantity
		_add_row(_sell_list, it.get_display_name(), Color.WHITE, "Vender  %d G" % total,
			true, _npc.sell_item.bind(i))
	if not any:
		var l := Label.new()
		l.text = "Seu inventário está vazio."
		_sell_list.add_child(l)


func _fill_upgrade() -> void:
	_clear(_upgrade_list)
	var candidates: Array[ItemData] = []
	for slot in Enums.EQUIP_SLOTS:
		var eq := InventoryManager.get_equipped(slot)
		if eq:
			candidates.append(eq)
	for it: ItemData in InventoryManager.items:
		if it != null and it.is_equipment():
			candidates.append(it)
	if candidates.is_empty():
		var l := Label.new()
		l.text = "Você não possui equipamentos para refinar."
		_upgrade_list.add_child(l)
		return
	for it: ItemData in candidates:
		var equipped: bool = InventoryManager.equipment.values().has(it)
		var tag: String = " (equipado)" if equipped else ""
		if not it.can_upgrade():
			_add_row(_upgrade_list, "%s%s — nível máximo" % [it.get_display_name(), tag], Color.GOLD,
				"MÁX", false, func() -> void: pass)
			continue
		var info: String = "%s%s  →  +%d\nChance: %d%%   Custo: %d Gold" % [it.get_display_name(), tag,
			it.upgrade_level + 1, int(it.get_upgrade_chance() * 100), it.get_upgrade_cost()]
		_add_row(_upgrade_list, info, Color.WHITE, "Refinar",
			GameManager.gold >= it.get_upgrade_cost(), _npc.upgrade_item.bind(it))


func _short_stats(it: ItemData) -> String:
	var parts: Array[String] = []
	if it.attack > 0: parts.append("Atk %d" % it.attack)
	if it.magic_attack > 0: parts.append("Mag %d" % it.magic_attack)
	if it.defense > 0: parts.append("Def %d" % it.defense)
	if it.bonus_hp > 0: parts.append("HP %d" % it.bonus_hp)
	if it.bonus_mp > 0: parts.append("MP %d" % it.bonus_mp)
	if it.heal_hp > 0: parts.append("Cura %d HP" % it.heal_hp)
	if it.heal_mp > 0: parts.append("Cura %d MP" % it.heal_mp)
	return ", ".join(parts)
