extends Control
## Main menu. Attach to a Control root in res://ui/main_menu.tscn.

const GAME_SCENE := "res://scenes/main.tscn"

enum Page { TITLE, NEW, LOAD }

var _page: Page = Page.TITLE
var _confirm := "" # action waiting for a second click, e.g. "del2"
var _box: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gui_input.connect(_on_background_input)

	var bg := ColorRect.new() # the window is transparent, so paint a background
	bg.color = Color("1a1c2c")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_box = VBoxContainer.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_theme_constant_override("separation", 4)
	center.add_child(_box)

	_show_page(Page.TITLE)


func _show_page(page: Page) -> void:
	_page = page
	_confirm = ""
	_rebuild()


func _rebuild() -> void:
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()

	match _page:
		Page.TITLE:
			_build_title()
		Page.NEW:
			_build_slots("NEW GAME")
		Page.LOAD:
			_build_slots("LOAD GAME")


func _build_title() -> void:
	_add_label("BIT BY BIT", 24)
	_add_spacer(16)

	if SaveManager.has_any_save():
		var latest: int = SaveManager.latest_slot()
		if latest > 0:
			_add_button("CONTINUE", _load.bind(latest))
		_add_button("NEW GAME", _show_page.bind(Page.NEW))
		_add_button("LOAD GAME", _show_page.bind(Page.LOAD))
		_add_button("QUIT", get_tree().quit)
	else:
		var prompt := _add_label("CLICK TO START", 8)
		var tween := prompt.create_tween().set_loops()
		tween.tween_property(prompt, "modulate:a", 0.3, 0.7)
		tween.tween_property(prompt, "modulate:a", 1.0, 0.7)
		_add_spacer(24)
		_add_button("QUIT", get_tree().quit) # borderless window has no close button


func _build_slots(title: String) -> void:
	_add_label(title, 16)
	_add_spacer(4)

	for slot in range(1, SaveManager.SLOT_COUNT + 1):
		var info: Dictionary = SaveManager.slot_info(slot)
		var exists := not info.is_empty()
		var damaged: bool = info.get("damaged", false)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 2)
		_box.add_child(row)

		var text := "%d: EMPTY" % slot
		if damaged:
			text = "%d: DAMAGED" % slot
		elif exists:
			text = "%d: STAGE %d-%d  %dG" % [slot, int(info.get("chapter", 1)),
					int(info.get("stage", 1)), int(info.get("currency", 0))]
		if _confirm == "over%d" % slot:
			text = "OVERWRITE SLOT %d?" % slot

		var pick := _make_button(text, _on_slot_pressed.bind(slot, exists))
		pick.custom_minimum_size = Vector2(176, 24)
		pick.disabled = _page == Page.LOAD and (not exists or damaged)
		row.add_child(pick)

		var del := _make_button("SURE?" if _confirm == "del%d" % slot else "DEL",
				_on_delete_pressed.bind(slot))
		del.custom_minimum_size = Vector2(44, 24)
		del.disabled = not exists
		row.add_child(del)

	_add_spacer(4)
	_add_button("BACK", _show_page.bind(Page.TITLE))


func _on_slot_pressed(slot: int, exists: bool) -> void:
	if _page == Page.LOAD:
		_load(slot)
		return
	if exists and _confirm != "over%d" % slot:
		_confirm = "over%d" % slot
		_rebuild()
		return
	_start_new(slot)


func _on_delete_pressed(slot: int) -> void:
	if _confirm != "del%d" % slot:
		_confirm = "del%d" % slot
		_rebuild()
		return
	SaveManager.delete_save(slot)
	if SaveManager.has_any_save():
		_show_page(_page)
	else:
		_show_page(Page.TITLE)


func _on_background_input(event: InputEvent) -> void:
	if _page != Page.TITLE or SaveManager.has_any_save():
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_start_new(1)


func _start_new(slot: int) -> void:
	SaveManager.new_game(slot)
	get_tree().change_scene_to_file(GAME_SCENE)


func _load(slot: int) -> void:
	if SaveManager.load_slot(slot):
		get_tree().change_scene_to_file(GAME_SCENE)


func _add_label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	_box.add_child(label)
	return label


func _add_spacer(height: int) -> void:
	var spacer := Control.new()
	spacer.custom_minimum_size.y = height
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(spacer)


func _make_button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	return button


func _add_button(text: String, action: Callable) -> void:
	var button := _make_button(text, action)
	button.custom_minimum_size = Vector2(128, 20)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.add_child(button)
