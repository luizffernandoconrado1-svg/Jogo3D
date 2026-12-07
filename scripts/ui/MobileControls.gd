## MobileControls.gd
## Camada de controles touch. Centraliza TODOS os toques e decide o "dono" de cada dedo:
##   - dedo começou num botão         -> botão (ataque, skills, interagir, poções)
##   - dedo começou no lado esquerdo  -> joystick virtual (movimento)
##   - dedo começou no lado direito   -> câmera orbital (arrastar)
## Assim o multitoque funciona: andar + atacar + girar câmera simultaneamente.
## No PC, "emulate_touch_from_mouse" (project.godot) transforma o mouse em toque.
class_name MobileControls
extends Control

signal attack_pressed
signal skill_pressed(index: int)
signal interact_pressed
signal potion_pressed(is_hp: bool)
signal camera_drag(relative: Vector2)

## Faixa superior (fração da altura) reservada para o HUD: não inicia joystick/câmera.
@export var top_reserved: float = 0.28
## Fração da largura usada pelo joystick.
@export var joystick_area: float = 0.45

var joystick: VirtualJoystick
var attack_button: TouchActionButton
var skill_buttons: Array[TouchActionButton] = []
var interact_button: TouchActionButton
var potion_hp_button: TouchActionButton
var potion_mp_button: TouchActionButton

var _touch_owner: Dictionary = {} # índice do dedo -> "joystick" | "camera" | TouchActionButton
var _player: Player


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	resized.connect(_layout)
	_layout()


func _build() -> void:
	joystick = VirtualJoystick.new()
	joystick.name = "VirtualJoystick"
	add_child(joystick)

	attack_button = _make_button("ATQ", Color(0.85, 0.2, 0.2), 28)
	var skill_colors := [Color(0.9, 0.5, 0.1), Color(0.2, 0.5, 0.9), Color(0.5, 0.3, 0.8), Color(0.15, 0.65, 0.4)]
	for i in 4:
		skill_buttons.append(_make_button(str(i + 1), skill_colors[i], 18))
	interact_button = _make_button("Falar", Color(0.25, 0.6, 0.25), 18)
	potion_hp_button = _make_button("HP", Color(0.75, 0.1, 0.15), 18)
	potion_mp_button = _make_button("MP", Color(0.15, 0.25, 0.8), 18)


func _make_button(text: String, color: Color, fsize: int) -> TouchActionButton:
	var b := TouchActionButton.new()
	b.label_text = text
	b.base_color = color
	b.font_size = fsize
	add_child(b)
	return b


func _all_buttons() -> Array[TouchActionButton]:
	var list: Array[TouchActionButton] = [attack_button, interact_button, potion_hp_button, potion_mp_button]
	list.append_array(skill_buttons)
	return list


## Posiciona os botões em arco no canto inferior direito.
func _layout() -> void:
	var s := size
	joystick.position = Vector2(0, s.y * top_reserved)
	joystick.size = Vector2(s.x * joystick_area, s.y * (1.0 - top_reserved))

	var c := Vector2(s.x - 130.0, s.y - 130.0) # centro do botão de ataque
	_place(attack_button, c, 170.0)
	var angles := [185.0, 222.0, 259.0, 296.0]
	for i in skill_buttons.size():
		var a := deg_to_rad(angles[i])
		_place(skill_buttons[i], c + Vector2(cos(a), sin(a)) * 185.0, 96.0)
	_place(interact_button, c + Vector2(-330.0, 25.0), 96.0)
	_place(potion_hp_button, Vector2(s.x - 60.0, s.y * 0.30), 76.0)
	_place(potion_mp_button, Vector2(s.x - 60.0, s.y * 0.30 + 88.0), 76.0)


func _place(b: Control, center: Vector2, diameter: float) -> void:
	b.size = Vector2(diameter, diameter)
	b.position = center - b.size * 0.5


# ---------------------------------------------------------------------------
# Integração com o jogador
# ---------------------------------------------------------------------------
func bind_player(p: Player) -> void:
	_player = p


func set_skill_labels(skills: Array) -> void:
	for i in skill_buttons.size():
		if i < skills.size():
			skill_buttons[i].label_text = skills[i].short
			skill_buttons[i].queue_redraw()


func get_move_vector() -> Vector2:
	return joystick.output if visible else Vector2.ZERO


func is_attack_held() -> bool:
	return visible and attack_button.is_held


## Esconde/mostra (ex.: ao abrir loja/inventário) e solta todos os dedos.
func set_active(value: bool) -> void:
	visible = value
	release_all()


func release_all() -> void:
	for idx in _touch_owner.keys():
		_release_owner(_touch_owner[idx])
	_touch_owner.clear()


func _process(_delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	for i in skill_buttons.size():
		if i < _player.skill_cooldowns.size():
			skill_buttons[i].cooldown_seconds = _player.skill_cooldowns[i]
			skill_buttons[i].cooldown_ratio = _player.get_skill_cooldown_ratio(i)
	var target := _player.get_interact_target()
	interact_button.highlighted = target != null
	if target != null and target.has_method("get_interact_label"):
		var lbl: String = target.call("get_interact_label")
		if lbl != interact_button.label_text:
			interact_button.label_text = lbl
			interact_button.queue_redraw()


# ---------------------------------------------------------------------------
# Multitoque
# ---------------------------------------------------------------------------
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			_on_touch_start(t.index, t.position)
		else:
			_on_touch_end(t.index)
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		_on_touch_drag(d.index, d.position, d.relative)


func _on_touch_start(index: int, pos: Vector2) -> void:
	for b in _all_buttons():
		if b.hit_test(pos):
			_touch_owner[index] = b
			b.press()
			_emit_for_button(b)
			get_viewport().set_input_as_handled()
			return
	if pos.y < size.y * top_reserved:
		return # área do HUD
	if pos.x < size.x * joystick_area:
		if not joystick.active:
			joystick.start(pos)
			_touch_owner[index] = "joystick"
	else:
		_touch_owner[index] = "camera"


func _on_touch_drag(index: int, pos: Vector2, relative: Vector2) -> void:
	if not _touch_owner.has(index):
		return
	var owner_obj: Variant = _touch_owner[index]
	if owner_obj is String and owner_obj == "joystick":
		joystick.drag(pos)
	elif owner_obj is String and owner_obj == "camera":
		camera_drag.emit(relative)


func _on_touch_end(index: int) -> void:
	if _touch_owner.has(index):
		_release_owner(_touch_owner[index])
		_touch_owner.erase(index)


func _release_owner(owner_obj: Variant) -> void:
	if owner_obj is TouchActionButton:
		(owner_obj as TouchActionButton).release()
	elif owner_obj is String and owner_obj == "joystick":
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
		var idx := skill_buttons.find(b)
		if idx != -1:
			skill_pressed.emit(idx)
