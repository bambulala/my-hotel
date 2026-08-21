extends Node

var ui
var reservation_info_popup: PopupPanel
var reservation_actions_popup: PopupPanel
var room_detail_popup: PopupPanel
var day_detail_popup: PopupPanel
var calendar_confirmation_popup: PopupPanel
var day_action_error_dialog: AcceptDialog
var pending_reject_reservation_id = -1
var moving_reservation_id = -1
var moving_from_room = -1
var pending_move_to_room = -1
var pending_room_action = ""
var pending_room_number = 0
var pending_day_action = ""
var pending_day_timestamp = 0
var calendar_filter_frame: Node
var calendar_room_filter = "all"
var calendar_room_subfilter = "all"
var calendar_filter_buttons = {}
var calendar_subfilter_buttons = {}
var viewport_refresh_queued = false
var calendar_day_index_by_timestamp = {}
var calendar_room_index_by_number = {}
var calendar_room_by_number = {}
var calendar_reservation_segments = []
var calendar_segments_by_day_index = {}
var calendar_stats_segments_by_day_index = {}
var dirty_room_lookup = {}
var detailed_room_lookup = {}
const RESERVATION_INFO_POPUP_SIZE = Vector2i(360, 250)
const RESERVATION_ACTIONS_POPUP_SIZE = Vector2i(134, 74)
const ROOM_DETAIL_POPUP_SIZE = Vector2i(468, 296)
const DAY_DETAIL_POPUP_SIZE = Vector2i(260, 190)
const CALENDAR_CONFIRM_POPUP_SIZE = Vector2i(500, 210)
const CALENDAR_BLUE = Color(0.22, 0.58, 0.95)
const CALENDAR_BLUE_SOFT = Color(0.46, 0.74, 1.0)
const CALENDAR_BLUE_DARK = Color(0.06, 0.14, 0.23)
const CALENDAR_WARNING_RED = Color(0.95, 0.24, 0.24)
const CALENDAR_FILTER_LABEL_WIDTH = 158
const VIEWPORT_DAY_PADDING = 2
const VIEWPORT_ROOM_PADDING = 2


func setup(owner):
	ui = owner
	set_process_unhandled_input(true)


func _unhandled_input(event):
	if moving_reservation_id <= 0:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		cancel_move_mode()
		get_viewport().set_input_as_handled()


func setup_room_filter_row(frame: Node):
	if frame == null or ui == null:
		return
	calendar_filter_frame = frame
	var filter_row = frame.get_node_or_null("CalendarRoomFilterRow")
	if filter_row == null:
		filter_row = HBoxContainer.new()
		filter_row.name = "CalendarRoomFilterRow"
		filter_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		filter_row.custom_minimum_size = Vector2(0, 30)
		filter_row.add_theme_constant_override("separation", 6)
		frame.add_child(filter_row)
	else:
		ui.clear_container(filter_row)
	calendar_filter_buttons.clear()
	filter_row.add_child(create_filter_label_badge("filtrovať izby:"))
	for option in get_room_filter_options():
		var button = Button.new()
		button.text = str(option["label"])
		button.custom_minimum_size = Vector2(58 if str(option["key"]) != "all" else 76, 24)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(Callable(self, "_on_room_filter_pressed").bind(str(option["key"])))
		filter_row.add_child(button)
		calendar_filter_buttons[str(option["key"])] = button
	setup_room_subfilter_row(frame)
	update_room_filter_buttons()


func setup_room_subfilter_row(frame: Node):
	if frame == null or ui == null:
		return
	var subfilter_row = frame.get_node_or_null("CalendarRoomSubfilterRow")
	if subfilter_row == null:
		subfilter_row = HBoxContainer.new()
		subfilter_row.name = "CalendarRoomSubfilterRow"
		subfilter_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		subfilter_row.custom_minimum_size = Vector2(0, 28)
		subfilter_row.add_theme_constant_override("separation", 6)
		frame.add_child(subfilter_row)
	else:
		ui.clear_container(subfilter_row)
	calendar_subfilter_buttons.clear()
	var spacer = Control.new()
	spacer.custom_minimum_size = Vector2(CALENDAR_FILTER_LABEL_WIDTH, 24)
	subfilter_row.add_child(spacer)
	for option in get_room_subfilter_options():
		var button = Button.new()
		button.text = str(option["label"])
		var option_key = str(option["key"])
		button.custom_minimum_size = Vector2(128 if option_key.begins_with("bed_") else 108 if option_key.begins_with("view_") else 88, 24)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(Callable(self, "_on_room_subfilter_pressed").bind(option_key))
		subfilter_row.add_child(button)
		calendar_subfilter_buttons[option_key] = button
	update_room_subfilter_buttons()


func get_room_filter_options() -> Array:
	return [
		{"key": "all", "label": "všetky"},
		{"key": "single", "label": "1L"},
		{"key": "double", "label": "2L"},
		{"key": "triple", "label": "3L"},
		{"key": "suite", "label": "Suite"},
		{"key": "apartment", "label": "Apt"}
	]


func get_room_subfilter_options() -> Array:
	var options = [
		{"key": "all", "label": "všetky"},
		{"key": "bath_bathtub", "label": "s vaňou"},
		{"key": "bath_shower", "label": "so sprchou"}
	]
	if calendar_room_filter == "double":
		options.insert(1, {"key": "bed_double", "label": "manželské postele"})
		options.insert(2, {"key": "bed_separate", "label": "oddelené postele"})
		options.append({"key": "view_mountain", "label": "výhľad hory"})
		options.append({"key": "view_valley", "label": "výhľad dolina"})
	return options


func _on_room_filter_pressed(filter_key: String):
	if calendar_room_filter == filter_key:
		calendar_room_subfilter = "all"
	else:
		calendar_room_filter = filter_key
		calendar_room_subfilter = "all"
	setup_room_subfilter_row(calendar_filter_frame)
	refresh_filtered_calendar()
	update_room_filter_buttons()


func _on_room_subfilter_pressed(filter_key: String):
	if calendar_room_subfilter == filter_key:
		return
	calendar_room_subfilter = filter_key
	refresh_filtered_calendar()
	update_room_subfilter_buttons()


func refresh_filtered_calendar():
	if ui == null:
		return
	ui.build_calendar_model()
	if ui.calendar_body_scroll != null:
		ui.calendar_body_scroll.scroll_vertical = 0
		ui._sync_calendar_room_scroll(0)
	ui.populate_calendar_view()


func update_room_filter_buttons():
	if ui == null:
		return
	for key in calendar_filter_buttons.keys():
		var button = calendar_filter_buttons[key]
		if button == null:
			continue
		var active = str(key) == calendar_room_filter
		ui.apply_button_style(button, Color(0.54, 0.78, 1.0) if active else CALENDAR_BLUE_DARK, 4)
		button.add_theme_color_override("font_color", Color.BLACK if active else Color.WHITE)
		button.add_theme_color_override("font_hover_color", Color.BLACK if active else Color.WHITE)
		button.add_theme_color_override("font_pressed_color", Color.BLACK if active else Color.WHITE)


func update_room_subfilter_buttons():
	if ui == null:
		return
	for key in calendar_subfilter_buttons.keys():
		var button = calendar_subfilter_buttons[key]
		if button == null:
			continue
		var active = str(key) == calendar_room_subfilter
		ui.apply_button_style(button, Color(0.54, 0.78, 1.0) if active else CALENDAR_BLUE_DARK, 4)
		button.add_theme_color_override("font_color", Color.BLACK if active else Color.WHITE)
		button.add_theme_color_override("font_hover_color", Color.BLACK if active else Color.WHITE)
		button.add_theme_color_override("font_pressed_color", Color.BLACK if active else Color.WHITE)


func create_filter_label_badge(text: String) -> PanelContainer:
	var holder = PanelContainer.new()
	holder.custom_minimum_size = Vector2(CALENDAR_FILTER_LABEL_WIDTH, 28)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.12, 0.20, 0.96)
	style.border_color = CALENDAR_BLUE_SOFT
	style.set_border_width_all(1)
	style.border_width_bottom = 3
	style.set_corner_radius_all(5)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	holder.add_theme_stylebox_override("panel", style)
	var label = Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color(0.82, 0.92, 1.0))
	holder.add_child(label)
	return holder


func filter_calendar_rooms(source_rooms: Array) -> Array:
	var filtered = []
	for room in source_rooms:
		if not calendar_room_matches_filter(room):
			continue
		filtered.append(room)
	return filtered


func calendar_room_matches_filter(room: Dictionary) -> bool:
	if calendar_room_filter != "all" and str(room.get("type", "")) != calendar_room_filter:
		return false
	match calendar_room_subfilter:
		"bath_bathtub":
			return str(room.get("bathroom", "")) == "bathtub"
		"bath_shower":
			return str(room.get("bathroom", "")) == "shower"
		"bed_double":
			return str(room.get("type", "")) == "double" and bool(room.get("double_bed", false))
		"bed_separate":
			return str(room.get("type", "")) == "double" and not bool(room.get("double_bed", false))
		"view_mountain":
			return str(room.get("type", "")) == "double" and bool(room.get("mountain_view", false))
		"view_valley":
			return str(room.get("type", "")) == "double" and not bool(room.get("mountain_view", false))
		_:
			return true


func populate_view():
	if ui.calendar_header_grid == null or ui.calendar_room_grid == null or ui.calendar_body_grid == null:
		return
	rebuild_calendar_indexes()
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


func rebuild_calendar_indexes():
	calendar_day_index_by_timestamp.clear()
	calendar_room_index_by_number.clear()
	calendar_room_by_number.clear()
	calendar_reservation_segments.clear()
	calendar_segments_by_day_index.clear()
	calendar_stats_segments_by_day_index.clear()
	rebuild_dirty_room_lookup()
	rebuild_detailed_room_lookup()
	for i in range(ui.calendar_days.size()):
		calendar_day_index_by_timestamp[int(ui.calendar_days[i].get("timestamp", 0))] = i
	for i in range(ui.calendar_rooms.size()):
		var room = ui.calendar_rooms[i]
		var room_number = int(room.get("number", 0))
		calendar_room_index_by_number[room_number] = i
		calendar_room_by_number[room_number] = room
	for reservation in ui.reservations:
		if is_rejected_reservation(reservation) or not is_assignment_complete(reservation):
			continue
		var stay = reservation.get("stay", {})
		var arrival_index = get_day_index(int(stay.get("arrival", 0)))
		var departure_index = get_day_index(int(stay.get("departure", 0)))
		if arrival_index < 0 or departure_index < 0:
			continue
		var rooms = get_assigned_room_numbers(reservation)
		if rooms.is_empty():
			continue
		for room_number_raw in rooms:
			var room_number = int(room_number_raw)
			var stats_segment = {
				"reservation": reservation,
				"reservation_id": int(reservation.get("id", -1)),
				"room_number": room_number,
				"arrival_index": arrival_index,
				"departure_index": departure_index
			}
			for stats_day_index in range(max(arrival_index, 0), min(departure_index, ui.calendar_days.size() - 1) + 1):
				if not calendar_stats_segments_by_day_index.has(stats_day_index):
					calendar_stats_segments_by_day_index[stats_day_index] = []
				calendar_stats_segments_by_day_index[stats_day_index].append(stats_segment)
			var room_index = get_room_index(room_number)
			if room_index < 0:
				continue
			var segment = {
				"reservation": reservation,
				"reservation_id": int(reservation.get("id", -1)),
				"room_number": room_number,
				"room_index": room_index,
				"arrival_index": arrival_index,
				"departure_index": departure_index,
				"assigned_count": rooms.size()
			}
			calendar_reservation_segments.append(segment)
			for day_index in range(max(arrival_index, 0), min(departure_index, ui.calendar_days.size() - 1) + 1):
				if not calendar_segments_by_day_index.has(day_index):
					calendar_segments_by_day_index[day_index] = []
				calendar_segments_by_day_index[day_index].append(segment)


func rebuild_dirty_room_lookup():
	dirty_room_lookup.clear()
	if ui == null:
		return
	if "departments_manager" in ui and ui.departments_manager != null and ui.departments_manager.has_method("get_dirty_room_numbers"):
		for room_number in ui.departments_manager.get_dirty_room_numbers():
			dirty_room_lookup[int(room_number)] = true


func rebuild_detailed_room_lookup():
	detailed_room_lookup.clear()
	if ui == null:
		return
	if "rooms_manager" in ui and ui.rooms_manager != null and ui.rooms_manager.has_method("get_detailed_room_numbers"):
		for room_number in ui.rooms_manager.get_detailed_room_numbers():
			detailed_room_lookup[int(room_number)] = true


func get_visible_reservation_segments() -> Array:
	var day_range = get_visible_day_range()
	var room_range = get_visible_room_range()
	if day_range.y < day_range.x or room_range.y < room_range.x:
		return []
	var result = []
	var seen = {}
	for day_index in range(day_range.x, day_range.y + 1):
		for segment in calendar_segments_by_day_index.get(day_index, []):
			var room_index = int(segment.get("room_index", -1))
			if room_index < room_range.x or room_index > room_range.y:
				continue
			if int(segment.get("departure_index", -1)) < day_range.x or int(segment.get("arrival_index", -1)) > day_range.y:
				continue
			var key = str(segment.get("reservation_id", -1)) + "_" + str(segment.get("room_number", 0))
			if seen.has(key):
				continue
			seen[key] = true
			result.append(segment)
	return result

func schedule_viewport_refresh():
	if viewport_refresh_queued:
		return
	viewport_refresh_queued = true
	call_deferred("_refresh_visible_calendar_view")


func _refresh_visible_calendar_view():
	viewport_refresh_queued = false
	if ui == null:
		return
	if ui.calendar_header_grid != null:
		ui.calendar_header_grid.queue_redraw()
	if ui.calendar_room_grid != null:
		ui.calendar_room_grid.queue_redraw()
	if ui.calendar_body_grid != null:
		ui.calendar_body_grid.queue_redraw()
	create_hover_buttons()


func get_visible_day_range(padding: int = VIEWPORT_DAY_PADDING) -> Vector2i:
	if ui == null or ui.calendar_days.is_empty():
		return Vector2i(0, -1)
	var viewport_width = float(ui.calendar_body_scroll.size.x) if ui.calendar_body_scroll != null else 0.0
	if viewport_width <= 0.0:
		return Vector2i(0, ui.calendar_days.size() - 1)
	var scroll_x = float(ui.calendar_body_scroll.scroll_horizontal) if ui.calendar_body_scroll != null else 0.0
	var first = max(int(floor(scroll_x / ui.DAY_WIDTH)) - padding, 0)
	var last = min(int(ceil((scroll_x + viewport_width) / ui.DAY_WIDTH)) + padding, ui.calendar_days.size() - 1)
	return Vector2i(first, last)


func get_visible_room_range(padding: int = VIEWPORT_ROOM_PADDING) -> Vector2i:
	if ui == null or ui.calendar_rooms.is_empty():
		return Vector2i(0, -1)
	var viewport_height = float(ui.calendar_body_scroll.size.y) if ui.calendar_body_scroll != null else 0.0
	if viewport_height <= 0.0:
		return Vector2i(0, ui.calendar_rooms.size() - 1)
	var scroll_y = float(ui.calendar_body_scroll.scroll_vertical) if ui.calendar_body_scroll != null else 0.0
	var first = max(int(floor(scroll_y / ui.ROOM_ROW_HEIGHT)) - padding, 0)
	var last = min(int(ceil((scroll_y + viewport_height) / ui.ROOM_ROW_HEIGHT)) + padding, ui.calendar_rooms.size() - 1)
	return Vector2i(first, last)


func get_visible_body_rect(padding_pixels: float = 96.0) -> Rect2:
	if ui == null or ui.calendar_body_scroll == null:
		return Rect2()
	return Rect2(
		float(ui.calendar_body_scroll.scroll_horizontal) - padding_pixels,
		float(ui.calendar_body_scroll.scroll_vertical) - padding_pixels,
		float(ui.calendar_body_scroll.size.x) + padding_pixels * 2.0,
		float(ui.calendar_body_scroll.size.y) + padding_pixels * 2.0
	)


func is_rect_visible_in_body(rect: Rect2) -> bool:
	var visible_rect = get_visible_body_rect()
	if visible_rect.size.x <= 0.0 or visible_rect.size.y <= 0.0:
		return true
	return rect.intersects(visible_rect)

func create_hover_buttons():
	clear_hover_buttons()
	create_day_header_buttons()
	create_room_hover_buttons()
	create_reservation_hover_buttons()
	create_move_candidate_buttons()
	create_move_cancel_button()


func clear_hover_buttons():
	for container in [ui.calendar_header_grid, ui.calendar_room_grid, ui.calendar_body_grid]:
		if container == null:
			continue
		for child in container.get_children():
			if child.is_in_group("calendar_hover_button"):
				child.queue_free()


func create_day_header_buttons():
	if ui.calendar_header_grid == null:
		return
	var day_range = get_visible_day_range()
	if day_range.y < day_range.x:
		return
	for i in range(day_range.x, day_range.y + 1):
		var day = ui.calendar_days[i]
		var rect = Rect2(i * ui.DAY_WIDTH, 0, ui.DAY_WIDTH, ui.HEADER_HEIGHT)
		var button = create_day_header_button(rect, int(day.get("timestamp", 0)))
		ui.calendar_header_grid.add_child(button)


func create_day_header_button(rect: Rect2, timestamp: int) -> Button:
	var button = Button.new()
	button.position = rect.position
	button.size = rect.size
	button.text = ""
	button.flat = false
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_to_group("calendar_hover_button")
	button.add_theme_stylebox_override("normal", make_room_header_button_style(Color(1, 1, 1, 0)))
	button.add_theme_stylebox_override("hover", make_room_header_button_style(Color(1, 1, 1, 0.42)))
	button.add_theme_stylebox_override("pressed", make_room_header_button_style(Color(0.82, 0.82, 0.82, 0.48)))
	button.add_theme_stylebox_override("focus", make_room_header_button_style(Color(1, 1, 1, 0)))
	button.gui_input.connect(Callable(self, "_on_day_header_button_gui_input").bind(timestamp, button))
	return button


func create_room_hover_buttons():
	if ui.calendar_room_grid == null:
		return
	var room_range = get_visible_room_range()
	if room_range.y < room_range.x:
		return
	for i in range(room_range.x, room_range.y + 1):
		var room = ui.calendar_rooms[i]
		var room_number = int(room.get("number", 0))
		var button = create_room_detail_button(Rect2(0, i * ui.ROOM_ROW_HEIGHT, ui.ROOM_COLUMN_WIDTH, ui.ROOM_ROW_HEIGHT), room_number)
		ui.calendar_room_grid.add_child(button)
		if is_detailed_room(room_number):
			var icon_rect = Rect2(ui.ROOM_COLUMN_WIDTH - 25, i * ui.ROOM_ROW_HEIGHT + 2, 22, ui.ROOM_ROW_HEIGHT - 4)
			ui.calendar_room_grid.add_child(create_room_detailing_icon_button(icon_rect, room_number))


func create_reservation_hover_buttons():
	if ui.calendar_body_grid == null:
		return
	for segment in get_visible_reservation_segments():
		var reservation = segment.get("reservation", {})
		if int(segment.get("reservation_id", -1)) == moving_reservation_id:
			continue
		var rect = get_reservation_rect_from_segment(segment)
		if rect.size.x <= 0 or rect.size.y <= 0:
			continue
		ui.calendar_body_grid.add_child(create_reservation_action_button(rect, int(segment.get("reservation_id", -1)), int(segment.get("room_number", 0))))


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


func create_room_detailing_icon_button(rect: Rect2, room_number: int) -> Button:
	var button = Button.new()
	button.position = rect.position
	button.size = rect.size
	button.text = "★"
	button.flat = false
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_HELP
	button.tooltip_text = get_room_detailing_tooltip(room_number)
	button.add_to_group("calendar_hover_button")
	button.add_theme_font_size_override("font_size", 15)
	button.add_theme_color_override("font_color", Color(0.98, 0.82, 0.16))
	button.add_theme_color_override("font_hover_color", Color(1.0, 0.90, 0.28))
	button.add_theme_color_override("font_pressed_color", Color(0.98, 0.82, 0.16))
	button.add_theme_stylebox_override("normal", make_room_header_button_style(Color(1, 1, 1, 0)))
	button.add_theme_stylebox_override("hover", make_room_header_button_style(Color(1, 1, 1, 0.28)))
	button.add_theme_stylebox_override("pressed", make_room_header_button_style(Color(1, 1, 1, 0.18)))
	button.add_theme_stylebox_override("focus", make_room_header_button_style(Color(1, 1, 1, 0)))
	return button


func get_room_detailing_tooltip(room_number: int) -> String:
	var bonus = 0.0
	if ui != null and ui.rooms_manager != null and ui.rooms_manager.has_method("get_room_detailing_bonus"):
		bonus = float(ui.rooms_manager.get_room_detailing_bonus(room_number))
	if bonus > 0.0:
		return "doladená izba + %.2f k hodnoteniu" % bonus
	return "doladená izba + k hodnoteniu"

func make_room_header_button_style(style_color: Color) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = style_color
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
		if not is_rect_visible_in_body(rect):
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


func create_move_cancel_button():
	if moving_reservation_id <= 0 or ui == null or ui.calendar_body_grid == null:
		return
	var button = Button.new()
	button.text = "zrušiť presun"
	button.custom_minimum_size = Vector2(126, 30)
	button.size = Vector2(126, 30)
	button.position = get_move_cancel_button_position()
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_to_group("calendar_hover_button")
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	ui.apply_button_style(button, CALENDAR_BLUE_DARK, 6)
	button.pressed.connect(Callable(self, "_on_cancel_move_pressed"))
	ui.calendar_body_grid.add_child(button)


func get_move_cancel_button_position() -> Vector2:
	var position = Vector2(8, 8)
	if ui != null and ui.calendar_body_scroll != null:
		position.x = float(ui.calendar_body_scroll.scroll_horizontal) + 8.0
		position.y = float(ui.calendar_body_scroll.scroll_vertical) + 8.0
	return position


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


func _on_day_header_button_gui_input(event: InputEvent, timestamp: int, source_button: Button):
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		source_button.accept_event()
		show_day_detail_popup(timestamp, source_button)


func show_day_detail_popup(timestamp: int, source_button: Button):
	hide_reservation_popups()
	hide_room_detail_popup()
	hide_day_detail_popup()

	day_detail_popup = PopupPanel.new()
	day_detail_popup.name = "DayDetailPopup"
	day_detail_popup.unresizable = true
	day_detail_popup.exclusive = true
	day_detail_popup.min_size = DAY_DETAIL_POPUP_SIZE
	day_detail_popup.add_theme_stylebox_override("panel", make_reservation_popup_style())
	add_child(day_detail_popup)

	var content = VBoxContainer.new()
	content.custom_minimum_size = Vector2(238, 166)
	content.add_theme_constant_override("separation", 6)
	day_detail_popup.add_child(content)

	var stats = get_day_statistics(timestamp)
	var info = Label.new()
	info.text = build_day_statistics_text(timestamp, stats)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_font_size_override("font_size", 12)
	info.add_theme_color_override("font_color", Color(0.96, 0.96, 0.94))
	content.add_child(info)

	var action_button = Button.new()
	action_button.text = "otvoriť hotel" if is_hotel_closed_day(timestamp) else "zatvoriť hotel"
	action_button.custom_minimum_size = Vector2(220, 28)
	ui.apply_button_style(action_button, Color(0.28, 0.18, 0.38) if not is_hotel_closed_day(timestamp) else Color(0.18, 0.34, 0.22), 4)
	action_button.pressed.connect(Callable(self, "_on_hotel_day_action_pressed").bind(timestamp))
	content.add_child(action_button)

	var popup_position = Vector2i(0, 0)
	if source_button != null:
		popup_position = Vector2i(source_button.global_position + Vector2(0, source_button.size.y + 4))
	day_detail_popup.popup(Rect2i(popup_position, DAY_DETAIL_POPUP_SIZE))
	lock_popup_size(day_detail_popup, popup_position, DAY_DETAIL_POPUP_SIZE)


func hide_day_detail_popup():
	if day_detail_popup != null:
		day_detail_popup.queue_free()
		day_detail_popup = null


func build_day_statistics_text(timestamp: int, stats: Dictionary) -> String:
	return "%s\nObsadenosť: %.1f %% (%d/%d izieb)\nVoľné izby: %d\nPríchody izieb: %d\nOdchody izieb: %d\nRaňajky: %d\nVečere: %d" % [
		ui.format_ui_date(timestamp),
		float(stats.get("occupancy_percent", 0.0)),
		int(stats.get("occupied_rooms", 0)),
		int(stats.get("total_rooms", 0)),
		int(stats.get("free_rooms", 0)),
		int(stats.get("arrival_rooms", 0)),
		int(stats.get("departure_rooms", 0)),
		int(stats.get("breakfast", 0)),
		int(stats.get("dinner", 0))
	]


func get_day_statistics(timestamp: int) -> Dictionary:
	var total_rooms = get_unlocked_calendar_rooms().size()
	var occupied_rooms = get_occupied_room_count_for_day(timestamp)
	var arrivals = 0
	var departures = 0
	for segment in get_segments_for_day(timestamp):
		var reservation = segment.get("reservation", {})
		var stay = reservation.get("stay", {})
		if int(stay.get("arrival", 0)) == timestamp:
			arrivals += 1
		if int(stay.get("departure", 0)) == timestamp:
			departures += 1
	var meal_counts = get_day_meal_counts(timestamp)
	var free_rooms = max(total_rooms - occupied_rooms, 0)
	return {
		"total_rooms": total_rooms,
		"occupied_rooms": occupied_rooms,
		"free_rooms": free_rooms,
		"occupancy_percent": (float(occupied_rooms) / float(total_rooms) * 100.0) if total_rooms > 0 else 0.0,
		"arrival_rooms": arrivals,
		"departure_rooms": departures,
		"breakfast": int(meal_counts.get("breakfast", 0)),
		"dinner": int(meal_counts.get("dinner", 0))
	}


func get_occupied_room_count_for_day(timestamp: int) -> int:
	var occupied = {}
	for segment in get_segments_for_day(timestamp):
		occupied[int(segment.get("room_number", 0))] = true
	return occupied.size()


func get_segments_for_day(timestamp: int) -> Array:
	var day_index = get_day_index(timestamp)
	if day_index < 0:
		return []
	return calendar_stats_segments_by_day_index.get(day_index, [])


func get_unlocked_calendar_rooms() -> Array:
	var rooms = get_all_calendar_rooms()
	var result = []
	for room in rooms:
		if bool(room.get("unlocked", false)) and not is_room_closed(room):
			result.append(room)
	return result


func get_day_meal_counts(timestamp: int) -> Dictionary:
	if "departments_manager" in ui and ui.departments_manager != null and ui.departments_manager.has_method("get_meal_counts"):
		return ui.departments_manager.get_meal_counts(timestamp)
	return {"breakfast": 0, "dinner": 0}


func _on_hotel_day_action_pressed(timestamp: int):
	hide_day_detail_popup()
	pending_day_timestamp = timestamp
	pending_day_action = "open" if is_hotel_closed_day(timestamp) else "close"
	var text = "Naozaj chceš otvoriť hotel v tento deň?" if pending_day_action == "open" else "Naozaj chceš zatvoriť hotel v tento deň?"
	show_calendar_confirmation("Hotel", text, Callable(self, "_on_day_action_confirmed"), Callable(self, "_on_day_action_canceled"))


func _on_day_action_confirmed():
	if pending_day_timestamp <= 0 or ui.calendar_manager == null:
		return
	var result = {}
	if pending_day_action == "open" and ui.calendar_manager.has_method("open_hotel_day"):
		result = ui.calendar_manager.open_hotel_day(pending_day_timestamp)
	elif pending_day_action == "close" and ui.calendar_manager.has_method("close_hotel_day"):
		result = ui.calendar_manager.close_hotel_day(pending_day_timestamp, get_all_calendar_rooms(), ui.reservations)
	if bool(result.get("ok", false)):
		ui.request_refresh_all_views()
	else:
		show_day_action_error(str(result.get("message", "Akcia sa nepodarila.")))
	pending_day_action = ""
	pending_day_timestamp = 0


func _on_day_action_canceled():
	pending_day_action = ""
	pending_day_timestamp = 0


func show_day_action_error(message: String):
	if day_action_error_dialog == null:
		day_action_error_dialog = AcceptDialog.new()
		day_action_error_dialog.name = "HotelDayActionError"
		day_action_error_dialog.title = "Hotel"
		day_action_error_dialog.ok_button_text = "OK"
		day_action_error_dialog.exclusive = true
		add_child(day_action_error_dialog)
		apply_calendar_warning_dialog_style(day_action_error_dialog)
	day_action_error_dialog.dialog_text = message
	day_action_error_dialog.popup_centered()


func show_reservation_info_popup(reservation_id: int, room_number: int, source_button: Button):
	var reservation = find_reservation_by_id(reservation_id)
	if reservation.is_empty():
		return
	hide_reservation_popups()
	hide_day_detail_popup()

	var assigned_rooms = get_assigned_room_numbers(reservation)
	var room = get_room_by_number(room_number)
	reservation_info_popup = PopupPanel.new()
	reservation_info_popup.name = "ReservationInfoPopup"
	reservation_info_popup.unresizable = true
	reservation_info_popup.exclusive = true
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
	var reservation = find_reservation_by_id(reservation_id)
	if reservation.is_empty() or not can_change_room_assignment(reservation):
		return
	hide_reservation_popups()
	hide_day_detail_popup()

	reservation_actions_popup = PopupPanel.new()
	reservation_actions_popup.name = "ReservationActionsPopup"
	reservation_actions_popup.unresizable = true
	reservation_actions_popup.exclusive = true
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


func make_calendar_confirmation_style() -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.06, 0.09, 0.99)
	style.border_color = CALENDAR_BLUE
	style.set_border_width_all(2)
	style.set_corner_radius_all(7)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	style.shadow_size = 10
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 14
	style.content_margin_bottom = 12
	return style


func make_calendar_warning_dialog_style() -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.035, 0.04, 0.97)
	style.border_color = CALENDAR_WARNING_RED
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	return style


func make_calendar_warning_button_style(bg: Color) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = CALENDAR_WARNING_RED
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


func apply_calendar_warning_dialog_style(dialog: Window):
	dialog.add_theme_stylebox_override("panel", make_calendar_warning_dialog_style())
	dialog.add_theme_color_override("font_color", Color.WHITE)
	dialog.add_theme_color_override("title_color", Color.WHITE)
	if dialog.has_method("get_ok_button"):
		var ok_button = dialog.call("get_ok_button")
		if ok_button is Button:
			ok_button.add_theme_stylebox_override("normal", make_calendar_warning_button_style(Color(0.09, 0.12, 0.13)))
			ok_button.add_theme_stylebox_override("hover", make_calendar_warning_button_style(Color(0.14, 0.17, 0.18)))
			ok_button.add_theme_stylebox_override("pressed", make_calendar_warning_button_style(Color(0.06, 0.08, 0.09)))
			ok_button.add_theme_stylebox_override("focus", make_calendar_warning_button_style(Color(0.14, 0.17, 0.18)))
			ok_button.add_theme_color_override("font_color", Color.WHITE)
			ok_button.add_theme_color_override("font_hover_color", Color.WHITE)
			ok_button.add_theme_color_override("font_pressed_color", Color.WHITE)


func show_calendar_confirmation(title_text: String, message: String, confirm_callback: Callable, cancel_callback: Callable = Callable(), warning = false):
	hide_calendar_confirmation()
	calendar_confirmation_popup = PopupPanel.new()
	calendar_confirmation_popup.name = "CalendarConfirmationPopup"
	calendar_confirmation_popup.unresizable = true
	calendar_confirmation_popup.exclusive = true
	calendar_confirmation_popup.add_theme_stylebox_override("panel", make_calendar_warning_dialog_style() if bool(warning) else make_calendar_confirmation_style())
	add_child(calendar_confirmation_popup)

	var content = VBoxContainer.new()
	content.custom_minimum_size = Vector2(430, 0)
	content.add_theme_constant_override("separation", 12)
	calendar_confirmation_popup.add_child(content)

	var title = Label.new()
	title.text = title_text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color.WHITE)
	content.add_child(title)

	var label = Label.new()
	label.text = message
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color.WHITE)
	content.add_child(label)

	var buttons = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	content.add_child(buttons)

	var yes_button = Button.new()
	yes_button.text = "ÁNO"
	yes_button.custom_minimum_size = Vector2(120, 32)
	apply_calendar_confirmation_button_style(yes_button, true, bool(warning))
	yes_button.pressed.connect(func():
		hide_calendar_confirmation()
		confirm_callback.call()
	)
	buttons.add_child(yes_button)

	var no_button = Button.new()
	no_button.text = "NIE"
	no_button.custom_minimum_size = Vector2(120, 32)
	apply_calendar_confirmation_button_style(no_button, false, bool(warning))
	no_button.pressed.connect(func():
		hide_calendar_confirmation()
		if cancel_callback.is_valid():
			cancel_callback.call()
	)
	buttons.add_child(no_button)

	calendar_confirmation_popup.popup_centered(CALENDAR_CONFIRM_POPUP_SIZE)
	calendar_confirmation_popup.size = CALENDAR_CONFIRM_POPUP_SIZE
	calendar_confirmation_popup.call_deferred("set_size", CALENDAR_CONFIRM_POPUP_SIZE)
	if ui != null and ui.has_method("guard_modal_popup"):
		ui.guard_modal_popup(calendar_confirmation_popup)


func apply_calendar_confirmation_button_style(button: Button, primary: bool, warning = false):
	var normal = StyleBoxFlat.new()
	normal.bg_color = (CALENDAR_WARNING_RED if primary else Color(0.13, 0.06, 0.06)) if bool(warning) else (CALENDAR_BLUE if primary else CALENDAR_BLUE_DARK)
	normal.border_color = CALENDAR_WARNING_RED.lightened(0.20) if bool(warning) else CALENDAR_BLUE_SOFT
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(6)
	var hover = normal.duplicate()
	hover.bg_color = normal.bg_color.lightened(0.10)
	var pressed = normal.duplicate()
	pressed.bg_color = normal.bg_color.darkened(0.10)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", normal)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)


func hide_calendar_confirmation():
	if calendar_confirmation_popup != null:
		if ui != null and ui.has_method("allow_modal_popup_close"):
			ui.allow_modal_popup_close(calendar_confirmation_popup)
		calendar_confirmation_popup.queue_free()
		calendar_confirmation_popup = null


func has_blocking_popup_open() -> bool:
	if moving_reservation_id >= 0:
		return true
	for popup in [
		reservation_info_popup,
		reservation_actions_popup,
		room_detail_popup,
		day_detail_popup,
		calendar_confirmation_popup,
		day_action_error_dialog
	]:
		if is_popup_open(popup):
			return true
	return false


func is_popup_open(popup) -> bool:
	return popup != null and is_instance_valid(popup) and bool(popup.visible)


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
	hide_day_detail_popup()
	hide_room_detail_popup()
	if is_room_locked(room):
		show_room_action_confirmation(room_number, "unlock", build_room_action_confirmation(room, "unlock"))
		return

	room_detail_popup = PopupPanel.new()
	room_detail_popup.name = "RoomDetailPopup"
	room_detail_popup.unresizable = true
	room_detail_popup.exclusive = true
	room_detail_popup.min_size = ROOM_DETAIL_POPUP_SIZE
	room_detail_popup.add_theme_stylebox_override("panel", make_reservation_popup_style())
	add_child(room_detail_popup)

	var content = VBoxContainer.new()
	content.custom_minimum_size = Vector2(442, 268)
	content.add_theme_constant_override("separation", 6)
	room_detail_popup.add_child(content)

	var title = Label.new()
	title.text = "Izba " + str(room_number) + " - " + format_room_type_detail(room) + " " + str(room.get("category", "standard")) + " " + str(room.get("level", 1))
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(0.96, 0.96, 0.94))
	content.add_child(title)

	add_room_upgrade_row(content, room)
	add_room_detail_row(content, "Poschodie", str(room.get("floor", "?")))
	add_room_detail_row(content, "Kapacita", str(room.get("capacity", "?")) + " osoby")
	add_room_bed_row(content, room)
	add_room_bathroom_row(content, room)
	add_room_technical_row(content, room)
	add_room_detail_row(content, "Výhľad", format_view_text(room))
	add_room_detail_row(content, "Cena", format_finance_money(float(room.get("base_price_per_night", 0.0))) + " / noc")

	var popup_position = Vector2i(0, 0)
	if source_button != null:
		popup_position = Vector2i(source_button.global_position + Vector2(source_button.size.x + 4, 0))
	room_detail_popup.popup(Rect2i(popup_position, ROOM_DETAIL_POPUP_SIZE))
	lock_popup_size(room_detail_popup, popup_position, ROOM_DETAIL_POPUP_SIZE)


func reopen_room_detail_popup(room_number: int, popup_position: Vector2i):
	var room = get_room_by_number(room_number)
	if room.is_empty():
		hide_room_detail_popup()
		return
	hide_room_detail_popup()
	room_detail_popup = PopupPanel.new()
	room_detail_popup.name = "RoomDetailPopup"
	room_detail_popup.unresizable = true
	room_detail_popup.exclusive = true
	room_detail_popup.min_size = ROOM_DETAIL_POPUP_SIZE
	room_detail_popup.add_theme_stylebox_override("panel", make_reservation_popup_style())
	add_child(room_detail_popup)

	var content = VBoxContainer.new()
	content.custom_minimum_size = Vector2(442, 268)
	content.add_theme_constant_override("separation", 6)
	room_detail_popup.add_child(content)

	var title = Label.new()
	title.text = "Izba " + str(room_number) + " - " + format_room_type_detail(room) + " " + str(room.get("category", "standard")) + " " + str(room.get("level", 1))
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(0.96, 0.96, 0.94))
	content.add_child(title)

	add_room_upgrade_row(content, room)
	add_room_detail_row(content, "Poschodie", str(room.get("floor", "?")))
	add_room_detail_row(content, "Kapacita", str(room.get("capacity", "?")) + " osoby")
	add_room_bed_row(content, room)
	add_room_bathroom_row(content, room)
	add_room_technical_row(content, room)
	add_room_detail_row(content, "Výhľad", format_view_text(room))
	add_room_detail_row(content, "Cena", format_finance_money(float(room.get("base_price_per_night", 0.0))) + " / noc")

	room_detail_popup.popup(Rect2i(popup_position, ROOM_DETAIL_POPUP_SIZE))
	lock_popup_size(room_detail_popup, popup_position, ROOM_DETAIL_POPUP_SIZE)


func add_room_upgrade_row(parent: Node, room: Dictionary):
	var finance = get_finance_manager()
	var room_number = int(room.get("number", 0))
	var upgrade_label = get_next_room_level_label(room)
	var row = create_room_detail_row_base("Vylepšenie", upgrade_label if upgrade_label != "" else "max")
	parent.add_child(row)
	if finance == null:
		return
	if finance.has_method("is_room_max_level") and bool(finance.is_room_max_level(room)):
		return
	var cost = get_room_upgrade_cost(room_number)
	var button = create_room_popup_button("vylepšiť " + format_finance_money(cost))
	button.disabled = finance.current_balance < cost or not can_upgrade_room_level(room)
	var block_reason = get_room_upgrade_block_reason(room)
	if block_reason != "":
		button.tooltip_text = block_reason
	button.pressed.connect(Callable(self, "execute_room_action").bind(room_number, "level"))
	row.add_child(button)


func add_room_bed_row(parent: Node, room: Dictionary):
	var label = format_bed_detail(room)
	var row = create_room_detail_row_base("Lôžko", label)
	parent.add_child(row)
	var finance = get_finance_manager()
	if finance == null or not can_change_bed(room):
		return
	var room_number = int(room.get("number", 0))
	var cost = get_room_change_cost(room_number, "bed")
	var button = create_room_popup_button("zmeniť " + format_finance_money(cost))
	button.disabled = finance.current_balance < cost
	button.pressed.connect(Callable(self, "execute_room_action").bind(room_number, "bed"))
	row.add_child(button)


func add_room_bathroom_row(parent: Node, room: Dictionary):
	var row = create_room_detail_row_base("Kúpeľňa", format_bathroom_detail(str(room.get("bathroom", "unknown"))))
	parent.add_child(row)
	var finance = get_finance_manager()
	if finance == null:
		return
	var room_number = int(room.get("number", 0))
	var cost = get_room_change_cost(room_number, "bathroom")
	var button = create_room_popup_button("zmeniť " + format_finance_money(cost))
	button.disabled = finance.current_balance < cost
	button.pressed.connect(Callable(self, "execute_room_action").bind(room_number, "bathroom"))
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
		add_room_row_note(row, "✅ ok")
		return
	var button = create_room_popup_button("opraviť " + format_finance_money(cost))
	button.disabled = finance.current_balance < cost
	button.pressed.connect(Callable(self, "show_room_action_confirmation").bind(room_number, "repair", build_room_action_confirmation(room, "repair")))
	row.add_child(button)


func add_room_detail_row(parent: Node, label_text: String, value_text: String):
	parent.add_child(create_room_detail_row_base(label_text, value_text))


func create_room_detail_row_base(label_text: String, value_text: String, row_height: float = 24.0) -> HBoxContainer:
	var row = HBoxContainer.new()
	row.custom_minimum_size = Vector2(442, row_height)
	row.add_theme_constant_override("separation", 8)
	var label = Label.new()
	label.text = label_text + ":"
	label.custom_minimum_size = Vector2(104, row_height)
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
	show_calendar_confirmation("Upraviť izbu", text, Callable(self, "_on_room_action_confirmed"), Callable(self, "reset_pending_room_action"))


func _on_room_action_confirmed():
	execute_room_action(pending_room_number, pending_room_action)


func execute_room_action(room_number: int, action: String):
	var finance = get_finance_manager()
	if finance == null or room_number <= 0:
		reset_pending_room_action()
		return
	var success = false
	match action:
		"unlock":
			if finance.has_method("buy_room_unlock"):
				var room = get_room_by_number(room_number)
				success = bool(finance.buy_room_unlock(room_number, str(room.get("bathroom", "shower")), bool(room.get("double_bed", false))))
		"level":
			if finance.has_method("buy_room_level_upgrade"):
				success = bool(finance.buy_room_level_upgrade(room_number))
		"bathroom":
			if finance.has_method("buy_bathroom_change"):
				success = bool(finance.buy_bathroom_change(room_number))
		"bed":
			if finance.has_method("buy_bed_change"):
				success = bool(finance.buy_bed_change(room_number))
		"repair":
			if finance.has_method("buy_room_repair"):
				success = bool(finance.buy_room_repair(room_number))
	if success:
		if ["level", "bathroom", "bed"].has(action):
			var popup_position = Vector2i(0, 0)
			if room_detail_popup != null:
				popup_position = Vector2i(room_detail_popup.position)
			reopen_room_detail_popup(room_number, popup_position)
		else:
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
	if reservation.is_empty() or not can_change_room_assignment(reservation):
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
	hide_calendar_confirmation()
	if ui != null and ui.calendar_body_grid != null:
		ui.calendar_body_grid.queue_redraw()
		create_hover_buttons()


func _on_cancel_move_pressed():
	cancel_move_mode()


func _on_move_candidate_pressed(reservation_id: int, from_room: int, to_room: int):
	pending_move_to_room = to_room
	moving_reservation_id = reservation_id
	moving_from_room = from_room
	var warning_text = get_move_room_warning_text(reservation_id, from_room, to_room)
	var text = warning_text if warning_text != "" else "Naozaj chceš presunúť?"
	show_calendar_confirmation("Presunúť rezerváciu", text, Callable(self, "_on_move_reservation_confirmed"), Callable(self, "_on_move_reservation_canceled"))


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
		var changed_reservation_id = moving_reservation_id
		moving_reservation_id = -1
		moving_from_room = -1
		pending_move_to_room = -1
		if ui.has_method("refresh_after_reservation_assignment_changed"):
			ui.refresh_after_reservation_assignment_changed(changed_reservation_id)
		else:
			ui.populate_calendar_view()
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
	var reservation = find_reservation_by_id(reservation_id)
	if reservation.is_empty() or not can_change_room_assignment(reservation):
		return
	pending_reject_reservation_id = reservation_id
	var warning = false
	var text = "Naozaj chceš odmietnuť túto rezerváciu?"
	if ui.assignment_manager != null and ui.assignment_manager.has_method("requires_confirmed_rejection_warning") and bool(ui.assignment_manager.requires_confirmed_rejection_warning(reservation_id)):
		warning = true
		if ui.assignment_manager.has_method("get_confirmed_rejection_warning_text"):
			text = str(ui.assignment_manager.get_confirmed_rejection_warning_text(reservation_id))
		else:
			text = "Naozaj chceš odmietnuť túto potvrdenú rezerváciu?\nHostia môžu zanechať negatívne hodnotenie."
	show_calendar_confirmation("Odmietnuť rezerváciu", text, Callable(self, "_on_reject_reservation_confirmed"), Callable(self, "_on_reject_reservation_canceled"), warning)


func _on_reject_reservation_confirmed():
	if pending_reject_reservation_id <= 0:
		return
	if ui.assignment_manager == null or not ui.assignment_manager.has_method("apply_room_choice"):
		push_error("ui kalendár: PriradovanieRezervacii manager sa nenašiel")
		return
	var result = ui.assignment_manager.apply_room_choice(pending_reject_reservation_id, "reject", 0)
	if bool(result.get("ok", false)):
		print("ui kalendár: ", str(result.get("message", "rezervácia odmietnutá")))
		if ui.has_method("refresh_after_reservation_assignment_changed"):
			ui.refresh_after_reservation_assignment_changed(pending_reject_reservation_id)
		else:
			ui.populate_calendar_view()
	else:
		push_warning(str(result.get("message", "Rezerváciu sa nepodarilo odmietnuť.")))
	pending_reject_reservation_id = -1


func _on_reject_reservation_canceled():
	pending_reject_reservation_id = -1


func draw_header(canvas: Control):
	var font = canvas.get_theme_font("font", "Label")
	var day_range = get_visible_day_range()
	if day_range.y < day_range.x:
		return
	for i in range(day_range.x, day_range.y + 1):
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
	var room_range = get_visible_room_range()
	if room_range.y < room_range.x:
		return
	for i in range(room_range.x, room_range.y + 1):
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
			var room_number = int(room.get("number", 0))
			draw_text_in_rect(canvas, font, str(room_number), rect, HORIZONTAL_ALIGNMENT_CENTER, 13, Color.BLACK)
			if is_detailed_room(room_number):
				draw_room_detailing_icon(canvas, Rect2(ui.ROOM_COLUMN_WIDTH - 24, y + 2, 20, ui.ROOM_ROW_HEIGHT - 4))


func draw_room_detailing_icon(canvas: Control, rect: Rect2):
	var font = canvas.get_theme_font("font", "Label")
	draw_text_in_rect(canvas, font, "★", rect, HORIZONTAL_ALIGNMENT_CENTER, 15, Color(0.98, 0.82, 0.16))


func get_room_header_background(room: Dictionary) -> Color:
	if is_room_locked(room):
		return Color(0.72, 0.72, 0.72)
	if is_room_closed(room):
		return Color(1.0, 0.70, 0.68)
	if is_room_technical_warning(room):
		return Color(1.0, 0.55, 0.52)
	if is_dirty_housekeeping_room(int(room.get("number", 0))):
		return Color(1.0, 0.94, 0.58)
	return Color(0.90, 0.90, 0.90)


func is_room_closed(room: Dictionary) -> bool:
	if ui != null and ui.rooms_manager != null and ui.rooms_manager.has_method("is_room_closed"):
		return bool(ui.rooms_manager.is_room_closed(room))
	return bool(room.get("closed", false)) or float(room.get("technical_condition", 100.0)) <= 0.0


func is_room_technical_warning(room: Dictionary) -> bool:
	return float(room.get("technical_condition", 100.0)) <= 10.0


func draw_lock_icon(canvas: Control, rect: Rect2):
	var stroke = Color(0.10, 0.10, 0.10)
	var body = Rect2(rect.position.x + 2, rect.position.y + 7, rect.size.x - 4, rect.size.y - 7)
	canvas.draw_rect(body, stroke, false, 2.0)
	canvas.draw_line(Vector2(rect.position.x + 4, rect.position.y + 8), Vector2(rect.position.x + 4, rect.position.y + 5), stroke, 2.0)
	canvas.draw_line(Vector2(rect.position.x + rect.size.x - 4, rect.position.y + 8), Vector2(rect.position.x + rect.size.x - 4, rect.position.y + 5), stroke, 2.0)
	canvas.draw_line(Vector2(rect.position.x + 4, rect.position.y + 5), Vector2(rect.position.x + rect.size.x - 4, rect.position.y + 5), stroke, 2.0)


func is_dirty_housekeeping_room(room_number: int) -> bool:
	return dirty_room_lookup.has(room_number)


func is_detailed_room(room_number: int) -> bool:
	return detailed_room_lookup.has(room_number)


func draw_body(canvas: Control):
	var height = ui.calendar_rooms.size() * ui.ROOM_ROW_HEIGHT
	var width = ui.calendar_days.size() * ui.DAY_WIDTH
	var day_range = get_visible_day_range()
	var room_range = get_visible_room_range()
	if day_range.y < day_range.x or room_range.y < room_range.x:
		return
	for i in range(day_range.x, day_range.y + 1):
		var day = ui.calendar_days[i]
		var x = i * ui.DAY_WIDTH
		for row in range(room_range.x, room_range.y + 1):
			if is_room_locked(ui.calendar_rooms[row]):
				continue
			var y = row * ui.ROOM_ROW_HEIGHT
			canvas.draw_rect(Rect2(x, y, ui.DAY_WIDTH, ui.ROOM_ROW_HEIGHT), get_day_background(day), true)
		canvas.draw_line(Vector2(x + ui.DAY_HALF_WIDTH, 0), Vector2(x + ui.DAY_HALF_WIDTH, height), Color(0.78, 0.78, 0.78), 1.0)
		canvas.draw_line(Vector2(x + ui.DAY_WIDTH, 0), Vector2(x + ui.DAY_WIDTH, height), Color(0.48, 0.48, 0.48), 1.0)
		if is_first_day_of_month(day):
			canvas.draw_line(Vector2(x, 0), Vector2(x, height), Color.BLACK, 3.0)
	for row in range(room_range.x, room_range.y + 2):
		var y = row * ui.ROOM_ROW_HEIGHT
		canvas.draw_line(Vector2(0, y), Vector2(width, y), Color(0.35, 0.35, 0.35), 1.0)
	draw_hotel_closures(canvas)
	draw_reservations(canvas)


func draw_hotel_closures(canvas: Control):
	if ui.calendar_manager == null or not ui.calendar_manager.has_method("is_hotel_closed_day"):
		return
	var day_range = get_visible_day_range()
	var room_range = get_visible_room_range()
	if day_range.y < day_range.x or room_range.y < room_range.x:
		return
	for day_index in range(day_range.x, day_range.y + 1):
		var day = ui.calendar_days[day_index]
		var timestamp = int(day.get("timestamp", 0))
		if not bool(ui.calendar_manager.is_hotel_closed_day(timestamp)):
			continue
		for room_index in range(room_range.x, room_range.y + 1):
			var room = ui.calendar_rooms[room_index]
			if is_room_locked(room) or is_room_closed(room):
				continue
			draw_hotel_closure(canvas, timestamp, int(room.get("number", 0)))


func draw_hotel_closure(canvas: Control, timestamp: int, room_number: int):
	var room_index = get_room_index(room_number)
	var day_index = get_day_index(timestamp)
	if room_index < 0 or day_index < 0:
		return
	var start_x = day_index * ui.DAY_WIDTH + ui.DAY_HALF_WIDTH
	var end_x = start_x + ui.DAY_WIDTH
	var y = room_index * ui.ROOM_ROW_HEIGHT + ui.RESERVATION_VERTICAL_PADDING
	var rect = Rect2(start_x + 1, y, end_x - start_x - 2, ui.ROOM_ROW_HEIGHT - ui.RESERVATION_VERTICAL_PADDING * 2)
	canvas.draw_rect(rect, Color(0.68, 0.46, 0.92), true)
	canvas.draw_rect(rect, Color(0.24, 0.10, 0.36), false, 1.0)


func draw_reservations(canvas: Control):
	var font = canvas.get_theme_font("font", "Label")
	for segment in get_visible_reservation_segments():
		var reservation = segment.get("reservation", {})
		var rect = get_reservation_rect_from_segment(segment)
		if rect.size.x <= 0 or rect.size.y <= 0:
			continue
		draw_reservation_at_rect(canvas, font, reservation, int(segment.get("room_number", 0)), int(segment.get("assigned_count", 1)), rect)


func get_reservation_rect(reservation: Dictionary, room_number: int) -> Rect2:
	var room_index = get_room_index(room_number)
	var arrival_index = get_day_index(int(reservation["stay"]["arrival"]))
	var departure_index = get_day_index(int(reservation["stay"]["departure"]))
	return get_reservation_rect_from_indexes(room_index, arrival_index, departure_index)


func get_reservation_rect_from_segment(segment: Dictionary) -> Rect2:
	return get_reservation_rect_from_indexes(int(segment.get("room_index", -1)), int(segment.get("arrival_index", -1)), int(segment.get("departure_index", -1)))


func get_reservation_rect_from_indexes(room_index: int, arrival_index: int, departure_index: int) -> Rect2:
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
	draw_reservation_at_rect(canvas, font, reservation, room_number, assigned_count, rect)


func draw_reservation_at_rect(canvas: Control, font: Font, reservation: Dictionary, room_number: int, assigned_count: int, rect: Rect2):
	canvas.draw_rect(rect, get_reservation_color(reservation, room_number, assigned_count), true)
	canvas.draw_rect(rect, Color.BLACK, false, 1.0)
	var count_text = str(get_room_guest_count(reservation, room_number))
	var count_width = 18.0
	var name_rect = Rect2(rect.position.x + 4, rect.position.y, max(rect.size.x - count_width - 8, 0), rect.size.y)
	var count_rect = Rect2(rect.position.x + rect.size.x - count_width - 4, rect.position.y, count_width, rect.size.y)
	draw_text_in_rect(canvas, font, ui.get_guest_name(reservation), name_rect, HORIZONTAL_ALIGNMENT_LEFT, 12, Color.BLACK)
	draw_text_in_rect(canvas, font, count_text, count_rect, HORIZONTAL_ALIGNMENT_RIGHT, 12, Color.BLACK)


func draw_text_in_rect(canvas: Control, font: Font, text: String, rect: Rect2, alignment: HorizontalAlignment, font_size: int, font_color: Color):
	if rect.size.x <= 2:
		return
	var fitted = fit_text_to_width(font, text, rect.size.x, font_size)
	var text_size = font.get_string_size(fitted, alignment, rect.size.x, font_size)
	var baseline_y = rect.position.y + (rect.size.y + text_size.y) / 2.0 - 2.0
	canvas.draw_string(font, Vector2(rect.position.x, baseline_y), fitted, alignment, rect.size.x, font_size, font_color)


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
	if calendar_day_index_by_timestamp.has(timestamp):
		return int(calendar_day_index_by_timestamp[timestamp])
	if ui.calendar_manager != null and ui.calendar_manager.has_method("get_day_index"):
		return int(ui.calendar_manager.get_day_index(timestamp))
	for i in range(ui.calendar_days.size()):
		if int(ui.calendar_days[i]["timestamp"]) == timestamp:
			return i
	return -1


func get_day_occupancy_slots(timestamp: int) -> Array:
	return [
		get_slot_key(timestamp, "doobeda"),
		get_slot_key(timestamp, "poobede")
	]


func get_reservation_slots_for_calendar(reservation: Dictionary) -> Array:
	var stay = reservation.get("stay", {})
	var arrival = int(stay.get("arrival", 0))
	var departure = int(stay.get("departure", 0))
	var slots = []
	var current = arrival
	while current <= departure:
		if current == arrival:
			slots.append(get_slot_key(current, "poobede"))
		elif current == departure:
			slots.append(get_slot_key(current, "doobeda"))
		else:
			slots.append(get_slot_key(current, "doobeda"))
			slots.append(get_slot_key(current, "poobede"))
		current += 86400
	return slots


func get_slot_key(timestamp: int, slot: String) -> String:
	return str(timestamp) + "_" + slot


func slots_overlap(a: Array, b: Array) -> bool:
	for slot in a:
		if b.has(slot):
			return true
	return false


func get_room_index(room_number: int) -> int:
	if calendar_room_index_by_number.has(room_number):
		return int(calendar_room_index_by_number[room_number])
	if ui.calendar_manager != null and ui.calendar_manager.has_method("get_room_index"):
		return int(ui.calendar_manager.get_room_index(room_number))
	for i in range(ui.calendar_rooms.size()):
		if int(ui.calendar_rooms[i]["number"]) == room_number:
			return i
	return -1


func get_room_by_number(room_number: int) -> Dictionary:
	if calendar_room_by_number.has(room_number):
		return calendar_room_by_number[room_number]
	if ui.rooms_manager != null and ui.rooms_manager.has_method("get_room_by_number"):
		return ui.rooms_manager.get_room_by_number(room_number)
	if ui.calendar_manager != null and ui.calendar_manager.has_method("get_room_by_number"):
		return ui.calendar_manager.get_room_by_number(room_number)
	for room in ui.calendar_rooms:
		if int(room["number"]) == room_number:
			return room
	return {}


func get_all_calendar_rooms() -> Array:
	if ui.rooms_manager != null and ui.rooms_manager.has_method("get_calendar_rooms"):
		return ui.rooms_manager.get_calendar_rooms()
	return ui.calendar_rooms.duplicate(true)


func is_hotel_closed_day(timestamp: int) -> bool:
	return ui.calendar_manager != null and ui.calendar_manager.has_method("is_hotel_closed_day") and bool(ui.calendar_manager.is_hotel_closed_day(timestamp))


func is_room_locked(room: Dictionary) -> bool:
	return not bool(room.get("unlocked", true))


func get_finance_manager():
	if ui != null and ui.finance_content != null:
		return ui.finance_content
	return null


func get_room_upgrade_cost(room_number: int = 0) -> float:
	var finance = get_finance_manager()
	if finance != null and finance.has_method("get_room_upgrade_cost"):
		return float(finance.get_room_upgrade_cost(room_number))
	return 0.0


func get_room_unlock_cost(room_number: int = 0) -> float:
	var finance = get_finance_manager()
	if finance != null and finance.has_method("get_room_unlock_cost"):
		return float(finance.get_room_unlock_cost(room_number))
	return 0.0


func get_room_change_cost(room_number: int = 0, change_type: String = "bathroom") -> float:
	var finance = get_finance_manager()
	if finance != null and finance.has_method("get_room_change_cost"):
		return float(finance.get_room_change_cost(room_number, change_type))
	return 0.0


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
			return "Naozaj chceš vylepšiť izbu %d na %s za %s?" % [room_number, get_next_room_level_label(room), format_finance_money(get_room_upgrade_cost(room_number))]
		"bathroom":
			return "Naozaj chceš zmeniť kúpeľňu izby %d na %s za %s?" % [room_number, get_opposite_bathroom_label(room), format_finance_money(get_room_change_cost(room_number, "bathroom"))]
		"bed":
			return "Naozaj chceš zmeniť lôžko izby %d na %s za %s?" % [room_number, get_opposite_bed_label(room), format_finance_money(get_room_change_cost(room_number, "bed"))]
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
		"double_bed", "floor", "mountain_view", "bathroom", "specific_room":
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


func format_room_type_detail(room: Dictionary) -> String:
	var room_type = str(room.get("type", "double"))
	match room_type:
		"single":
			return "🛏️ " + format_room_type(room_type)
		"double":
			return "🛏️🛏️ " + format_room_type(room_type)
		"triple":
			return "🛏️🛏️🛏️ " + format_room_type(room_type)
		"suite":
			return "🛋️ suite"
		"apartment":
			return "🏠 apartmán"
		_:
			return format_room_type(room_type)


func format_bathroom(value: String) -> String:
	match value:
		"bathtub":
			return "vaňa"
		"shower":
			return "sprcha"
		_:
			return value


func format_bathroom_detail(value: String) -> String:
	match value:
		"bathtub":
			return "🛁 vaňa"
		"shower":
			return "🚿 sprcha"
		_:
			return format_bathroom(value)


func format_bed_detail(room: Dictionary) -> String:
	if str(room.get("type", "")) == "single":
		return "jedno lôžko"
	if bool(room.get("double_bed", false)):
		return "manželská posteľ"
	return "oddelené lôžka"


func format_view_text(room: Dictionary) -> String:
	return "🏔️ hory" if bool(room.get("mountain_view", false)) else "🌄 dolina"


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


func can_change_room_assignment(reservation: Dictionary) -> bool:
	if ui.assignment_manager != null and ui.assignment_manager.has_method("can_change_room_assignment"):
		return bool(ui.assignment_manager.can_change_room_assignment(reservation))
	return int(reservation.get("stay", {}).get("arrival", 0)) > Datum.get_timestamp()


func get_assigned_room_numbers(reservation: Dictionary) -> Array:
	if ui.assignment_manager != null and ui.assignment_manager.has_method("get_assigned_room_numbers"):
		return ui.assignment_manager.get_assigned_room_numbers(reservation)
	return []


func is_requirement_fulfilled_by_any_room(requirement: Dictionary, room_numbers: Array) -> bool:
	if ui.assignment_manager != null and ui.assignment_manager.has_method("is_requirement_fulfilled_by_any_room"):
		return bool(ui.assignment_manager.is_requirement_fulfilled_by_any_room(requirement, room_numbers))
	return false
