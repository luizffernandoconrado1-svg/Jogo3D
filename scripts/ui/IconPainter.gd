## IconPainter.gd
## Ícones desenhados por código (sem assets) para slots, itens, habilidades e botões.
## Se um ItemData tiver `icon` (Texture2D), a UI usa a textura no lugar do desenho.
## Uso: IconPainter.draw_icon(self, "sword", Rect2(...), cor)
class_name IconPainter
extends RefCounted

const SLOT_ICONS := {
	Enums.EquipSlot.WEAPON: "sword",
	Enums.EquipSlot.ARMOR: "armor",
	Enums.EquipSlot.HELMET: "helmet",
	Enums.EquipSlot.PANTS: "pants",
	Enums.EquipSlot.GLOVES: "gloves",
	Enums.EquipSlot.BOOTS: "boots",
	Enums.EquipSlot.SHIELD: "shield",
}
const WEAPON_ICONS := {
	Enums.WeaponType.SWORD: "sword",
	Enums.WeaponType.STAFF: "staff",
	Enums.WeaponType.BOW: "bow",
	Enums.WeaponType.FAN: "fan",
}
const SKILL_TYPE_ICONS := {
	"aoe_self": "whirl",
	"dash_aoe": "dash",
	"projectile": "bolt",
	"multi_projectile": "arrows",
	"aoe_target": "burst",
	"heal": "heal",
	"buff": "buff",
}


static func icon_for_slot(slot: int) -> String:
	return String(SLOT_ICONS.get(slot, "bag"))


static func icon_for_item(item: ItemData) -> String:
	if item == null:
		return ""
	if item.is_consumable():
		return "potion"
	if item.equip_slot == Enums.EquipSlot.WEAPON:
		return String(WEAPON_ICONS.get(item.weapon_type, "sword"))
	return icon_for_slot(item.equip_slot)


static func icon_for_skill(sk: Dictionary) -> String:
	var t: String = String(sk.get("type", ""))
	return String(SKILL_TYPE_ICONS.get(t, "bolt"))


## Desenha o ícone `kind` dentro de `r`. `c` = cor principal.
static func draw_icon(ci: CanvasItem, kind: String, r: Rect2, c: Color) -> void:
	var s: float = minf(r.size.x, r.size.y)
	var o: Vector2 = r.get_center()
	var u: float = s / 32.0 # unidade: ícones pensados num quadro de 32x32
	var dark: Color = c.darkened(0.45)
	var light: Color = c.lightened(0.3)
	match kind:
		"sword":
			ci.draw_line(o + Vector2(-9, 9) * u, o + Vector2(10, -10) * u, light, 3.0 * u)
			ci.draw_line(o + Vector2(-9, 9) * u, o + Vector2(10, -10) * u, c, 1.5 * u)
			ci.draw_line(o + Vector2(-10, 2) * u, o + Vector2(-2, 10) * u, Color(0.6, 0.45, 0.2), 2.5 * u)
			ci.draw_line(o + Vector2(-9, 9) * u, o + Vector2(-13, 13) * u, Color(0.4, 0.28, 0.15), 3.0 * u)
		"staff":
			ci.draw_line(o + Vector2(-10, 12) * u, o + Vector2(7, -7) * u, Color(0.5, 0.33, 0.16), 2.5 * u)
			ci.draw_circle(o + Vector2(8, -8) * u, 4.5 * u, c)
			ci.draw_circle(o + Vector2(7, -9) * u, 1.8 * u, Color.WHITE)
		"bow":
			ci.draw_arc(o + Vector2(-5, 0) * u, 13.0 * u, -PI * 0.42, PI * 0.42, 16, Color(0.55, 0.38, 0.18), 2.5 * u)
			ci.draw_line(o + Vector2(-2, -12) * u, o + Vector2(-2, 12) * u, Color(0.9, 0.9, 0.85), 1.0)
			ci.draw_line(o + Vector2(-8, 0) * u, o + Vector2(12, 0) * u, c, 1.5 * u)
		"fan":
			var fan: PackedVector2Array = PackedVector2Array([o + Vector2(0, 10) * u,
				o + Vector2(-12, -6) * u, o + Vector2(-5, -11) * u, o + Vector2(5, -11) * u, o + Vector2(12, -6) * u])
			ci.draw_colored_polygon(fan, c)
			for k: int in 5:
				var a: float = lerpf(-2.4, -0.75, float(k) / 4.0)
				ci.draw_line(o + Vector2(0, 10) * u, o + Vector2(0, 10) * u + Vector2.from_angle(a) * 19.0 * u, dark, 1.0)
		"armor":
			var chest: PackedVector2Array = PackedVector2Array([o + Vector2(-11, -10) * u, o + Vector2(-5, -12) * u,
				o + Vector2(0, -8) * u, o + Vector2(5, -12) * u, o + Vector2(11, -10) * u, o + Vector2(9, 11) * u,
				o + Vector2(-9, 11) * u])
			ci.draw_colored_polygon(chest, c)
			ci.draw_line(o + Vector2(0, -8) * u, o + Vector2(0, 11) * u, dark, 1.5 * u)
			ci.draw_line(o + Vector2(-9, 4) * u, o + Vector2(9, 4) * u, dark, 1.5 * u)
		"helmet":
			ci.draw_circle(o + Vector2(0, 0) * u, 10.0 * u, c)
			ci.draw_rect(Rect2(o + Vector2(-10, 0) * u, Vector2(20, 10) * u), c)
			ci.draw_rect(Rect2(o + Vector2(-6, 1) * u, Vector2(12, 3) * u), Color(0.03, 0.03, 0.03))
			ci.draw_rect(Rect2(o + Vector2(-1.5, 1) * u, Vector2(3, 9) * u), Color(0.03, 0.03, 0.03))
		"pants":
			var legs: PackedVector2Array = PackedVector2Array([o + Vector2(-9, -11) * u, o + Vector2(9, -11) * u,
				o + Vector2(10, 12) * u, o + Vector2(3, 12) * u, o + Vector2(0, -2) * u, o + Vector2(-3, 12) * u,
				o + Vector2(-10, 12) * u])
			ci.draw_colored_polygon(legs, c)
			ci.draw_line(o + Vector2(-9, -8) * u, o + Vector2(9, -8) * u, dark, 2.0 * u)
		"gloves":
			ci.draw_rect(Rect2(o + Vector2(-8, -6) * u, Vector2(13, 15) * u), c)
			for k: int in 4:
				ci.draw_rect(Rect2(o + Vector2(-8 + k * 3.4, -12) * u, Vector2(2.6, 7) * u), c)
			ci.draw_rect(Rect2(o + Vector2(5, -2) * u, Vector2(5, 4) * u), c)
			ci.draw_rect(Rect2(o + Vector2(-8, 6) * u, Vector2(13, 3) * u), dark)
		"boots":
			var boot: PackedVector2Array = PackedVector2Array([o + Vector2(-7, -12) * u, o + Vector2(3, -12) * u,
				o + Vector2(3, 4) * u, o + Vector2(12, 6) * u, o + Vector2(12, 11) * u, o + Vector2(-7, 11) * u])
			ci.draw_colored_polygon(boot, c)
			ci.draw_line(o + Vector2(-7, 8) * u, o + Vector2(12, 8) * u, dark, 1.5 * u)
		"shield":
			var sh: PackedVector2Array = PackedVector2Array([o + Vector2(-11, -12) * u, o + Vector2(11, -12) * u,
				o + Vector2(10, 2) * u, o + Vector2(0, 13) * u, o + Vector2(-10, 2) * u])
			ci.draw_colored_polygon(sh, c)
			ci.draw_polyline(PackedVector2Array([sh[0], sh[1], sh[2], sh[3], sh[4], sh[0]]), light, 1.5 * u)
			ci.draw_circle(o + Vector2(0, -2) * u, 3.0 * u, DarkUI.GOLD)
		"potion":
			ci.draw_rect(Rect2(o + Vector2(-2.5, -13) * u, Vector2(5, 6) * u), Color(0.7, 0.6, 0.5))
			ci.draw_circle(o + Vector2(0, 3) * u, 9.0 * u, c)
			ci.draw_circle(o + Vector2(-3, 0) * u, 2.5 * u, Color(1, 1, 1, 0.6))
		"bag":
			ci.draw_circle(o + Vector2(0, 3) * u, 11.0 * u, Color(0.55, 0.36, 0.2))
			ci.draw_rect(Rect2(o + Vector2(-6, -12) * u, Vector2(12, 7) * u), Color(0.45, 0.29, 0.16))
			ci.draw_arc(o + Vector2(0, -12) * u, 5.0 * u, PI, TAU, 10, Color(0.35, 0.22, 0.12), 2.0 * u)
			ci.draw_rect(Rect2(o + Vector2(-7, 1) * u, Vector2(14, 6) * u), Color(0.38, 0.24, 0.12))
			ci.draw_circle(o + Vector2(0, 4) * u, 1.8 * u, DarkUI.GOLD)
		"book":
			ci.draw_rect(Rect2(o + Vector2(-12, -10) * u, Vector2(24, 20) * u), Color(0.6, 0.12, 0.1))
			ci.draw_rect(Rect2(o + Vector2(-10, -8) * u, Vector2(9, 16) * u), Color(0.92, 0.85, 0.7))
			ci.draw_rect(Rect2(o + Vector2(1, -8) * u, Vector2(9, 16) * u), Color(0.92, 0.85, 0.7))
			ci.draw_line(o + Vector2(0, -10) * u, o + Vector2(0, 10) * u, Color(0.3, 0.05, 0.05), 2.0 * u)
		"gear":
			for k: int in 8:
				var a: float = TAU * float(k) / 8.0
				ci.draw_line(o, o + Vector2.from_angle(a) * 13.0 * u, Color(0.7, 0.7, 0.72), 5.0 * u)
			ci.draw_circle(o, 9.0 * u, Color(0.7, 0.7, 0.72))
			ci.draw_circle(o, 4.0 * u, Color(0.1, 0.1, 0.1))
		"hand":
			ci.draw_rect(Rect2(o + Vector2(-7, -2) * u, Vector2(14, 12) * u), Color(0.93, 0.76, 0.62))
			for k: int in 4:
				ci.draw_rect(Rect2(o + Vector2(-7 + k * 3.6, -11) * u, Vector2(3, 10) * u), Color(0.93, 0.76, 0.62))
			ci.draw_rect(Rect2(o + Vector2(7, 0) * u, Vector2(5, 3) * u), Color(0.93, 0.76, 0.62))
		"whirl":
			for k: int in 3:
				ci.draw_arc(o, (4.0 + k * 4.0) * u, k * 1.2, k * 1.2 + PI * 1.3, 14, c, 2.0 * u)
		"dash":
			for k: int in 3:
				ci.draw_line(o + Vector2(-12, -6 + k * 6) * u, o + Vector2(4, -6 + k * 6) * u, Color(c, 0.4 + k * 0.2), 2.0 * u)
			ci.draw_colored_polygon(PackedVector2Array([o + Vector2(4, -10) * u, o + Vector2(13, 0) * u, o + Vector2(4, 10) * u]), c)
		"bolt":
			ci.draw_circle(o + Vector2(3, -3) * u, 7.0 * u, c)
			ci.draw_circle(o + Vector2(3, -3) * u, 3.5 * u, Color.WHITE)
			ci.draw_line(o + Vector2(-12, 10) * u, o + Vector2(-2, 1) * u, Color(c, 0.6), 3.0 * u)
		"arrows":
			for k: int in 3:
				var off: Vector2 = Vector2(0, -7 + k * 7) * u
				ci.draw_line(o + Vector2(-12, 0) * u + off, o + Vector2(10, 0) * u + off, light, 1.5 * u)
				ci.draw_colored_polygon(PackedVector2Array([o + Vector2(13, 0) * u + off,
					o + Vector2(8, -3) * u + off, o + Vector2(8, 3) * u + off]), c)
		"burst":
			for k: int in 10:
				var a: float = TAU * float(k) / 10.0
				ci.draw_line(o + Vector2.from_angle(a) * 4.0 * u, o + Vector2.from_angle(a) * 13.0 * u, c, 2.0 * u)
			ci.draw_circle(o, 4.0 * u, Color.WHITE)
		"heal":
			ci.draw_rect(Rect2(o + Vector2(-3, -11) * u, Vector2(6, 22) * u), c)
			ci.draw_rect(Rect2(o + Vector2(-11, -3) * u, Vector2(22, 6) * u), c)
		"buff":
			ci.draw_colored_polygon(PackedVector2Array([o + Vector2(0, -13) * u, o + Vector2(10, -2) * u,
				o + Vector2(4, -2) * u, o + Vector2(4, 11) * u, o + Vector2(-4, 11) * u, o + Vector2(-4, -2) * u,
				o + Vector2(-10, -2) * u]), c)
		_:
			ci.draw_circle(o, 6.0 * u, c)
