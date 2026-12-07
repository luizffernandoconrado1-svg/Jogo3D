## JournalUI.gd
## Janela "DIÁRIO DE MISSÕES": missão ativa (com barra de progresso), missões concluídas
## e as próximas da cadeia (bloqueadas). Lê tudo do QuestManager.
class_name JournalUI
extends DarkWindow

var _list: VBoxContainer


func _init() -> void:
	title = "DIÁRIO DE MISSÕES"
	placement = "right"
	window_size = Vector2(560, 540)


func _build_content() -> void:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)
	QuestManager.quest_progress.connect(func(_q: Dictionary, _c: int, _r: int) -> void: _refresh_if_visible())
	QuestManager.quest_started.connect(func(_q: Dictionary) -> void: _refresh_if_visible())
	QuestManager.quest_completed.connect(func(_q: Dictionary) -> void: _refresh_if_visible())


func open() -> void:
	open_window()
	refresh()


func _refresh_if_visible() -> void:
	if visible:
		refresh()


func refresh() -> void:
	for c: Node in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	for i: int in QuestManager.QUESTS.size():
		var q: Dictionary = QuestManager.QUESTS[i]
		var state: int = 0   # 0 bloqueada, 1 ativa, 2 concluída
		if i < QuestManager.current_index:
			state = 2
		elif i == QuestManager.current_index:
			state = 1
		_list.add_child(_make_entry(q, state))


func _make_entry(q: Dictionary, state: int) -> Control:
	var panel: PanelContainer = DarkWindow.inset_panel()
	if state == 1:
		panel.add_theme_stylebox_override("panel", DarkUI.box(Color(0.09, 0.07, 0.05), DarkUI.GOLD, 2, 2, 10.0))
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	panel.add_child(vb)
	var marks: Array[String] = ["[Bloqueada]  ", "", "[Concluída]  "]
	var mark: String = marks[state]
	var colors: Array[Color] = [DarkUI.TEXT_DIM, DarkUI.GOLD, Color(0.55, 0.8, 0.5)]
	var title_color: Color = colors[state]
	vb.add_child(DarkUI.make_label(mark + String(q["title"]), 17, title_color))
	if state == 0:
		vb.add_child(DarkUI.make_label("Conclua a missão anterior para desbloquear.", 13, DarkUI.TEXT_DIM))
		return panel
	var desc: Label = DarkUI.make_label(String(q["description"]), 14, DarkUI.TEXT)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(desc)
	if state == 1:
		var bar: _ProgressBarDraw = _ProgressBarDraw.new()
		bar.custom_minimum_size = Vector2(0, 22)
		bar.current = QuestManager.current_progress
		bar.required = int(q["amount"])
		bar.label = String(q["progress_label"])
		vb.add_child(bar)
	var rewards: String = "Recompensa: %d XP • %d Gold" % [int(q["reward_xp"]), int(q["reward_gold"])]
	var items: Array = q["reward_items"]
	for entry: Variant in items:
		var parts: PackedStringArray = String(entry).split(":")
		var it: ItemData = ItemDatabase.get_item(parts[0])
		if it != null:
			rewards += " • %s x%s" % [it.display_name, parts[1] if parts.size() > 1 else "1"]
	var rl: Label = DarkUI.make_label(rewards, 12, DarkUI.TEXT_DIM)
	rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(rl)
	return panel


class _ProgressBarDraw extends Control:
	var current: int = 0
	var required: int = 1
	var label: String = ""

	func _draw() -> void:
		var ratio: float = float(current) / float(maxi(1, required))
		DarkUI.draw_bar(self, Rect2(2, 3, size.x - 16.0, size.y - 6.0), ratio, DarkUI.XP,
			"%s: %d/%d" % [label, current, required], 12)
