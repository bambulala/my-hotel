extends Node

var ui
var confirmed_rejection_popup: PopupPanel
var pending_confirmed_rejection_id = -1

const RESERVATION_ROW_HEIGHT = 30
const RESERVATION_HEADER_HEIGHT = 30
const RESERVATION_ROW_BORDER = Color(0.50, 0.72, 0.94)
const RESERVATION_NEW_BORDER = Color(0.45, 0.72, 1.0)
const ROOM_SELECTOR_BORDER = Color(0.45, 0.72, 1.0)
const ROOM_SELECTOR_BG = Color(0.06, 0.08, 0.10, 0.98)
const CONFIRMED_REJECTION_RED = Color(0.92, 0.22, 0.22)
const CONFIRMED_REJECTION_POPUP_SIZE = Vector2i(470, 178)
const RESERVATION_GRID_V_SEPARATION = 3
const RESERVATION_VIEW_PADDING = 180.0
const RESERVATION_TABLE_CELL_ALPHA = 0.72

var viewport_refresh_queued = false
var rendered_reservation_rows = {}


func setup(owner):
	ui = owner


func populate_view():
	rendered_reservation_rows.clear()
	ui.clear_container(ui.reservations_grid)
	ensure_header()
	ui.reservations_grid.columns = ui.RESERVATION_COLUMNS
	ui.reservations_grid.add_theme_constant_override("h_separation", 0)
	ui.reservations_grid.add_theme_constant_override("v_separation", RESERVATION_GRID_V_SEPARATION)
	var widths = ui.RESERVATION_COLUMN_WIDTHS
	var entries = build_reservation_entries()
	var visible = get_visible_entry_window(entries)
	add_spacer_row(widths, float(visible.get("top_height", 0.0)))
	for i in range(int(visible.get("start", 0)), int(visible.get("end", 0))):
		var entry = entries[i]
		if str(entry.get("type", "")) == "separator":
			add_separator(widths)
		else:
			add_reservation_row(entry.get("reservation", {}), widths)
	add_spacer_row(widths, float(visible.get("bottom_height", 0.0)))
	print("ui debug: rezervácie view naplnený, riadky: ", entries.size(), ", vykreslené: ", max(int(visible.get("end", 0)) - int(visible.get("start", 0)), 0))


func schedule_viewport_refresh():
	if viewport_refresh_queued:
		return
	viewport_refresh_queued = true
	call_deferred("_refresh_visible_reservation_view")


func _refresh_visible_reservation_view():
	viewport_refresh_queued = false
	populate_view()


func ensure_header():
	if ui.reservations_header_grid == null:
		return
	if ui.reservations_header_grid.get_child_count() == ui.RESERVATION_COLUMNS:
		return
	ui.clear_container(ui.reservations_header_grid)
	ui.reservations_header_grid.columns = ui.RESERVATION_COLUMNS
	ui.reservations_header_grid.add_theme_constant_override("h_separation", 0)
	ui.reservations_header_grid.add_theme_constant_override("v_separation", 0)
	var headers = ["ID", "Izba", "Host", "Osoby", "Noci", "Príchod", "Odchod", "Strava", "Cena stravy", "Cena ubyt.", "Cena extras", "Spolu", "Typ izby", "Požiadavky", "Hodnotenie"]
	var widths = ui.RESERVATION_COLUMN_WIDTHS
	for i in range(headers.size()):
		add_header_cell(headers[i], float(widths[i]), i)


func build_reservation_entries() -> Array:
	var entries = []
	var sorted_reservations = ui.reservation_source.get_sorted_reservations() if ui.reservation_source != null and ui.reservation_source.has_method("get_sorted_reservations") else ui.reservations
	var was_today_new = false
	for i in range(sorted_reservations.size()):
		var reservation = sorted_reservations[i]
		var is_today_new = is_today_new_reservation(reservation)
		if i > 0 and was_today_new and not is_today_new:
			entries.append({"type": "separator"})
		entries.append({"type": "reservation", "reservation": reservation})
		was_today_new = is_today_new
	return entries


func get_visible_entry_window(entries: Array) -> Dictionary:
	if ui.reservations_scroll == null:
		return {"start": 0, "end": entries.size(), "top_height": 0.0, "bottom_height": 0.0}
	var viewport_top = max(float(ui.reservations_scroll.scroll_vertical) - RESERVATION_VIEW_PADDING, 0.0)
	var viewport_bottom = float(ui.reservations_scroll.scroll_vertical) + max(ui.reservations_scroll.size.y, RESERVATION_ROW_HEIGHT) + RESERVATION_VIEW_PADDING
	var start = -1
	var end = -1
	var y = 0.0
	var top_height = 0.0
	var visible_height = 0.0
	for i in range(entries.size()):
		var entry_height = get_entry_height(entries[i]) + RESERVATION_GRID_V_SEPARATION
		if y + entry_height < viewport_top:
			top_height += entry_height
		elif y <= viewport_bottom:
			if start < 0:
				start = i
			end = i + 1
			visible_height += entry_height
		elif end >= 0:
			break
		y += entry_height
	if start < 0:
		start = 0
		end = min(entries.size(), 1)
		visible_height = get_entry_height(entries[0]) if not entries.is_empty() else 0.0
	var total_height = get_entries_total_height(entries)
	var bottom_height = max(total_height - top_height - visible_height, 0.0)
	return {"start": start, "end": end, "top_height": top_height, "bottom_height": bottom_height}


func get_entry_height(entry: Dictionary) -> float:
	if str(entry.get("type", "")) == "separator":
		return 6.0
	return float(RESERVATION_ROW_HEIGHT)


func get_entries_total_height(entries: Array) -> float:
	var total = 0.0
	for entry in entries:
		total += get_entry_height(entry) + RESERVATION_GRID_V_SEPARATION
	return total


func add_spacer_row(widths: Array, height: float):
	if height <= 0.5:
		return
	for width in widths:
		var spacer = Control.new()
		spacer.custom_minimum_size = Vector2(float(width), height)
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.reservations_grid.add_child(spacer)


func add_reservation_row(reservation: Dictionary, widths: Array):
	var row_controls = []
	var row_color = get_reservation_row_color(reservation)
	row_controls.append(add_row_cell(str(reservation["id"]), float(widths[0]), row_color, 0))
	row_controls.append(add_room_selector(reservation))
	row_controls.append(add_row_cell(ui.get_guest_name(reservation), float(widths[2]), row_color, 2))
	row_controls.append(add_row_cell(str(reservation["stay"]["guest_count"]), float(widths[3]), row_color, 3))
	row_controls.append(add_row_cell(str(reservation["stay"]["nights"]), float(widths[4]), row_color, 4))
	row_controls.append(add_row_cell(ui.generator.format_date(reservation["stay"]["arrival"]), float(widths[5]), row_color, 5))
	row_controls.append(add_row_cell(ui.generator.format_date(reservation["stay"]["departure"]), float(widths[6]), row_color, 6))
	row_controls.append(add_row_cell(format_meal_summary(reservation.get("services", {})), float(widths[7]), row_color, 7))
	row_controls.append(add_row_cell(ui.format_table_price(get_meal_price(reservation)), float(widths[8]), row_color, 8))
	row_controls.append(add_row_cell(ui.format_table_price(get_accommodation_price(reservation)), float(widths[9]), row_color, 9))
	row_controls.append(add_row_cell(ui.format_table_price(get_extras_price(reservation)), float(widths[10]), row_color, 10))
	row_controls.append(add_row_cell(ui.format_table_price(get_total_table_price(reservation)), float(widths[11]), row_color, 11, "", true, 14))
	row_controls.append(add_row_cell(ui.get_room_type_request_text(reservation), float(widths[12]), row_color, 12))
	var full_requirements = ui.generator.format_requirements(reservation["requirements"])
	row_controls.append(add_row_cell(ui.shorten_text(full_requirements, 24), float(widths[13]), row_color, 13, full_requirements))
	row_controls.append(add_row_cell(ui.get_reservation_rating_text(reservation), float(widths[14]), row_color, 14))
	rendered_reservation_rows[int(reservation.get("id", -1))] = row_controls


func update_reservation_row(reservation_id: int) -> bool:
	if not rendered_reservation_rows.has(reservation_id):
		return false
	var row_controls = rendered_reservation_rows[reservation_id]
	if not (row_controls is Array) or row_controls.size() < ui.RESERVATION_COLUMNS:
		return false
	var reservation = find_reservation_by_id(reservation_id)
	if reservation.is_empty():
		return false
	var widths = ui.RESERVATION_COLUMN_WIDTHS
	var row_color = get_reservation_row_color(reservation)
	update_row_cell(row_controls[0], str(reservation["id"]), float(widths[0]), row_color, 0)
	update_room_selector(row_controls[1], reservation)
	update_row_cell(row_controls[2], ui.get_guest_name(reservation), float(widths[2]), row_color, 2)
	update_row_cell(row_controls[3], str(reservation["stay"]["guest_count"]), float(widths[3]), row_color, 3)
	update_row_cell(row_controls[4], str(reservation["stay"]["nights"]), float(widths[4]), row_color, 4)
	update_row_cell(row_controls[5], ui.generator.format_date(reservation["stay"]["arrival"]), float(widths[5]), row_color, 5)
	update_row_cell(row_controls[6], ui.generator.format_date(reservation["stay"]["departure"]), float(widths[6]), row_color, 6)
	update_row_cell(row_controls[7], format_meal_summary(reservation.get("services", {})), float(widths[7]), row_color, 7)
	update_row_cell(row_controls[8], ui.format_table_price(get_meal_price(reservation)), float(widths[8]), row_color, 8)
	update_row_cell(row_controls[9], ui.format_table_price(get_accommodation_price(reservation)), float(widths[9]), row_color, 9)
	update_row_cell(row_controls[10], ui.format_table_price(get_extras_price(reservation)), float(widths[10]), row_color, 10)
	update_row_cell(row_controls[11], ui.format_table_price(get_total_table_price(reservation)), float(widths[11]), row_color, 11, "", 14)
	update_row_cell(row_controls[12], ui.get_room_type_request_text(reservation), float(widths[12]), row_color, 12)
	var full_requirements = ui.generator.format_requirements(reservation["requirements"])
	update_row_cell(row_controls[13], ui.shorten_text(full_requirements, 24), float(widths[13]), row_color, 13, full_requirements)
	update_row_cell(row_controls[14], ui.get_reservation_rating_text(reservation), float(widths[14]), row_color, 14)
	return true


func update_row_cell(control: Control, text: String, width: float, row_color: Color, column: int, tooltip = "", font_size = 12):
	if control == null or not is_instance_valid(control):
		return
	control.custom_minimum_size = Vector2(width, RESERVATION_ROW_HEIGHT)
	control.tooltip_text = str(tooltip)
	if control is Label:
		control.text = text
		control.add_theme_color_override("font_color", get_row_font_color(row_color))
		control.add_theme_font_size_override("font_size", font_size)
		control.add_theme_stylebox_override("normal", make_reservation_cell_style(row_color, get_reservation_row_border_color(row_color), column))


func update_room_selector(selector_cell: Control, reservation: Dictionary):
	if selector_cell == null or not is_instance_valid(selector_cell):
		return
	var selector = selector_cell.get_child(0) if selector_cell.get_child_count() > 0 else null
	if not (selector is Button):
		return
	var row_color = get_reservation_row_color(reservation)
	var selector_editable = can_change_room_assignment(reservation)
	selector.text = get_room_selector_text(reservation)
	selector.disabled = not selector_editable
	selector.tooltip_text = "" if selector_editable else "Izbu je možné meniť najneskôr deň pred príchodom."
	if not is_rejected_reservation(reservation) and not is_assignment_complete(reservation):
		selector.add_theme_font_size_override("font_size", 12)
	else:
		selector.remove_theme_font_size_override("font_size")
	apply_reservation_button_style(selector, row_color, 1)


func add_header_cell(text: String, width: float, column: int):
	var parent = ui.reservations_header_grid if ui.reservations_header_grid != null else ui.reservations_grid
	var label = ui.add_grid_label(parent, text, Vector2(width, RESERVATION_HEADER_HEIGHT), null)
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color(0.08, 0.10, 0.12))
	label.add_theme_stylebox_override("normal", make_reservation_cell_style(Color(0.90, 0.93, 0.95), Color(0.64, 0.72, 0.78), column, false))


func add_row_cell(text: String, width: float, row_color: Color, column: int, tooltip = "", bold = false, font_size = 12):
	var label = ui.add_grid_label(ui.reservations_grid, text, Vector2(width, RESERVATION_ROW_HEIGHT), null, false, false, tooltip, bold, font_size)
	label.add_theme_color_override("font_color", get_row_font_color(row_color))
	label.add_theme_stylebox_override("normal", make_reservation_cell_style(row_color, get_reservation_row_border_color(row_color), column))
	return label


func make_reservation_cell_style(bg_color: Color, border_color: Color, column: int, unified_row = true) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = get_reservation_table_cell_color(bg_color)
	style.border_color = border_color
	style.set_border_width_all(1)
	if unified_row:
		style.border_width_left = 0
		style.border_width_right = 0
		style.border_width_top = 1
		style.border_width_bottom = 1
	style.content_margin_left = 7
	style.content_margin_right = 7
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	if column == 0:
		style.border_width_left = 2 if unified_row else style.border_width_left
		style.corner_radius_top_left = 4
		style.corner_radius_bottom_left = 4
	if column == ui.RESERVATION_COLUMNS - 1:
		style.border_width_right = 2 if unified_row else style.border_width_right
		style.corner_radius_top_right = 4
		style.corner_radius_bottom_right = 4
	return style


func get_reservation_table_cell_color(cell_color: Color) -> Color:
	if not should_use_reservation_table_transparency():
		return cell_color
	var result = cell_color
	result.a = min(result.a, RESERVATION_TABLE_CELL_ALPHA)
	return result


func should_use_reservation_table_transparency() -> bool:
	if ui != null and ui.has_method("has_active_reservations_background"):
		return bool(ui.has_active_reservations_background())
	return false


func get_reservation_row_border_color(row_color: Color) -> Color:
	if colors_close(row_color, get_new_reservation_color()):
		return RESERVATION_NEW_BORDER
	return RESERVATION_ROW_BORDER


func get_row_font_color(row_color: Color) -> Color:
	var luminance = row_color.r * 0.299 + row_color.g * 0.587 + row_color.b * 0.114
	if luminance < 0.35:
		return Color.WHITE
	return Color(0.05, 0.07, 0.08)


func colors_close(a: Color, b: Color) -> bool:
	return abs(a.r - b.r) < 0.01 and abs(a.g - b.g) < 0.01 and abs(a.b - b.b) < 0.01 and abs(a.a - b.a) < 0.01


func add_separator(widths: Array):
	for width in widths:
		var separator = ui.add_grid_label(ui.reservations_grid, "", Vector2(float(width), 6), null)
		separator.add_theme_stylebox_override("normal", make_reservation_cell_style(Color(0.30, 0.34, 0.36), Color(0.30, 0.34, 0.36), 0, false))


func add_room_selector(reservation: Dictionary):
	var selector_cell = Control.new()
	selector_cell.custom_minimum_size = Vector2(ui.RESERVATION_COLUMN_WIDTHS[1], RESERVATION_ROW_HEIGHT)
	selector_cell.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	selector_cell.clip_contents = true

	var selector = Button.new()
	var selector_editable = can_change_room_assignment(reservation)
	selector.text = get_room_selector_text(reservation)
	selector.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	selector.add_theme_color_override("font_color", Color.BLACK)
	selector.add_theme_color_override("font_hover_color", Color.BLACK)
	selector.add_theme_color_override("font_focus_color", Color.BLACK)
	selector.add_theme_color_override("font_pressed_color", Color.BLACK)
	if not is_rejected_reservation(reservation) and not is_assignment_complete(reservation):
		selector.add_theme_font_size_override("font_size", 12)
	apply_reservation_button_style(selector, get_reservation_row_color(reservation), 1)
	selector.disabled = not selector_editable
	if not selector_editable:
		selector.tooltip_text = "Izbu je možné meniť najneskôr deň pred príchodom."

	var popup = PopupPanel.new()
	popup.name = "RoomSelectorPopup"
	popup.add_theme_stylebox_override("panel", make_room_selector_popup_style())
	selector.add_child(popup)
	var popup_scroll = ScrollContainer.new()
	popup_scroll.name = "RoomSelectorPopupScroll"
	popup_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	popup_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	popup.add_child(popup_scroll)
	var menu = VBoxContainer.new()
	menu.name = "RoomSelectorPopupMenu"
	menu.custom_minimum_size = Vector2(150, 0)
	popup_scroll.add_child(menu)

	if selector_editable:
		selector.pressed.connect(func(): open_room_selector_popup(int(reservation["id"]), selector, popup, popup_scroll, menu))
	selector_cell.add_child(selector)
	ui.reservations_grid.add_child(selector_cell)
	return selector_cell

func open_room_selector_popup(reservation_id: int, selector: Button, popup: PopupPanel, popup_scroll: ScrollContainer, menu: VBoxContainer):
	var reservation = find_reservation_by_id(reservation_id)
	if reservation.is_empty():
		return
	ui.clear_container(menu)
	var options = get_room_selector_options(reservation)
	for option in options:
		var option_button = Button.new()
		option_button.text = str(option["label"])
		option_button.custom_minimum_size = Vector2(150, 28)
		option_button.add_theme_color_override("font_color", Color.BLACK)
		var state = str(option.get("state", "valid" if bool(option.get("valid", true)) else "invalid"))
		ui.apply_button_style(option_button, get_room_option_color(state))
		var action = str(option["action"])
		var room_number = int(option.get("room_number", 0))
		option_button.pressed.connect(func(): on_room_choice_selected(reservation_id, action, room_number, popup))
		menu.add_child(option_button)
	var popup_height = clamp(options.size() * 30, 32, 360)
	popup_scroll.custom_minimum_size = Vector2(170, popup_height)
	popup.popup(Rect2i(Vector2i(selector.global_position + Vector2(0, selector.size.y)), Vector2i(190, popup_height)))


func make_room_selector_popup_style() -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = ROOM_SELECTOR_BG
	style.border_color = ROOM_SELECTOR_BORDER
	style.set_border_width_all(1)
	style.border_width_bottom = 3
	style.set_corner_radius_all(5)
	style.content_margin_left = 4
	style.content_margin_right = 4
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	return style


func get_room_option_color(state: String) -> Color:
	match state:
		"substitute":
			return Color(0.65, 0.95, 0.65)
		"invalid":
			return Color(1.0, 0.62, 0.62)
		_:
			return Color.WHITE


func apply_reservation_button_style(button: Button, row_color: Color, column: int):
	var border_color = get_reservation_row_border_color(row_color)
	var normal = make_reservation_cell_style(row_color, border_color, column)
	var hover = make_reservation_cell_style(get_room_selector_hover_color(row_color), Color(0.20, 0.58, 1.0), column)
	var pressed = make_reservation_cell_style(row_color.darkened(0.05), border_color, column)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", normal)
	button.add_theme_color_override("font_color", get_row_font_color(row_color))
	button.add_theme_color_override("font_hover_color", get_row_font_color(row_color))
	button.add_theme_color_override("font_focus_color", get_row_font_color(row_color))
	button.add_theme_color_override("font_pressed_color", get_row_font_color(row_color))


func get_room_selector_hover_color(row_color: Color) -> Color:
	return row_color.lerp(Color(0.72, 0.88, 1.0), 0.45)


func get_room_selector_text(reservation: Dictionary) -> String:
	if ui.assignment_manager != null and ui.assignment_manager.has_method("get_room_selector_text"):
		return str(ui.assignment_manager.get_room_selector_text(reservation))
	return "-"


func get_room_selector_options(reservation: Dictionary) -> Array:
	if ui.assignment_manager != null and ui.assignment_manager.has_method("get_room_selector_options"):
		return ui.assignment_manager.get_room_selector_options(reservation)
	return []


func can_change_room_assignment(reservation: Dictionary) -> bool:
	if ui.assignment_manager != null and ui.assignment_manager.has_method("can_change_room_assignment"):
		return bool(ui.assignment_manager.can_change_room_assignment(reservation))
	return int(reservation.get("stay", {}).get("arrival", 0)) > Datum.get_timestamp()


func find_reservation_by_id(reservation_id: int) -> Dictionary:
	if ui.assignment_manager != null and ui.assignment_manager.has_method("find_reservation_by_id"):
		return ui.assignment_manager.find_reservation_by_id(reservation_id)
	return {}


func on_room_choice_selected(reservation_id: int, action: String, room_number: int, popup: PopupPanel):
	if action == "reject" and ui.assignment_manager != null and ui.assignment_manager.has_method("requires_confirmed_rejection_warning") and bool(ui.assignment_manager.requires_confirmed_rejection_warning(reservation_id)):
		if popup != null:
			popup.hide()
		show_confirmed_rejection_confirmation(reservation_id)
		return
	if popup != null:
		popup.hide()
	if ui.assignment_manager == null or not ui.assignment_manager.has_method("apply_room_choice"):
		push_error("ui rezervácie: PriradovanieRezervacii manager sa nenašiel")
		return
	var result = ui.assignment_manager.apply_room_choice(reservation_id, action, room_number)
	print("ui rezervácie: ", str(result.get("message", "výber izby uložený")))
	notify_reservation_changed(reservation_id)

func notify_reservation_changed(reservation_id: int):
	if ui != null and ui.has_method("refresh_after_reservation_assignment_changed"):
		ui.refresh_after_reservation_assignment_changed(reservation_id)
	else:
		update_reservation_row(reservation_id)

func show_confirmed_rejection_confirmation(reservation_id: int):
	hide_confirmed_rejection_confirmation()
	pending_confirmed_rejection_id = reservation_id
	var warning_text = "Naozaj chceš odmietnuť túto potvrdenú rezerváciu?\nHostia môžu zanechať negatívne hodnotenie."
	if ui.assignment_manager != null and ui.assignment_manager.has_method("get_confirmed_rejection_warning_text"):
		warning_text = str(ui.assignment_manager.get_confirmed_rejection_warning_text(reservation_id))

	confirmed_rejection_popup = PopupPanel.new()
	confirmed_rejection_popup.name = "ConfirmedRejectionPopup"
	confirmed_rejection_popup.unresizable = true
	confirmed_rejection_popup.exclusive = true
	confirmed_rejection_popup.min_size = CONFIRMED_REJECTION_POPUP_SIZE
	confirmed_rejection_popup.add_theme_stylebox_override("panel", make_confirmed_rejection_popup_style())
	add_child(confirmed_rejection_popup)

	var content = VBoxContainer.new()
	content.custom_minimum_size = Vector2(420, 128)
	content.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	content.add_theme_constant_override("separation", 12)
	confirmed_rejection_popup.add_child(content)

	var title = Label.new()
	title.text = "Odmietnuť potvrdenú rezerváciu"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", Color.WHITE)
	content.add_child(title)

	var text = Label.new()
	text.text = warning_text
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.add_theme_font_size_override("font_size", 13)
	text.add_theme_color_override("font_color", Color.WHITE)
	content.add_child(text)

	var buttons = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	content.add_child(buttons)

	var yes_button = Button.new()
	yes_button.text = "ÁNO"
	yes_button.custom_minimum_size = Vector2(110, 30)
	apply_confirmed_rejection_button_style(yes_button, true)
	yes_button.pressed.connect(_on_confirmed_rejection_confirmed)
	buttons.add_child(yes_button)

	var no_button = Button.new()
	no_button.text = "NIE"
	no_button.custom_minimum_size = Vector2(110, 30)
	apply_confirmed_rejection_button_style(no_button, false)
	no_button.pressed.connect(_on_confirmed_rejection_canceled)
	buttons.add_child(no_button)

	confirmed_rejection_popup.popup_centered(CONFIRMED_REJECTION_POPUP_SIZE)
	lock_confirmed_rejection_popup_size()
	if ui != null and ui.has_method("guard_modal_popup"):
		ui.guard_modal_popup(confirmed_rejection_popup)


func lock_confirmed_rejection_popup_size():
	if confirmed_rejection_popup == null:
		return
	confirmed_rejection_popup.size = CONFIRMED_REJECTION_POPUP_SIZE
	confirmed_rejection_popup.call_deferred("set_size", CONFIRMED_REJECTION_POPUP_SIZE)


func make_confirmed_rejection_popup_style() -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.025, 0.025, 0.98)
	style.border_color = CONFIRMED_REJECTION_RED
	style.set_border_width_all(2)
	style.set_corner_radius_all(7)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 14
	style.content_margin_bottom = 12
	return style


func apply_confirmed_rejection_button_style(button: Button, primary: bool):
	var normal = StyleBoxFlat.new()
	normal.bg_color = CONFIRMED_REJECTION_RED if primary else Color(0.13, 0.06, 0.06)
	normal.border_color = CONFIRMED_REJECTION_RED.lightened(0.20)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(6)
	var hover = normal.duplicate()
	hover.bg_color = normal.bg_color.lightened(0.12)
	var pressed = normal.duplicate()
	pressed.bg_color = normal.bg_color.darkened(0.10)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", hover)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)


func _on_confirmed_rejection_confirmed():
	if pending_confirmed_rejection_id <= 0:
		hide_confirmed_rejection_confirmation()
		return
	var reservation_id = pending_confirmed_rejection_id
	var result = ui.assignment_manager.apply_room_choice(reservation_id, "reject", 0)
	print("ui rezervácie: ", str(result.get("message", "rezervácia odmietnutá")))
	pending_confirmed_rejection_id = -1
	hide_confirmed_rejection_confirmation()
	notify_reservation_changed(reservation_id)


func _on_confirmed_rejection_canceled():
	pending_confirmed_rejection_id = -1
	hide_confirmed_rejection_confirmation()


func hide_confirmed_rejection_confirmation():
	if confirmed_rejection_popup != null:
		if ui != null and ui.has_method("allow_modal_popup_close"):
			ui.allow_modal_popup_close(confirmed_rejection_popup)
		confirmed_rejection_popup.queue_free()
		confirmed_rejection_popup = null


func get_reservation_row_color(reservation: Dictionary) -> Color:
	var today = Datum.get_timestamp()
	var arrival = int(reservation.get("stay", {}).get("arrival", 0))
	var departure = int(reservation.get("stay", {}).get("departure", 0))
	if is_permanently_rejected_reservation(reservation):
		return Color(0.78, 0.80, 0.82)
	if is_rejected_reservation(reservation):
		return Color(0.48, 0.16, 0.16)
	if departure <= today:
		return Color(0.78, 0.80, 0.82)
	if arrival < today and departure > today:
		return Color(1.0, 0.91, 0.48)
	if not is_assignment_complete(reservation):
		return get_new_reservation_color()
	var requirements_ok = reservation_requirements_fulfilled(reservation)
	if arrival == today:
		return Color(0.55, 0.88, 0.57) if requirements_ok else Color(1.0, 0.74, 0.66)
	return Color(0.78, 0.94, 0.78) if requirements_ok else Color(1.0, 0.82, 0.76)


func get_new_reservation_color() -> Color:
	return Color(0.97, 0.995, 1.0)


func is_rejected_reservation(reservation: Dictionary) -> bool:
	if ui.reservation_source != null and ui.reservation_source.has_method("is_rejected_reservation"):
		return bool(ui.reservation_source.is_rejected_reservation(reservation))
	return str(reservation.get("status", "")) == "rejected_today"


func is_permanently_rejected_reservation(reservation: Dictionary) -> bool:
	if ui.reservation_source != null and ui.reservation_source.has_method("is_permanently_rejected_reservation"):
		return bool(ui.reservation_source.is_permanently_rejected_reservation(reservation))
	return str(reservation.get("status", "")) == "confirmed_rejected"


func is_assignment_complete(reservation: Dictionary) -> bool:
	if ui.assignment_manager != null and ui.assignment_manager.has_method("is_assignment_complete"):
		return bool(ui.assignment_manager.is_assignment_complete(reservation))
	return false


func reservation_requirements_fulfilled(reservation: Dictionary) -> bool:
	if ui.assignment_manager != null and ui.assignment_manager.has_method("reservation_requirements_fulfilled"):
		return bool(ui.assignment_manager.reservation_requirements_fulfilled(reservation))
	return true


func is_today_new_reservation(reservation: Dictionary) -> bool:
	if ui.reservation_source != null and ui.reservation_source.has_method("is_today_new_reservation"):
		return bool(ui.reservation_source.is_today_new_reservation(reservation))
	return false


func format_meal_summary(service_data: Dictionary) -> String:
	if ui.reservation_source != null and ui.reservation_source.has_method("format_meal_summary"):
		return str(ui.reservation_source.format_meal_summary(service_data))
	return "-"


func get_meal_price(reservation: Dictionary) -> float:
	if ui.reservation_source != null and ui.reservation_source.has_method("get_meal_price"):
		return float(ui.reservation_source.get_meal_price(reservation))
	return 0.0


func get_accommodation_price(reservation: Dictionary) -> float:
	if ui.reservation_source != null and ui.reservation_source.has_method("get_accommodation_price"):
		return float(ui.reservation_source.get_accommodation_price(reservation))
	return 0.0


func get_extras_price(reservation: Dictionary) -> float:
	if ui.reservation_source != null and ui.reservation_source.has_method("get_extras_price"):
		return float(ui.reservation_source.get_extras_price(reservation))
	return 0.0


func get_total_table_price(reservation: Dictionary) -> float:
	if ui.reservation_source != null and ui.reservation_source.has_method("get_total_table_price"):
		return float(ui.reservation_source.get_total_table_price(reservation))
	return 0.0
