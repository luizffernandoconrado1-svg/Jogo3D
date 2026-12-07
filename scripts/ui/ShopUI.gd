## ShopUI.gd
## Janela de loja usada por TODOS os NPCs (NPCShop), no estilo dark fantasy:
##  - Aba "Comprar": estoque do NPC
##  - Aba "Vender":  itens do inventário do jogador
##  - Aba "Refinar": apenas no Ferreiro (+1 até +9, custo em Gold e chance de falha)
## A lógica (gold, inventário, chance) fica no NPCShop; aqui é só apresentação.
class_name ShopUI
extends DarkWindow

var _npc: NPCShop
var _greeting: Label
var _gold_label: Label
var _tabs: TabContainer
var _buy_list: VBoxContainer
var _sell_list: VBoxContainer
var _upgrade_list: VBoxContainer
var _refresh_pending: bool = false


func _init() -> void:
	title = "LOJA"
	placement = "center"
	window_size = Vector2(760, 540)


func _build_content() -> void:
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	body.add_child(vb)

	var header: HBoxContainer = HBoxContainer.new()
	vb.add_child(header)
	_greeting = DarkUI.make_label("", 14, DarkUI.TEXT_DIM)
	_greeting.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_greeting.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_greeting)
	_gold_label = DarkUI.make_label("", 18, DarkUI.GOLD)
	header.add_child(_gold_label)

	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_tabs)
	_buy_list = _make_tab("Comprar")
	_sell_list = _make_tab("Vender")
	_upgrade_list = _make_tab("Refinar")

	GameManager.gold_changed.connect(func(_g: int) -> void: _refresh_if_visible())
	InventoryManager.inventory_changed.connect(_refresh_if_visible)
	InventoryManager.equipment_changed.connect(func(_s: int) -> void: _refresh_if_visible())


func _make_tab(tab_name: String) -> VBoxContainer:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = tab_name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs.add_child(scroll)
	var list: VBoxContainer = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	return list


# ---------------------------------------------------------------------------
func open(npc: NPCShop) -> void:
	_npc = npc
	title = npc.npc_name.to_upper()
	_greeting.text = npc.greeting
	var has_stock: bool = not npc.get_stock().is_empty()
	var is_smith: bool = npc.shop_type == Enums.ShopType.BLACKSMITH
	_tabs.set_tab_hidden(0, not has_stock)
	_tabs.set_tab_hidden(1, not npc.can_buy_from_player)
	_tabs.set_tab_hidden(2, not is_smith)
	_tabs.current_tab = 2 if is_smith else (0 if has_stock else 1)
	open_window()
	refresh()


func close() -> void:
	if not visible:
		return
	_npc = null
	super.close()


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
	_gold_label.text = "%s Gold" % InventoryUI._format_gold(GameManager.gold)
	_fill_buy()
	_fill_sell()
	_fill_upgrade()


func _clear(list: Container) -> void:
	for c: Node in list.get_children():
		list.remove_child(c)
		c.queue_free()


## Linha padrão: ícone do item + texto + botão de ação à direita, sobre um painel embutido.
func _add_row(list: VBoxContainer, item: ItemData, text: String, color: Color, btn_text: String,
		enabled: bool, cb: Callable) -> void:
	var panel: PanelContainer = DarkWindow.inset_panel()
	list.add_child(panel)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	if item != null:
		var slot: ItemSlotUI = ItemSlotUI.new()
		slot.custom_minimum_size = Vector2(52, 52)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.item = item
		row.add_child(slot)
	var lbl: Label = DarkUI.make_label(text, 14, color)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(lbl)
	var b: Button = DarkUI.make_button(btn_text, Vector2(160, 50))
	b.disabled = not enabled
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(cb)
	row.add_child(b)


func _add_empty(list: VBoxContainer, text: String) -> void:
	list.add_child(DarkUI.make_label(text, 14, DarkUI.TEXT_DIM))


func _fill_buy() -> void:
	_clear(_buy_list)
	for id: String in _npc.get_stock():
		var it: ItemData = ItemDatabase.get_item(id)
		if it == null:
			continue
		var usable: bool = not it.is_equipment() or it.allowed_classes.is_empty() \
			or it.allowed_classes.has(GameManager.char_class)
		var color: Color = DarkUI.TEXT if usable else Color(0.45, 0.42, 0.4)
		var info: String = "%s   [Lv %d]\n%s" % [it.display_name, it.required_level, _short_stats(it)]
		_add_row(_buy_list, it, info, color, "Comprar  %d G" % it.buy_price,
			GameManager.gold >= it.buy_price, _npc.buy_item.bind(id, 1))


func _fill_sell() -> void:
	_clear(_sell_list)
	var any: bool = false
	for i: int in InventoryManager.INVENTORY_SIZE:
		var it: ItemData = InventoryManager.get_item(i)
		if it == null:
			continue
		any = true
		var total: int = it.get_sell_price() * it.quantity
		_add_row(_sell_list, it, it.get_display_name(), DarkUI.TEXT, "Vender  %d G" % total,
			true, _npc.sell_item.bind(i))
	if not any:
		_add_empty(_sell_list, "Sua mochila está vazia.")


func _fill_upgrade() -> void:
	_clear(_upgrade_list)
	var candidates: Array[ItemData] = []
	for slot: int in Enums.EQUIP_SLOTS:
		var eq: ItemData = InventoryManager.get_equipped(slot)
		if eq != null:
			candidates.append(eq)
	for it: ItemData in InventoryManager.items:
		if it != null and it.is_equipment():
			candidates.append(it)
	if candidates.is_empty():
		_add_empty(_upgrade_list, "Você não possui equipamentos para refinar.")
		return
	for it: ItemData in candidates:
		var equipped: bool = InventoryManager.equipment.values().has(it)
		var tag: String = "  (equipado)" if equipped else ""
		if not it.can_upgrade():
			_add_row(_upgrade_list, it, "%s%s\nNível máximo" % [it.get_display_name(), tag], DarkUI.GOLD,
				"MÁX", false, func() -> void: pass)
			continue
		var chance: int = int(it.get_upgrade_chance() * 100.0)
		var info: String = "%s%s  →  +%d\nChance: %d%%   Custo: %d Gold" % [it.get_display_name(), tag,
			it.upgrade_level + 1, chance, it.get_upgrade_cost()]
		var color: Color = DarkUI.TEXT if chance >= 50 else Color(1.0, 0.6, 0.4)
		_add_row(_upgrade_list, it, info, color, "Refinar",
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
