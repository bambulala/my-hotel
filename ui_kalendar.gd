extends Node

var ui
var reservation_info_popup: PopupPanel
var reservation_actions_popup: PopupPanel
var room_detail_popup: PopupPanel
var reject_confirmation_dialog: ConfirmationDialog
var move_confirmation_dialog: ConfirmationDialog
var room_action_confirmation_dialog: ConfirmationDialog
var pending_reject_reservation_id = -1
var moving_reservation_id = -1
var moving_from_room = -1
var pending_move_to_room = -1
var pending_room_action = ""
var pending_room_number = 0
const RESERVATION_INFO_POPUP_SIZE = Vector2i(360, 250)
const RESERVATION_ACTIONS_POPUP_SIZE = Vector2i(134, 74)
const ROOM_DETAIL_POPUP_SIZE = Vector2i(430, 288)


func setup(owner):
	ui = owner


func populate_view():
	if ui.calendar_header_grid == null or ui.calendar_room_grid == null or ui.calendar_body_grid == null:
		return
	var width = ui.calendar_days.size() * ui.DAY_WIDTH
	var height = ui.calendar_rooms.size() * ui.ROOM_ROW_HEIGHT
	ui.calendar_header_grid.custom_minimum_size = Vector2(ui.ROOM_COLUMN_WIDTH + width, ui.HEADER_HEIGHT)
	ui.calendar_room_grid.custom_minimum_size = Vector2(ui.ROOM_COLUMN_WIDTH, height)
	ui.calendar_body_grid.custom_minimum_size = Vector2(width, height)
	ui.calendar_header_grid.queue_redraw()
	ui.calendar_room_grid.queue_redraw()
	ui.calendar_body_grid.queue_redraw()
	ui.update_calendar_horizontal_scrollbar()
	create_hover_buttons()
	print("ui debug: kalendár view naplnený")


func create_hover_buttons():
	clear_hover_buttons()
	create_room_hover_buttons()
	create_reservation_hover_buttons()
	create_move_candidate_buttons()


func clear_hover_buttons():
	for container in [ui.calendar_room_grid, ui.calendar_body_grid]:
		if container == null:
			continue
		for child in container.get_children():
			if child.is_in_group("calendar_hover_button"):
				child.queue_free()


func create_room_hover_buttons():
	if ui.calendar_room_grid == null:
		return
	for i in range(ui.calendar_rooms.size()):
		var room = ui.calendar_rooms[i]
		var button = create_room_detail_button(Rect2(0, i * ui.ROOM_ROW_HEIGHT, ui.ROOM_COLUMN_WIDTH, ui.ROOM_ROW_HEIGHT), int(room.get("number", 0)))
		ui.calendar_room_grid.add_child(button)


func create_reservation_hover_buttons():
	if ui.calendar_body_grid == null:
		return
	for reservation in ui.reservations:
		if is_rejected_reservation(reservation) or not is_assignment_complete(reservation):
			continue
		if int(reservation.get("id", -1)) == moving_reservation_id:
			continue
		var rooms = get_assigned_room_numbers(reservation)
		for room_number in rooms:
			var rect = get_reservation_rect(reservation, int(room_number))
			if rect.size.x <= 0 or rect.size.y <= 0:
				continue
			ui.calendar_body_grid.add_child(create_reservation_action_button(rect, int(reservation.get("id", -1)), int(room_number)))


func create_room_detail_button(rect: Rect2, room_number: int) -> Button:
	var button = Button.new()
	button.position = rect.position
	button.size = rect.size
	button.text = ""
	button.flat = false
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_to_group("calendar_hover_button")
	button.add_theme_stylebox_override("normal", make_room_header_button_style(Color(1, 1, 1, 0)))
	button.add_theme_stylebox_override("hover", make_room_header_button_style(Color(1, 1, 1, 0.72)))
	button.add_theme_stylebox_override("pressed", make_room_header_button_style(Color(0.82, 0.82, 0.82, 0.55)))
	button.add_theme_stylebox_override("focus", make_room_header_button_style(Color(1, 1, 1, 0)))
	button.pressed.connect(Callable(self, "show_room_detail_popup").bind(room_number, button))
	return button


func make_room_header_button_style(color: Color) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color(1, 1, 1, 0)
	style.set_border_width_all(0)
	return style


func create_reservation_action_button(rect: Rect2, reservation_id: int, room_number: int) -> Button:
	var button = create_transparent_button(rect)
	button.gui_input.connect(Callable(self, "_on_reservation_action_button_gui_input").bind(reservation_id, room_number, button))
	return button


func create_transparent_button(rect: Rect2) -> Button:
	var button = Button.new()
	button.position = rect.position
	button.size = rect.size
	button.text = ""
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_to_group("calendar_hover_button")
	var style = StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1, 0)
	style.border_color = Color(1, 1, 1, 0)
	button.add_theme_stylebox_override("normal", style)
	button.add_theme_stylebox_override("hover", style)
	button.add_theme_stylebox_override("pressed", style)
	button.add_theme_stylebox_override("focus", style)
	return button


func create_move_candidate_buttons():
	if moving_reservation_id <= 0 or moving_from_room <= 0 or ui.calendar_body_grid == null:
		return
	var reservation = find_reservation_by_id(moving_reservation_id)
	if reservation.is_empty():
		cancel_move_mode()
		return
	var options = get_move_room_options(moving_reservation_id, moving_from_room)
	for option in options:
		var room_number = int(option.get("room_number", 0))
		var rect = get_reservation_rect(reservation, room_number)
		if rect.size.x <= 0 or rect.size.y <= 0:
			continue
		var button = create_move_candidate_button(rect, moving_reservation_id, moving_from_room, room_number, str(option.get("state", "valid")))
		ui.calendar_body_grid.add_child(button)


func create_move_candidate_button(rect: Rect2, reservation_id: int, from_room: int, to_room: int, state: String) -> Button:
	var button = Button.new()
	button.position = rect.position
	button.size = rect.size
	button.text = ""
	button.flat = false
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_to_group("calendar_hover_button")
	button.tooltip_text = "presunúť na izbu " + str(to_room)
	var normal = make_move_candidate_style(state, false)
	var hover = make_move_candidate_style(state, true)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_stylebox_override("focus", normal)
	button.pressed.connect(Callable(self, "_on_move_candidate_pressed").bind(reservation_id, from_room, to_room))
	return button


func make_move_candidate_style(state: String, hovered: bool) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = Color(1.0, 1.0, 1.0, 0.92 if hovered else 0.78)
	style.border_color = get_move_candidate_border_color(state)
	style.set_border_width_all(3 if hovered else 2)
	style.set_corner_radius_all(3)
	return style


func get_move_candidate_border_color(state: String) -> Color:
	match state:
		"substitute":
			return Color(0.15, 0.70, 0.18)
		"invalid":
			return Color(0.90, 0.12, 0.10)
		_:
			return Color(0.52, 0.52, 0.52)


func _on_reservation_action_button_gui_input(event: InputEvent, reservation_id: int, room_number: int, source_button: Button):
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			source_button.accept_event()
			show_reservation_actions_popup(reservation_id, room_number, source_button)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			source_button.accept_event()
			show_reservation_info_popup(reservation_id, room_number, source_button)


func show_reservation_info_popup(reservation_id: int, room_number: int, source_button: Button):
	var reservation = find_reservation_by_id(reservation_id)
	if reservation.is_empty():
		return
	hide_reservation_popups()

	var assigned_rooms = get_assigned_room_numbers(reservation)
	var room = get_room_by_number(room_number)
	reservation_info_popup = PopupPanel.new()
	reservation_info_popup.name = "ReservationInfoPopup"
	reservation_info_popup.unresizable = true
	reservation_info_popup.min_size = RESERVATION_INFO_POPUP_SIZE
	reservation_info_popup.add_theme_stylebox_override("panel", make_reservation_popup_style())
	add_child(reservation_info_popup)

	var scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(338, 226)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	reservation_info_popup.add_child(scroll)

	var info = Label.new()
	info.text = build_reservation_tooltip(reservation, room, assigned_rooms)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(318, 0)
	info.add_theme_font_size_override("font_size", 12)
	info.add_theme_color_override("font_color", Color(0.96, 0.96, 0.94))
	scroll.add_child(info)

	var popup_position = Vector2i(0, 0)
	if source_button != null:
		popup_position = Vector2i(source_button.global_position + Vector2(0, source_button.size.y + 4))
	reservation_info_popup.popup(Rect2i(popup_position, RESERVATION_INFO_POPUP_SIZE))
	lock_popup_size(reservation_info_popup, popup_position, RESERVATION_INFO_POPUP_SIZE)


func show_reservation_actions_popup(reservation_id: int, room_number: int, source_button: Button):
	if find_reservation_by_id(reservation_id).is_empty():
		return
	hide_reservation_popups()

	reservation_actions_popup = PopupPanel.new()
	reservation_actions_popup.name = "ReservationActionsPopup"
	reservation_actions_popup.unresizable = true
	reservation_actions_popup.min_size = RESERVATION_ACTIONS_POPUP_SIZE
	reservation_actions_popup.add_theme_stylebox_override("panel", make_reservation_popup_style())
	add_child(reservation_actions_popup)

	var actions = VBoxContainer.new()
	actions.custom_minimum_size = Vector2(112, 58)
	actions.add_theme_constant_override("separation", 4)
	reservation_actions_popup.add_child(actions)

	var move_button = Button.new()
	move_button.text = "presunúť"
	move_button.custom_minimum_size = Vector2(112, 26)
	ui.apply_button_style(move_button, Color(0.18, 0.26, 0.18), 4)
	move_button.pressed.connect(Callable(self, "_on_calendar_move_reservation_pressed").bind(reservation_id, room_number))
	actions.add_child(move_button)

	var reject_button = Button.new()
	reject_button.text = "odmietnuť"
	reject_button.custom_minimum_size = Vector2(112, 26)
	ui.apply_button_style(reject_button, Color(0.55, 0.18, 0.18), 4)
	reject_button.pressed.connect(Callable(self, "_on_calendar_reject_reservation_pressed").bind(reservation_id))
	actions.add_child(reject_button)

	var popup_position = Vector2i(0, 0)
	if source_button != null:
		popup_position = Vector2i(source_button.global_position + Vector2(0, source_button.size.y + 4))
	reservation_actions_popup.popup(Rect2i(popup_position, RESERVATION_ACTIONS_POPUP_SIZE))
	lock_popup_size(reservation_actions_popup, popup_position, RESERVATION_ACTIONS_POPUP_SIZE)


func make_reservation_popup_style() -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.06, 0.05, 0.98)
	style.border_color = Color(0.62, 0.80, 0.62)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


func lock_popup_size(popup: PopupPanel, popup_position: Vector2i, popup_size: Vector2i):
	popup.size = popup_size
	popup.position = popup_position
	popup.call_deferred("set_size", popup_size)
	popup.call_deferred("set_position", popup_position)


func hide_reservation_popups():
	if reservation_info_popup != null:
		reservation_info_popup.queue_free()
		reservation_info_popup = null
	if reservation_actions_popup != null:
		reservation_actions_popup.queue_free()
		reservation_actions_popup = null


func hide_room_detail_popup():
	if room_detail_popup != null:
		room_detail_popup.queue_free()
		room_detail_popup = null


func show_room_detail_popup(room_number: int, source_button: Button):
	var room = get_room_by_number(room_number)
	if room.is_empty():
		return
	hide_reservation_popups()
	hide_room_detail_popup()
	if is_room_locked(room):
		show_room_action_confirmation(room_number, "unlock", build_room_action_confirmation(room, "unlock"))
		return

	room_detail_popup = PopupPanel.new()
	room_detail_popup.name = "RoomDetailPopup"
	room_detail_popup.unresizable = true
	room_detail_popup.min_size = ROOM_DETAIL_POPUP_SIZE
	room_detail_popup.add_theme_stylebox_override("panel", make_reservation_popup_style())
	add_child(room_detail_popup)

	var content = VBoxContainer.new()
	content.custom_minimum_size = Vector2(406, 260)
	content.add_theme_constant_override("separation", 6)
	room_detail_popup.add_child(content)

	var title = Label.new()
	title.text = "Izba " + str(room_number)
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color(0.96, 0.96, 0.94))
	content.add_child(title)

	add_room_type_row(content, room)
	add_room_detail_row(content, "Poschodie", str(room.get("floor", "?")))
	add_room_detail_row(content, "Kapacita", str(room.get("capacity", "?")) + " osoby")
	add_room_bed_row(content, room)
	add_room_bathroom_row(content, room)
	add_room_technical_row(content, room)
	add_room_detail_row(content, "Výhľad", "hory" if bool(room.get("mountain_view", false)) else "dolina")
	add_room_detail_row(content, "Cena", format_finance_money(float(room.get("base_price_per_night", 0.0))) + " / noc")

	var popup_position = Vector2i(0, 0)
	if source_button != null:
		popup_position = Vector2i(source_button.global_position + Vector2(source_button.size.x + 4, 0))
	room_detail_popup.popup(Rect2i(popup_position, ROOM_DETAIL_POPUP_SIZE))
	lock_popup_size(room_detail_popup, popup_position, ROOM_DETAIL_POPUP_SIZE)


func add_room_type_row(parent: Node, room: Dictionary):
	var finance = get_finance_manager()
	var room_number = int(room.get("number", 0))
	var value = format_room_type(str(room.get("type", "double"))) + "\n" + str(room.get("category", "standard")) + " lvl " + str(room.get("level", 1))
	var row = create_room_detail_row_base("Typ", value, 42)
	parent.add_child(row)
	if finance == null:
		return
	if finance.has_method("is_room_max_level") and bool(finance.is_room_max_level(room)):
		add_room_row_note(row, "max")
		return
	var cost = get_room_upgrade_cost()
	var button = create_room_popup_button("vylepšiť " + format_finance_money(cost))
	button.disabled = finance.current_balance < cost or not can_upgrade_room_level(room)
	var block_reason = get_room_upgrade_block_reason(room)
	if block_reason != "":
		button.tooltip_text = block_reason
	button.pressed.connect(Callable(self, "show_room_action_confirmation").bind(room_number, "level", build_room_action_confirmation(room, "level")))
	row.add_child(button)


func add_room_bed_row(parent: Node, room: Dictionary):
	var label = "jedno lôžko" if str(room.get("type", "")) == "single" else ("manželská posteľ" if bool(room.get("double_bed", false)) else "oddelené lôžka")
	var row = create_room_detail_row_base("Lôžko", label)
	parent.add_child(row)
	var finance = get_finance_manager()
	if finance == null or not can_change_bed(room):
		return
	var room_number = int(room.get("number", 0))
	var cost = get_room_change_cost()
	var button = create_room_popup_button("zmeniť " + format_finance_money(cost))
	button.disabled = finance.current_balance < cost
	button.pressed.connect(Callable(self, "show_room_action_confirmation").bind(room_number, "bed", build_room_action_confirmation(room, "bed")))
	row.add_child(button)


func add_room_bathroom_row(parent: Node, room: Dictionary):
	var row = create_room_detail_row_base("Kúpeľňa", format_bathroom(str(room.get("bathroom", "unknown"))))
	parent.add_child(row)
	var finance = get_finance_manager()
	if finance == null:
		return
	var room_number = int(room.get("number", 0))
	var cost = get_room_change_cost()
	var button = create_room_popup_button("zmeniť " + format_finance_money(cost))
	button.disabled = finance.current_balance < cost
	button.pressed.connect(Callable(self, "show_room_action_confirmation").bind(room_number, "bathroom", build_room_action_confirmation(room, "bathroom")))
	row.add_child(button)


func add_room_technical_row(parent: Node, room: Dictionary):
	var room_number = int(room.get("number", 0))
	var condition = float(room.get("technical_condition", 100.0))
	var row = create_room_detail_row_base("Technický stav", "%d/100" % int(round(condition)))
	parent.add_child(row)
	var finance = get_finance_manager()
	if finance == null:
		return
	var cost = get_room_repair_cost(room_number)
	if cost <= 0.0:
		add_room_row_note(row, "ok")
		return
	var button = create_room_popup_button("opraviť " + format_finance_money(cost))
	button.disabled = finance.current_balance < cost
	button.pressed.connect(Callable(self, "show_room_action_confirmation").bind(room_number, "repair", build_room_action_confirmation(room, "repair")))
	row.add_child(button)


func add_room_detail_row(parent: Node, label_text: String, value_text: String):
	parent.add_child(create_room_detail_row_base(label_text, value_text))


func create_room_detail_row_base(label_text: String, value_text: String, row_height: float = 24.0) -> HBoxContainer:
	var row = HBoxContainer.new()
	row.custom_minimum_size = Vector2(406, row_height)
	row.add_theme_constant_override("separation", 8)
	var label = Label.new()
	label.text = label_text + ":"
	label.custom_minimum_size = Vector2(82, row_height)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color(0.84, 0.84, 0.80))
	row.add_child(label)
	var value = Label.new()
	value.text = value_text
	value.custom_minimum_size = Vector2(156, row_height)
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value.clip_text = false
	value.add_theme_color_override("font_color", Color(0.96, 0.96, 0.94))
	row.add_child(value)
	return row


func add_room_row_note(row: HBoxContainer, text: String):
	var label = Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(118, 24)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color(0.72, 0.72, 0.70))
	row.add_child(label)


func create_room_popup_button(text: String) -> Button:
	var button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(118, 24)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", 11)
	ui.apply_button_style(button, Color(0.20, 0.34, 0.22), 4)
	return button


func show_room_action_confirmation(room_number: int, action: String, text: String):
	if room_number <= 0 or action == "":
		return
	pending_room_number = room_number
	pending_room_action = action
	var dialog = get_room_action_confirmation_dialog()
	dialog.dialog_text = text
	dialog.popup_centered()


func get_room_action_confirmation_dialog() -> ConfirmationDialog:
	if room_action_confirmation_dialog == null:
		room_action_confirmation_dialog = ConfirmationDialog.new()
		room_action_confirmation_dialog.name = "RoomActionConfirmation"
		room_action_confirmation_dialog.title = "Upraviť izbu"
		room_action_confirmation_dialog.ok_button_text = "áno"
		room_action_confirmation_dialog.cancel_button_text = "nie"
		add_child(room_action_confirmation_dialog)
		room_action_confirmation_dialog.confirmed.connect(Callable(self, "_on_room_action_confirmed"))
	return room_action_confirmation_dialog


func _on_room_action_confirmed():
	var finance = get_finance_manager()
	if finance == null or pending_room_number <= 0:
		reset_pending_room_action()
		return
	var success = false
	match pending_room_action:
		"unlock":
			if finance.has_method("buy_room_unlock"):
				var room = get_room_by_number(pending_room_number)
				success = bool(finance.buy_room_unlock(pending_room_number, str(room.get("bathroom", "shower")), bool(room.get("double_bed", false))))
		"level":
			if finance.has_method("buy_room_level_upgrade"):
				success = bool(finance.buy_room_level_upgrade(pending_room_number))
		"bathroom":
			if finance.has_method("buy_bathroom_change"):
				success = bool(finance.buy_bathroom_change(pending_room_number))
		"bed":
			if finance.has_method("buy_bed_change"):
				success = bool(finance.buy_bed_change(pending_room_number))
		"repair":
			if finance.has_method("buy_room_repair"):
				success = bool(finance.buy_room_repair(pending_room_number))
	if success:
		hide_room_detail_popup()
	else:
		push_warning("Izbu sa nepodarilo upraviť.")
	reset_pending_room_action()


func reset_pending_room_action():
	pending_room_number = 0
	pending_room_action = ""


func _on_calendar_move_reservation_pressed(reservation_id: int, from_room: int):
	hide_reservation_popups()
	start_move_mode(reservation_id, from_room)


func start_move_mode(reservation_id: int, from_room: int):
	var reservation = find_reservation_by_id(reservation_id)
	if reservation.is_empty():
		return
	moving_reservation_id = reservation_id
	moving_from_room = from_room
	pending_move_to_room = -1
	ui.calendar_body_grid.queue_redraw()
	create_hover_buttons()
	print("ui kalendár: presun rezervácie ", reservation_id, " z izby ", from_room)


func cancel_move_mode():
	moving_reservation_id = -1
	moving_from_room = -1
	pending_move_to_room = -1
	if ui != null and ui.calendar_body_grid != null:
		ui.calendar_body_grid.queue_redraw()
		create_hover_buttons()


func _on_move_candidate_pressed(reservation_id: int, from_room: int, to_room: int):
	pending_move_to_room = to_room
	moving_reservation_id = reservation_id
	moving_from_room = from_room
	var dialog = get_move_confirmation_dialog()
	var warning_text = get_move_room_warning_text(reservation_id, from_room, to_room)
	dialog.dialog_text = warning_text if warning_text != "" else "naozaj chceš presunúť?"
	dialog.popup_centered()


func get_move_confirmation_dialog() -> ConfirmationDialog:
	if move_confirmation_dialog == null:
		move_confirmation_dialog = ConfirmationDialog.new()
		move_confirmation_dialog.name = "MoveReservationConfirmation"
		move_confirmation_dialog.title = "Presunúť rezerváciu"
		move_confirmation_dialog.ok_button_text = "áno"
		move_confirmation_dialog.cancel_button_text = "nie"
		add_child(move_confirmation_dialog)
		move_confirmation_dialog.confirmed.connect(Callable(self, "_on_move_reservation_confirmed"))
		move_confirmation_dialog.canceled.connect(Callable(self, "_on_move_reservation_canceled"))
	return move_confirmation_dialog


func _on_move_reservation_confirmed():
	if moving_reservation_id <= 0 or moving_from_room <= 0 or pending_move_to_room <= 0:
		cancel_move_mode()
		return
	if ui.assignment_manager == null or not ui.assignment_manager.has_method("move_assigned_room"):
		push_error("ui kalendár: move_assigned_room sa nenašiel")
		cancel_move_mode()
		return
	var result = ui.assignment_manager.move_assigned_room(moving_reservation_id, moving_from_room, pending_move_to_room)
	if bool(result.get("ok", false)):
		print("ui kalendár: ", str(result.get("message", "rezervácia presunutá")))
		moving_reservation_id = -1
		moving_from_room = -1
		pending_move_to_room = -1
		ui.request_refresh_all_views()
	else:
		push_warning(str(result.get("message", "Rezerváciu sa nepodarilo presunúť.")))
		cancel_move_mode()


func _on_move_reservation_canceled():
	cancel_move_mode()


func _on_calendar_reject_reservation_pressed(reservation_id: int):
	hide_reservation_popups()
	show_reject_reservation_confirmation(reservation_id)


func show_reject_reservation_confirmation(reservation_id: int):
	if reservation_id <= 0:
		return
	pending_reject_reservation_id = reservation_id
	var dialog = get_reject_confirmation_dialog()
	dialog.dialog_text = "naozaj chceš odmietnuť túto rezerváciu?"
	dialog.popup_centered()


func get_reject_confirmation_dialog() -> ConfirmationDialog:
	if reject_confirmation_dialog == null:
		reject_confirmation_dialog = ConfirmationDialog.new()
		reject_confirmation_dialog.name = "RejectReservationConfirmation"
		reject_confirmation_dialog.title = "Odmietnuť rezerváciu"
		reject_confirmation_dialog.ok_button_text = "áno"
		reject_confirmation_dialog.cancel_button_text = "nie"
		add_child(reject_confirmation_dialog)
		reject_confirmation_dialog.confirmed.connect(Callable(self, "_on_reject_reservation_confirmed"))
	return reject_confirmation_dialog


func _on_reject_reservation_confirmed():
	if pending_reject_reservation_id <= 0:
		return
	if ui.assignment_manager == null or not ui.assignment_manager.has_method("apply_room_choice"):
		push_error("ui kalendár: PriradovanieRezervacii manager sa nenašiel")
		return
	var result = ui.assignment_manager.apply_room_choice(pending_reject_reservation_id, "reject", 0)
	if bool(result.get("ok", false)):
		print("ui kalendár: ", str(result.get("message", "rezervácia odmietnutá")))
		ui.request_refresh_all_views()
	else:
		push_warning(str(result.get("message", "Rezerváciu sa nepodarilo odmietnuť.")))
	pending_reject_reservation_id = -1


func draw_header(canvas: Control):
	var font = canvas.get_theme_font("font", "Label")
	for i in range(ui.calendar_days.size()):
		var day = ui.calendar_days[i]
		var x = i * ui.DAY_WIDTH
		var rect = Rect2(x, 0, ui.DAY_WIDTH, ui.HEADER_HEIGHT)
		canvas.draw_rect(rect, get_day_background(day), true)
		canvas.draw_line(Vector2(x, 0), Vector2(x, ui.HEADER_HEIGHT), Color.BLACK if is_first_day_of_month(day) else Color(0.62, 0.62, 0.62), 3.0 if is_first_day_of_month(day) else 1.0)
		canvas.draw_line(Vector2(x + ui.DAY_WIDTH, 0), Vector2(x + ui.DAY_WIDTH, ui.HEADER_HEIGHT), Color(0.62, 0.62, 0.62), 1.0)
		canvas.draw_line(Vector2(x, 0), Vector2(x + ui.DAY_WIDTH, 0), Color(0.35, 0.35, 0.35), 1.0)
		canvas.draw_line(Vector2(x, ui.HEADER_HEIGHT), Vector2(x + ui.DAY_WIDTH, ui.HEADER_HEIGHT), Color.BLACK, 2.0)
		draw_text_in_rect(canvas, font, str(day["short_date"]), rect, HORIZONTAL_ALIGNMENT_CENTER, 12, Color.BLACK)


func draw_rooms(canvas: Control):
	var font = canvas.get_theme_font("font", "Label")
	for i in range(ui.calendar_rooms.size()):
		var room = ui.calendar_rooms[i]
		var y = i * ui.ROOM_ROW_HEIGHT
		var rect = Rect2(0, y, ui.ROOM_COLUMN_WIDTH, ui.ROOM_ROW_HEIGHT)
		canvas.draw_rect(rect, get_room_header_background(room), true)
		canvas.draw_line(Vector2(0, y), Vector2(ui.ROOM_COLUMN_WIDTH, y), Color(0.35, 0.35, 0.35), 1.0)
		canvas.draw_line(Vector2(0, y + ui.ROOM_ROW_HEIGHT), Vector2(ui.ROOM_COLUMN_WIDTH, y + ui.ROOM_ROW_HEIGHT), Color(0.35, 0.35, 0.35), 1.0)
		canvas.draw_line(Vector2(ui.ROOM_COLUMN_WIDTH - 1, y), Vector2(ui.ROOM_COLUMN_WIDTH - 1, y + ui.ROOM_ROW_HEIGHT), Color.BLACK, 3.0)
		if is_room_locked(room):
			draw_text_in_rect(canvas, font, str(room["number"]), Rect2(2, y, ui.ROOM_COLUMN_WIDTH - 25, ui.ROOM_ROW_HEIGHT), HORIZONTAL_ALIGNMENT_CENTER, 13, Color.BLACK)
			draw_lock_icon(canvas, Rect2(ui.ROOM_COLUMN_WIDTH - 22, y + 7, 15, 17))
		else:
			draw_text_in_rect(canvas, font, str(room["number"]), rect, HORIZONTAL_ALIGNMENT_CENTER, 13, Color.BLACK)


func get_room_header_background(room: Dictionary) -> Color:
	if is_room_locked(room):
		return Color(0.72, 0.72, 0.72)
	if is_room_closed(room):
		return Color(1.0, 0.70, 0.68)
	if is_dirty_housekeeping_room(int(room.get("number", 0))):
		return Color(1.0, 0.94, 0.58)
	return Color(0.90, 0.90, 0.90)


func is_room_closed(room: Dictionary) -> bool:
	if ui != null and ui.rooms_manager != null and ui.rooms_manager.has_method("is_room_closed"):
		return bool(ui.rooms_manager.is_room_closed(room))
	return bool(room.get("closed", false)) or float(room.get("technical_condition", 100.0)) <= 0.0


func draw_lock_icon(canvas: Control, rect: Rect2):
	var stroke = Color(0.10, 0.10, 0.10)
	var body = Rect2(rect.position.x + 2, rect.position.y + 7, rect.size.x - 4, rect.size.y - 7)
	canvas.draw_rect(body, stroke, false, 2.0)
	canvas.draw_line(Vector2(rect.position.x + 4, rect.position.y + 8), Vector2(rect.position.x + 4, rect.position.y + 5), stroke, 2.0)
	canvas.draw_line(Vector2(rect.position.x + rect.size.x - 4, rect.position.y + 8), Vector2(rect.position.x + rect.size.x - 4, rect.position.y + 5), stroke, 2.0)
	canvas.draw_line(Vector2(rect.position.x + 4, rect.position.y + 5), Vector2(rect.position.x + rect.size.x - 4, rect.position.y + 5), stroke, 2.0)


func is_dirty_housekeeping_room(room_number: int) -> bool:
	if ui == null:
		return false
	if "departments_manager" in ui and ui.departments_manager != null and ui.departments_manager.has_method("get_dirty_room_numbers"):
		return ui.departments_manager.get_dirty_room_numbers().has(room_number)
	return false


func draw_body(canvas: Control):
	var height = ui.calendar_rooms.size() * ui.ROOM_ROW_HEIGHT
	var width = ui.calendar_days.size() * ui.DAY_WIDTH
	for i in range(ui.calendar_days.size()):
		var day = ui.calendar_days[i]
		var x = i * ui.DAY_WIDTH
		for row in range(ui.calendar_rooms.size()):
			if is_room_locked(ui.calendar_rooms[row]):
				continue
			var y = row * ui.ROOM_ROW_HEIGHT
			canvas.draw_rect(Rect2(x, y, ui.DAY_WIDTH, ui.ROOM_ROW_HEIGHT), get_day_background(day), true)
		canvas.draw_line(Vector2(x + ui.DAY_HALF_WIDTH, 0), Vector2(x + ui.DAY_HALF_WIDTH, height), Color(0.78, 0.78, 0.78), 1.0)
		canvas.draw_line(Vector2(x + ui.DAY_WIDTH, 0), Vector2(x + ui.DAY_WIDTH, height), Color(0.48, 0.48, 0.48), 1.0)
		if is_first_day_of_month(day):
			canvas.draw_line(Vector2(x, 0), Vector2(x, height), Color.BLACK, 3.0)
	for row in range(ui.calendar_rooms.size() + 1):
		var y = row * ui.ROOM_ROW_HEIGHT
		canvas.draw_line(Vector2(0, y), Vector2(width, y), Color(0.35, 0.35, 0.35), 1.0)
	draw_reservations(canvas)


func draw_reservations(canvas: Control):
	var font = canvas.get_theme_font("font", "Label")
	for reservation in ui.reservations:
		if is_rejected_reservation(reservation) or not is_assignment_complete(reservation):
			continue
		var rooms = get_assigned_room_numbers(reservation)
		for room_number in rooms:
			draw_reservation(canvas, font, reservation, int(room_number), rooms.size())


func get_reservation_rect(reservation: Dictionary, room_number: int) -> Rect2:
	var room_index = get_room_index(room_number)
	var arrival_index = get_day_index(int(reservation["stay"]["arrival"]))
	var departure_index = get_day_index(int(reservation["stay"]["departure"]))
	if room_index < 0 or arrival_index < 0 or departure_index < 0:
		return Rect2()
	var start_x = arrival_index * ui.DAY_WIDTH + ui.DAY_HALF_WIDTH
	var end_x = departure_index * ui.DAY_WIDTH + ui.DAY_HALF_WIDTH
	if end_x <= start_x:
		return Rect2()
	var y = room_index * ui.ROOM_ROW_HEIGHT + ui.RESERVATION_VERTICAL_PADDING
	return Rect2(start_x + 1, y, end_x - start_x - 2, ui.ROOM_ROW_HEIGHT - ui.RESERVATION_VERTICAL_PADDING * 2)


func draw_reservation(canvas: Control, font: Font, reservation: Dictionary, room_number: int, assigned_count: int):
	var rect = get_reservation_rect(reservation, room_number)
	if rect.size.x <= 0 or rect.size.y <= 0:
		return
	canvas.draw_rect(rect, get_reservation_color(reservation, room_number, assigned_count), true)
	canvas.draw_rect(rect, Color.BLACK, false, 1.0)
	var count_text = str(get_room_guest_count(reservation, room_number))
	var count_width = 18.0
	var name_rect = Rect2(rect.position.x + 4, rect.position.y, max(rect.size.x - count_width - 8, 0), rect.size.y)
	var count_rect = Rect2(rect.position.x + rect.size.x - count_width - 4, rect.position.y, count_width, rect.size.y)
	draw_text_in_rect(canvas, font, ui.get_guest_name(reservation), name_rect, HORIZONTAL_ALIGNMENT_LEFT, 12, Color.BLACK)
	draw_text_in_rect(canvas, font, count_text, count_rect, HORIZONTAL_ALIGNMENT_RIGHT, 12, Color.BLACK)


func draw_text_in_rect(canvas: Control, font: Font, text: String, rect: Rect2, alignment: HorizontalAlignment, font_size: int, color: Color):
	if rect.size.x <= 2:
		return
	var fitted = fit_text_to_width(font, text, rect.size.x, font_size)
	var text_size = font.get_string_size(fitted, alignment, rect.size.x, font_size)
	var baseline_y = rect.position.y + (rect.size.y + text_size.y) / 2.0 - 2.0
	canvas.draw_string(font, Vector2(rect.position.x, baseline_y), fitted, alignment, rect.size.x, font_size, color)


func fit_text_to_width(font: Font, text: String, width: float, font_size: int) -> String:
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= width:
		return text
	var result = text
	while result.length() > 0:
		result = result.substr(0, result.length() - 1)
		var candidate = result + "..."
		if font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= width:
			return candidate
	return ""


func get_day_index(timestamp: int) -> int:
	if ui.calendar_manager != null and ui.calendar_manager.has_method("get_day_index"):
		return int(ui.calendar_manager.get_day_index(timestamp))
	for i in range(ui.calendar_days.size()):
		if int(ui.calendar_days[i]["timestamp"]) == timestamp:
			return i
	return -1


func get_room_index(room_number: int) -> int:
	if ui.calendar_manager != null and ui.calendar_manager.has_method("get_room_index"):
		return int(ui.calendar_manager.get_room_index(room_number))
	for i in range(ui.calendar_rooms.size()):
		if int(ui.calendar_rooms[i]["number"]) == room_number:
			return i
	return -1


func get_room_by_number(room_number: int) -> Dictionary:
	if ui.rooms_manager != null and ui.rooms_manager.has_method("get_room_by_number"):
		return ui.rooms_manager.get_room_by_number(room_number)
	if ui.calendar_manager != null and ui.calendar_manager.has_method("get_room_by_number"):
		return ui.calendar_manager.get_room_by_number(room_number)
	for room in ui.calendar_rooms:
		if int(room["number"]) == room_number:
			return room
	return {}


func is_room_locked(room: Dictionary) -> bool:
	return not bool(room.get("unlocked", true))


func get_finance_manager():
	if ui != null and ui.finance_content != null:
		return ui.finance_content
	return null


func get_room_upgrade_cost() -> float:
	var finance = get_finance_manager()
	if finance != null and finance.has_method("get_room_upgrade_cost"):
		return float(finance.get_room_upgrade_cost())
	return 1000.0


func get_room_unlock_cost(room_number: int = 0) -> float:
	var finance = get_finance_manager()
	if finance != null and finance.has_method("get_room_unlock_cost"):
		return float(finance.get_room_unlock_cost(room_number))
	return 1000.0


func get_room_change_cost() -> float:
	var finance = get_finance_manager()
	if finance != null and finance.has_method("get_room_change_cost"):
		return float(finance.get_room_change_cost())
	return 1000.0


func get_room_repair_cost(room_number: int) -> float:
	var finance = get_finance_manager()
	if finance != null and finance.has_method("get_room_repair_cost"):
		return float(finance.get_room_repair_cost(room_number))
	return 0.0


func can_upgrade_room_level(room: Dictionary) -> bool:
	var finance = get_finance_manager()
	if finance != null and finance.has_method("can_upgrade_room_level"):
		return bool(finance.can_upgrade_room_level(room))
	return false


func get_room_upgrade_block_reason(room: Dictionary) -> String:
	var finance = get_finance_manager()
	if finance != null and finance.has_method("get_room_category_upgrade_block_reason"):
		return str(finance.get_room_category_upgrade_block_reason(room))
	return ""


func get_next_room_level_label(room: Dictionary) -> String:
	var finance = get_finance_manager()
	if finance != null and finance.has_method("get_next_room_level_label"):
		return str(finance.get_next_room_level_label(room))
	return ""


func can_change_bed(room: Dictionary) -> bool:
	var finance = get_finance_manager()
	if finance != null and finance.has_method("can_change_bed"):
		return bool(finance.can_change_bed(room))
	return str(room.get("type", "")) == "double"


func get_opposite_bathroom_label(room: Dictionary) -> String:
	var finance = get_finance_manager()
	if finance != null and finance.has_method("get_opposite_bathroom_label"):
		return str(finance.get_opposite_bathroom_label(room))
	return "sprchu" if str(room.get("bathroom", "")) == "bathtub" else "vaňu"


func get_opposite_bed_label(room: Dictionary) -> String:
	var finance = get_finance_manager()
	if finance != null and finance.has_method("get_opposite_bed_label"):
		return str(finance.get_opposite_bed_label(room))
	return "oddelené lôžka" if bool(room.get("double_bed", false)) else "manželskú posteľ"


func build_room_action_confirmation(room: Dictionary, action: String) -> String:
	var room_number = int(room.get("number", 0))
	match action:
		"unlock":
			return "Odomknúť izbu %d za %s?" % [room_number, format_finance_money(get_room_unlock_cost(room_number))]
		"level":
			return "Naozaj chceš vylepšiť izbu %d na %s za %s?" % [room_number, get_next_room_level_label(room), format_finance_money(get_room_upgrade_cost())]
		"bathroom":
			return "Naozaj chceš zmeniť kúpeľňu izby %d na %s za %s?" % [room_number, get_opposite_bathroom_label(room), format_finance_money(get_room_change_cost())]
		"bed":
			return "Naozaj chceš zmeniť lôžko izby %d na %s za %s?" % [room_number, get_opposite_bed_label(room), format_finance_money(get_room_change_cost())]
		"repair":
			return "Naozaj chceš opraviť izbu %d za %s?" % [room_number, format_finance_money(get_room_repair_cost(room_number))]
	return "Naozaj chceš upraviť izbu %d?" % room_number


func format_finance_money(value: float) -> String:
	var finance = get_finance_manager()
	if finance != null and finance.has_method("format_money"):
		return str(finance.format_money(value))
	if ui != null and ui.has_method("format_ui_price"):
		return ui.format_ui_price(value)
	return "%.2f €" % value


func get_move_room_options(reservation_id: int, from_room: int) -> Array:
	if ui.assignment_manager != null and ui.assignment_manager.has_method("get_move_room_options"):
		return ui.assignment_manager.get_move_room_options(reservation_id, from_room)
	return []


func get_move_room_warning_text(reservation_id: int, from_room: int, to_room: int) -> String:
	if ui.assignment_manager != null and ui.assignment_manager.has_method("get_move_room_warning_text"):
		return str(ui.assignment_manager.get_move_room_warning_text(reservation_id, from_room, to_room))
	return ""


func find_reservation_by_id(reservation_id: int) -> Dictionary:
	if ui.assignment_manager != null and ui.assignment_manager.has_method("find_reservation_by_id"):
		return ui.assignment_manager.find_reservation_by_id(reservation_id)
	for reservation in ui.reservations:
		if int(reservation.get("id", -1)) == reservation_id:
			return reservation
	return {}


func build_reservation_tooltip(reservation: Dictionary, room: Dictionary, assigned_rooms: Array) -> String:
	var stay = reservation.get("stay", {})
	var services = reservation.get("services", {})
	var prices = reservation.get("prices", {})
	var review = reservation.get("review", {})
	var lines = []
	lines.append(ui.get_guest_name(reservation))
	lines.append("Izba: " + (str(room.get("number", "?")) if not room.is_empty() else "neznáma"))
	lines.append("Termín: " + ui.format_ui_date(stay.get("arrival", null)) + " - " + ui.format_ui_date(stay.get("departure", null)))
	lines.append("Osoby: " + str(stay.get("guest_count", 0)) + " | Noci: " + str(stay.get("nights", 0)))
	lines.append("Typ izby: " + str(reservation.get("room_request", {}).get("text", "")))
	lines.append("Cena spolu: " + ui.format_ui_price(float(prices.get("total", 0.0))))
	if review is Dictionary and bool(review.get("left", false)):
		lines.append("Hodnotenie: " + ui.format_rating_value(float(review.get("rating", 0.0))))
	elif int(stay.get("departure", 0)) <= Datum.get_timestamp():
		lines.append("Hodnotenie: bez recenzie")
	lines.append("Raňajky: " + format_meal_tooltip(services.get("breakfast", {})))
	lines.append("Večera: " + format_meal_tooltip(services.get("dinner", {})))
	lines.append("Požiadavky:")
	var requirement_lines = build_requirement_status_lines(reservation, room, assigned_rooms)
	if requirement_lines.is_empty():
		lines.append("- žiadne")
	else:
		for requirement_line in requirement_lines:
			lines.append("- " + requirement_line)
	return "\n".join(lines)


func build_requirement_status_lines(reservation: Dictionary, room: Dictionary, assigned_rooms: Array) -> Array:
	var lines = []
	for requirement in reservation.get("requirements", []):
		lines.append(str(requirement.get("text", requirement.get("label", "požiadavka"))) + " - " + check_requirement_status(requirement, room, assigned_rooms))
	return lines


func check_requirement_status(requirement: Dictionary, room: Dictionary, assigned_rooms: Array) -> String:
	if room.is_empty() and assigned_rooms.is_empty():
		return "nedá sa skontrolovať"
	var requirement_id = str(requirement.get("id", ""))
	var fulfilled = false
	match requirement_id:
		"adjacent_rooms":
			fulfilled = are_rooms_adjacent(assigned_rooms)
		"double_bed", "floor", "mountain_view", "bathroom":
			fulfilled = is_requirement_fulfilled_by_any_room(requirement, assigned_rooms)
		_:
			return "nedá sa skontrolovať"
	return "splnená" if fulfilled else "nesplnená"


func are_rooms_adjacent(room_numbers: Array) -> bool:
	if ui.assignment_manager != null and ui.assignment_manager.has_method("are_rooms_adjacent"):
		return bool(ui.assignment_manager.are_rooms_adjacent(room_numbers))
	if room_numbers.size() <= 1:
		return false
	var sorted_rooms = room_numbers.duplicate()
	sorted_rooms.sort()
	for i in range(1, sorted_rooms.size()):
		if int(sorted_rooms[i]) != int(sorted_rooms[i - 1]) + 1:
			return false
	return true


func format_meal_tooltip(meal: Dictionary) -> String:
	return "áno, " + ui.format_ui_price(float(meal.get("total_price", 0.0))) if bool(meal.get("selected", false)) else "nie"


func format_room_type(room_type: String) -> String:
	match room_type:
		"single":
			return "jednolôžková"
		"double":
			return "dvojlôžková"
		"triple":
			return "trojlôžková"
		"suite":
			return "suite"
		"apartment":
			return "apartmán"
		_:
			return room_type


func format_bathroom(value: String) -> String:
	match value:
		"bathtub":
			return "vaňa"
		"shower":
			return "sprcha"
		_:
			return value


func get_day_background(day: Dictionary) -> Color:
	var holiday = bool(day.get("is_holiday", day.get("holiday", false)))
	var today = int(day.get("timestamp", 0)) == Datum.get_timestamp()
	if today and holiday:
		return Color(0.66, 0.70, 1.0)
	if today:
		return Color(0.78, 0.90, 1.0)
	if holiday:
		return Color(0.88, 0.80, 1.0)
	if int(day.get("weekday_num", day.get("weekday", -1))) == Time.WEEKDAY_SUNDAY:
		return Color(1.0, 0.88, 0.88)
	return Color.WHITE


func is_first_day_of_month(day: Dictionary) -> bool:
	var date = Time.get_datetime_dict_from_unix_time(int(day["timestamp"]))
	return int(date["day"]) == 1


func get_reservation_color(reservation: Dictionary, room_number: int, assigned_count: int) -> Color:
	if int(reservation.get("id", -1)) == moving_reservation_id and room_number == moving_from_room:
		return Color(0.62, 0.62, 0.62)
	if assigned_count >= 2:
		return Color(1.0, 0.88, 0.35)
	if reservation.get("requirements", []).size() > 0:
		return Color(1.0, 0.72, 0.86)
	return Color(0.54, 0.86, 0.54)


func get_room_guest_count(reservation: Dictionary, room_number: int) -> int:
	if ui.assignment_manager != null and ui.assignment_manager.has_method("get_room_guest_count"):
		return int(ui.assignment_manager.get_room_guest_count(reservation, room_number))
	return 0


func is_rejected_reservation(reservation: Dictionary) -> bool:
	if ui.reservation_source != null and ui.reservation_source.has_method("is_rejected_reservation"):
		return bool(ui.reservation_source.is_rejected_reservation(reservation))
	return str(reservation.get("status", "")) == "rejected_today"


func is_assignment_complete(reservation: Dictionary) -> bool:
	return ui.assignment_manager != null and ui.assignment_manager.has_method("is_assignment_complete") and bool(ui.assignment_manager.is_assignment_complete(reservation))


func get_assigned_room_numbers(reservation: Dictionary) -> Array:
	if ui.assignment_manager != null and ui.assignment_manager.has_method("get_assigned_room_numbers"):
		return ui.assignment_manager.get_assigned_room_numbers(reservation)
	return []


func is_requirement_fulfilled_by_any_room(requirement: Dictionary, room_numbers: Array) -> bool:
	if ui.assignment_manager != null and ui.assignment_manager.has_method("is_requirement_fulfilled_by_any_room"):
		return bool(ui.assignment_manager.is_requirement_fulfilled_by_any_room(requirement, room_numbers))
	return false
