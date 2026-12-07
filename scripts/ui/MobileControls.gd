## MobileControls.gd
## Controles touch no layout dark fantasy mobile:
##   - Joystick virtual flutuante: canto inferior ESQUERDO
##   - Barra de habilidades 1–4 + barra fina de XP: base CENTRAL (sem cobrir o centro da tela)
##   - Ataque (grande), Interagir e poções HP/MP: canto inferior DIREITO
##   - Atalhos (mochila, personagem, diário, opções): linha no canto inferior direito
## Centraliza TODOS os toques e decide o "dono" de cada dedo (multitoque confiável).
## No PC, "emulate_touch_from_mouse" (project.godot) transforma o mouse em toque.
class_name MobileControls
extends Control

## O joystick NÃO usa class_name (evita conflito com classes nativas do Godot 4.7).
const VirtualJoystickScript = preload("res://scripts/ui/VirtualJoystick.gd")

signal attack_pressed
signal skill_pressed(index: int)
signal interact_pressed
signal potion_pressed(is_hp: bool)
## id: "bag" (inventário), "character", "journal", "options"
signal menu_pressed(id: String)
## Direção do joystick de movimento (comprimento 0..1). O Player se conecta a este sinal.
signal move_input_changed(direction: Vector2)

## Faixa superior (fração da altura) reservada para a HUD: não inicia o joystick.
@export var top_reserved: float = 0.3
## Fração da largura usada pelo joystick.
@export var joystick_area: float = 0.4

const SKILL_SLOT := 64.0
const SKILL_GAP := 10.0
const MENU_SIZE := 58.0
const MENU_IDS: Array[String] = ["bag", "character", "journal", "options"]
const MENU_ICONS: Array[String] = ["bag", "helmet", "book", "gear"]

var joystick: VirtualJoystickScript
var attack_button: TouchActionButton
var skill_buttons: Array[TouchActionButton] = []
var interact_button: TouchActionButton
var potion_hp_button: TouchActionButton
var potion_mp_button: TouchActionButton
var menu_buttons: Array[TouchActionButton] = []

## Com uma janela aberta: some o joystick/ataque, ficam a barra de skills e os atalhos.
var panel_mode: bool = false

## índice do dedo -> "joystick" (String) ou TouchActionButton
var _touch_owner: Dictionary = {}
var _player: Player
var _xp: int = 0
var _xp_next: int = 1
var _skill_bar_rect: Rect2 = Rect2()
var _xp_bar_rect: Rect2 = Rect2()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	resized.connect(_layout)
	GameManager.xp_changed.connect(_on_xp_changed)
	GameManager.level_up.connect(func(_lv: int) -> void: _on_xp_changed(GameManager.xp, GameManager.xp_to_next_level()))
	_on_xp_changed(GameManager.xp, GameManager.xp_to_next_level())
	_layout()


func _build() -> void:
	joystick = VirtualJoystickScript.new()
	joystick.name = "VirtualJoystick"
	add_child(joystick)
	joystick.moved.connect(func(v: Vector2) -> void: move_input_changed.emit(v))

	for i: int in 4:
		var b: TouchActionButton = _make_button(TouchActionButton.Shape.SQUARE, "", "bolt", 12)
		b.key_hint = str(i + 1)
		skill_buttons.append(b)

	attack_button = _make_button(TouchActionButton.Shape.ROUND, "", "sword", 14)
	attack_button.base_color = Color(0.22, 0.07, 0.06)
	interact_button = _make_button(TouchActionButton.Shape.ROUND, "Falar", "hand", 11)
	potion_hp_button = _make_button(TouchActionButton.Shape.ROUND, "", "potion", 11)
	potion_hp_button.icon_color = DarkUI.HP
	potion_mp_button = _make_button(TouchActionButton.Shape.ROUND, "", "potion", 11)
	potion_mp_button.icon_color = DarkUI.MP

	for i: int in MENU_IDS.size():
		var m: TouchActionButton = _make_button(TouchActionButton.Shape.SQUARE, "", MENU_ICONS[i], 11)
		menu_buttons.append(m)


func _make_button(btn_shape: TouchActionButton.Shape, text: String, icon: String, fsize: int) -> TouchActionButton:
	var b: TouchActionButton = TouchActionButton.new()
	b.shape = btn_shape
	b.label_text = text
	b.icon_kind = icon
	b.font_size = fsize
	add_child(b)
	return b


func _combat_buttons() -> Array[TouchActionButton]:
	var list: Array[TouchActionButton] = [attack_button, interact_button, potion_hp_button, potion_mp_button]
	return list


func _all_buttons() -> Array[TouchActionButton]:
	var list: Array[TouchActionButton] = []
	if not panel_mode:
		list.append_array(_combat_buttons())
	list.append_array(skill_buttons)
	list.append_array(menu_buttons)
	return list


func _layout() -> void:
	var s: Vector2 = size
	joystick.position = Vector2(0, s.y * top_reserved)
	joystick.size = Vector2(s.x * joystick_area, s.y * (1.0 - top_reserved))

	# Barra de habilidades centralizada na base.
	var total_w: float = SKILL_SLOT * 4.0 + SKILL_GAP * 3.0
	var x0: float = (s.x - total_w) * 0.5
	var y0: float = s.y - SKILL_SLOT - 40.0
	for i: int in skill_buttons.size():
		var b: TouchActionButton = skill_buttons[i]
		b.size = Vector2(SKILL_SLOT, SKILL_SLOT)
		b.position = Vector2(x0 + float(i) * (SKILL_SLOT + SKILL_GAP), y0)
	_skill_bar_rect = Rect2(x0 - 34.0, y0 - 10.0, total_w + 68.0, SKILL_SLOT + 20.0)
	_xp_bar_rect = Rect2(s.x * 0.5 - 190.0, s.y - 22.0, 380.0, 11.0)

	# Atalhos (linha inferior direita).
	for i: int in menu_buttons.size():
		var m: TouchActionButton = menu_buttons[i]
		m.size = Vector2(MENU_SIZE, MENU_SIZE)
		m.position = Vector2(s.x - 12.0 - float(menu_buttons.size() - i) * (MENU_SIZE + 8.0) + 8.0,
			s.y - MENU_SIZE - 12.0)

	# Combate (acima dos atalhos, encostado na borda direita).
	var a: Vector2 = Vector2(s.x - 100.0, s.y - 190.0)
	_place(attack_button, a, 116.0)
	_place(interact_button, a + Vector2(-118.0, 40.0), 72.0)
	_place(potion_hp_button, a + Vector2(-128.0, -52.0), 54.0)
	_place(potion_mp_button, a + Vector2(-62.0, -96.0), 54.0)
	queue_redraw()


func _place(b: Control, center: Vector2, diameter: float) -> void:
	b.size = Vector2(diameter, diameter)
	b.position = center - b.size * 0.5


# ---------------------------------------------------------------------------
# Moldura da barra de habilidades + barra fina de XP
# ---------------------------------------------------------------------------
func _draw() -> void:
	var r: Rect2 = _skill_bar_rect
	if r.size.x <= 0.0:
		return
	# Base ornamentada com "asas" laterais.
	var base: PackedVector2Array = PackedVector2Array([
		r.position + Vector2(24, 0), Vector2(r.end.x - 24.0, r.position.y),
		Vector2(r.end.x, r.end.y - 14.0), Vector2(r.end.x - 24.0, r.end.y),
		Vector2(r.position.x + 24.0, r.end.y), Vector2(r.position.x, r.end.y - 14.0)])
	draw_colored_polygon(base, Color(0.04, 0.035, 0.04, 0.85))
	var outline: PackedVector2Array = base.duplicate()
	outline.append(base[0])
	draw_polyline(outline, DarkUI.BRONZE_DARK, 3.0)
	draw_polyline(outline, Color(DarkUI.BRONZE, 0.6), 1.0)
	for side: float in [-1.0, 1.0]:
		var tip: Vector2 = Vector2(r.get_center().x + side * (r.size.x * 0.5 + 6.0), r.end.y - 18.0)
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-side * 26.0, -22.0),
			tip + Vector2(-side * 18.0, 6.0)]), DarkUI.BRONZE_DARK)
		DarkUI.draw_diamond(self, tip, 4.0, DarkUI.GOLD)

	# XP fina logo abaixo.
	var ratio: float = float(_xp) / float(maxi(1, _xp_next))
	DarkUI.draw_bar(self, _xp_bar_rect, ratio, DarkUI.XP, "%d / %d" % [_xp, _xp_next], 10)


func _on_xp_changed(xp: int, to_next: int) -> void:
	_xp = xp
	_xp_next = to_next
	queue_redraw()


# ---------------------------------------------------------------------------
# Integração com o jogador / HUD
# ---------------------------------------------------------------------------
func bind_player(p: Player) -> void:
	_player = p


func set_skill_labels(skills: Array) -> void:
	for i: int in skill_buttons.size():
		var b: TouchActionButton = skill_buttons[i]
		if i < skills.size():
			var sk: Dictionary = skills[i]
			b.set_icon(IconPainter.icon_for_skill(sk), _skill_color(sk))
		else:
			b.set_icon("", Color.WHITE)


func _skill_color(sk: Dictionary) -> Color:
	if sk.has("color"):
		var c: Color = sk["color"]
		return c
	var t: String = String(sk.get("type", ""))
	match t:
		"heal": return Color(0.4, 1.0, 0.5)
		"buff": return Color(0.5, 0.85, 1.0)
		"aoe_self", "dash_aoe": return Color(1.0, 0.55, 0.2)
	return Color(0.65, 0.6, 1.0)


func set_menu_toggled(id: String, value: bool) -> void:
	var idx: int = MENU_IDS.find(id)
	if idx != -1:
		menu_buttons[idx].toggled_on = value


func get_move_vector() -> Vector2:
	if not visible or panel_mode:
		return Vector2.ZERO
	return joystick.output


func is_attack_held() -> bool:
	return visible and not panel_mode and attack_button.is_held


## Modo janela (inventário/loja abertos): esconde joystick e botões de combate.
func set_panel_mode(value: bool) -> void:
	panel_mode = value
	joystick.visible = not value
	for b: TouchActionButton in _combat_buttons():
		b.visible = not value
	release_all()


func release_all() -> void:
	for idx: int in _touch_owner.keys():
		_release_owner(_touch_owner[idx])
	_touch_owner.clear()


func _process(_delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	for i: int in skill_buttons.size():
		if i < _player.skill_cooldowns.size():
			skill_buttons[i].cooldown_seconds = _player.skill_cooldowns[i]
			skill_buttons[i].cooldown_ratio = _player.get_skill_cooldown_ratio(i)
	var target: Node2D = _player.get_interact_target()
	interact_button.highlighted = target != null
	if target != null and target.has_method("get_interact_label"):
		var lbl: String = String(target.call("get_interact_label"))
		if lbl != interact_button.label_text:
			interact_button.label_text = lbl
			interact_button.queue_redraw()
	var hp_count: int = InventoryManager.count_item("potion_hp_s")
	var mp_count: int = InventoryManager.count_item("potion_mp_s")
	var hp_txt: String = str(hp_count) if hp_count > 0 else ""
	var mp_txt: String = str(mp_count) if mp_count > 0 else ""
	if potion_hp_button.label_text != hp_txt:
		potion_hp_button.label_text = hp_txt
		potion_hp_button.queue_redraw()
	if potion_mp_button.label_text != mp_txt:
		potion_mp_button.label_text = mp_txt
		potion_mp_button.queue_redraw()


# ---------------------------------------------------------------------------
# Multitoque
# ---------------------------------------------------------------------------
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if touch != null:
		if touch.pressed:
			_on_touch_start(touch.index, touch.position)
		else:
			_on_touch_end(touch.index)
		return
	var drag: InputEventScreenDrag = event as InputEventScreenDrag
	if drag != null:
		_on_touch_drag(drag.index, drag.position)


func _on_touch_start(index: int, pos: Vector2) -> void:
	for b: TouchActionButton in _all_buttons():
		if b.hit_test(pos):
			_touch_owner[index] = b
			b.press()
			_emit_for_button(b)
			get_viewport().set_input_as_handled()
			return
	if panel_mode:
		return
	var near_joy: bool = pos.distance_to(joystick.home_global()) <= joystick.radius * joystick.home_grab_factor
	if pos.y < size.y * top_reserved and not near_joy:
		return
	if (pos.x < size.x * joystick_area or near_joy) and not joystick.active:
		joystick.start(pos)
		_touch_owner[index] = "joystick"
		get_viewport().set_input_as_handled()


func _on_touch_drag(index: int, pos: Vector2) -> void:
	if not _touch_owner.has(index):
		return
	var owner_obj: Variant = _touch_owner[index]
	if owner_obj is String:
		joystick.drag(pos)


func _on_touch_end(index: int) -> void:
	if _touch_owner.has(index):
		_release_owner(_touch_owner[index])
		_touch_owner.erase(index)


func _release_owner(owner_obj: Variant) -> void:
	if owner_obj is TouchActionButton:
		var b: TouchActionButton = owner_obj as TouchActionButton
		b.release()
	elif owner_obj is String:
		joystick.release()


func _emit_for_button(b: TouchActionButton) -> void:
	if b == attack_button:
		attack_pressed.emit()
	elif b == interact_button:
		interact_pressed.emit()
	elif b == potion_hp_button:
		potion_pressed.emit(true)
	elif b == potion_mp_button:
		potion_pressed.emit(false)
	else:
		var skill_idx: int = skill_buttons.find(b)
		if skill_idx != -1:
			skill_pressed.emit(skill_idx)
			return
		var menu_idx: int = menu_buttons.find(b)
		if menu_idx != -1:
			menu_pressed.emit(MENU_IDS[menu_idx])
