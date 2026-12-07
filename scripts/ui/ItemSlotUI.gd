## ItemSlotUI.gd
## Um quadrado de item (grelha do inventário, slots de equipamento, loja).
##  - Fundo escuro embutido com borda na cor da RARIDADE do item.
##  - Ícone: textura do item (ItemData.icon) ou desenho do IconPainter.
##  - Slot de equipamento vazio mostra a SILHUETA do slot (elmo, arma, bota...).
##  - Mostra refinamento (+N), quantidade (xN) e destaque quando selecionado.
class_name ItemSlotUI
extends Button

var item: ItemData = null:
	set(v):
		item = v
		tooltip_text = item.get_tooltip() if item != null else ""
		queue_redraw()
## Slot de equipamento (Enums.EquipSlot) — usado para a silhueta quando vazio.
var equip_slot: int = Enums.EquipSlot.NONE
var selected: bool = false:
	set(v):
		if v != selected:
			selected = v
			queue_redraw()
## Texto pequeno opcional abaixo do slot (nome do slot de equipamento).
var caption: String = ""


func _ready() -> void:
	flat = true
	text = ""
	focus_mode = Control.FOCUS_NONE
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(60, 60)
	var empty: StyleBoxEmpty = StyleBoxEmpty.new()
	for st: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(st, empty)


func _draw() -> void:
	var r: Rect2 = Rect2(Vector2.ZERO, size)
	var border: Color = DarkUI.BRONZE_DARK
	if item != null:
		border = DarkUI.rarity_color(item.rarity)
	draw_rect(r, Color(0, 0, 0, 0.6))
	draw_rect(r.grow(-2.0), DarkUI.INSET)
	# Brilho interno suave (raridade)
	if item != null and item.rarity > 0:
		draw_rect(r.grow(-4.0), Color(border, 0.12))
	draw_rect(r.grow(-1.0), border.darkened(0.3), false, 2.0)
	if is_hovered() or is_pressed():
		draw_rect(r.grow(-3.0), Color(DarkUI.BRONZE, 0.7), false, 1.0)
	if selected:
		draw_rect(r.grow(-1.0), DarkUI.GOLD, false, 3.0)

	var icon_rect: Rect2 = r.grow(-r.size.x * 0.16)
	if item != null:
		if item.icon != null:
			draw_texture_rect(item.icon, icon_rect, false)
		else:
			IconPainter.draw_icon(self, IconPainter.icon_for_item(item), icon_rect, item.placeholder_color.lightened(0.15))
		if item.upgrade_level > 0:
			_draw_corner_text("+%d" % item.upgrade_level, Vector2(5, 14), DarkUI.GOLD)
		if item.stackable and item.quantity > 1:
			var q: String = str(item.quantity)
			var w: float = ThemeDB.fallback_font.get_string_size(q, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			_draw_corner_text(q, Vector2(r.size.x - w - 5.0, r.size.y - 5.0), Color.WHITE)
	elif equip_slot != Enums.EquipSlot.NONE:
		# Silhueta do slot vazio
		IconPainter.draw_icon(self, IconPainter.icon_for_slot(equip_slot), icon_rect, Color(0.3, 0.27, 0.24, 0.8))

	if caption != "":
		DarkUI.draw_text_centered(self, Vector2(r.size.x * 0.5, r.size.y + 9.0), caption, 11, DarkUI.TEXT_DIM)


func _draw_corner_text(t: String, pos: Vector2, color: Color) -> void:
	var font: Font = ThemeDB.fallback_font
	draw_string_outline(font, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color.BLACK)
	draw_string(font, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, color)
