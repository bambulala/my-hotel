extends Node

var ui


func setup(owner):
	ui = owner


func populate_view():
	if ui.reservations_header_grid != null:
		ui.clear_container(ui.reservations_header_grid)
	ui.clear_container(ui.reservations_grid)
	if ui.reservations_header_grid != null:
		ui.reservations_header_grid.columns = ui.RESERVATION_COLUMNS
	ui.reservations_grid.columns = ui.RESERVATION_COLUMNS
	var headers = ["ID", "Izba", "Host", "Osoby", "Noci", "Príchod", "Odchod", "Strava", "Cena stravy", "Cena ubyt.", "Cena extras", "Spolu", "Typ izby", "Požiadavky", "Hodnotenie"]
	var widths = ui.RESERVATION_COLUMN_WIDTHS
	for i in range(headers.size()):
		ui.add_grid_label(ui.reservations_header_grid if ui.reservations_header_grid != null else ui.reservations_grid, headers[i], Vector2(widths[i], 28), Color(0.92, 0.92, 0.92))
	var sorted_reservations = ui.reservation_source.get_sorted_reservations() if ui.reservation_source != null and ui.reservation_source.has_method("get_sorted_reservations") else ui.reservations
	var was_today_new = false
	for i in range(sorted_reservations.size()):
		var reservation = sorted_reservations[i]
		var is_today_new = is_today_new_reservation(reservation)
		if i > 0 and was_today_new and not is_today_new:
			add_separator(widths)
		var row_color = get_reservation_row_color(reservation)
		ui.add_grid_label(ui.reservations_grid, str(reservation["id"]), Vector2(widths[0], 28), row_color)
		add_room_selector(reservation)
		ui.add_grid_label(ui.reservations_grid, ui.get_guest_name(reservation), Vector2(widths[2], 28), row_color)
		ui.add_grid_label(ui.reservations_grid, str(reservation["stay"]["guest_count"]), Vector2(widths[3], 28), row_color)
		ui.add_grid_label(ui.reservations_grid, str(reservation["stay"]["nights"]), Vector2(widths[4], 28), row_color)
		ui.add_grid_label(ui.reservations_grid, ui.generator.format_date(reservation["stay"]["arrival"]), Vector2(widths[5], 28), row_color)
		ui.add_grid_label(ui.reservations_grid, ui.generator.format_date(reservation["stay"]["departure"]), Vector2(widths[6], 28), row_color)
		ui.add_grid_label(ui.reservations_grid, format_meal_summary(reservation.get("services", {})), Vector2(widths[7], 28), row_color)
		ui.add_grid_label(ui.reservations_grid, ui.format_table_price(get_meal_price(reservation)), Vector2(widths[8], 28), row_color)
		ui.add_grid_label(ui.reservations_grid, ui.format_table_price(get_accommodation_price(reservation)), Vector2(widths[9], 28), row_color)
		ui.add_grid_label(ui.reservations_grid, ui.format_table_price(get_extras_price(reservation)), Vector2(widths[10], 28), row_color)
		ui.add_grid_label(ui.reservations_grid, ui.format_table_price(get_total_table_price(reservation)), Vector2(widths[11], 28), row_color, false, false, "", true, 14)
		ui.add_grid_label(ui.reservations_grid, ui.get_room_type_request_text(reservation), Vector2(widths[12], 28), row_color)
		var full_requirements = ui.generator.format_requirements(reservation["requirements"])
		ui.add_grid_label(ui.reservations_grid, ui.shorten_text(full_requirements, 24), Vector2(widths[13], 28), row_color, false, false, full_requirements)
		ui.add_grid_label(ui.reservations_grid, ui.get_reservation_rating_text(reservation), Vector2(widths[14], 28), row_color)
		was_today_new = is_today_new
	print("ui debug: rezervácie view naplnený")


func add_separator(widths: Array):
	for width in widths:
		ui.add_grid_label(ui.reservations_grid, "", Vector2(float(width), 4), Color.BLACK)


func add_room_selector(reservation: Dictionary):
	var selector_cell = Control.new()
	selector_cell.custom_minimum_size = Vector2(ui.RESERVATION_COLUMN_WIDTHS[1], 28)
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
	ui.apply_button_style(selector, get_reservation_row_color(reservation))
	selector.disabled = not selector_editable
	if not selector_editable:
		selector.tooltip_text = "Izbu je možné meniť najneskôr deň pred príchodom."

	var popup = PopupPanel.new()
	popup.name = "RoomSelectorPopup"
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


func get_room_option_color(state: String) -> Color:
	match state:
		"substitute":
			return Color(0.65, 0.95, 0.65)
		"invalid":
			return Color(1.0, 0.62, 0.62)
		_:
			return Color.WHITE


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
	if popup != null:
		popup.hide()
	if ui.assignment_manager == null or not ui.assignment_manager.has_method("apply_room_choice"):
		push_error("ui rezervácie: PriradovanieRezervacii manager sa nenašiel")
		return
	var result = ui.assignment_manager.apply_room_choice(reservation_id, action, room_number)
	print("ui rezervácie: ", str(result.get("message", "výber izby uložený")))
	ui.request_refresh_all_views()


func get_reservation_row_color(reservation: Dictionary) -> Color:
	var today = Datum.get_timestamp()
	var arrival = int(reservation.get("stay", {}).get("arrival", 0))
	var departure = int(reservation.get("stay", {}).get("departure", 0))
	if is_rejected_reservation(reservation):
		return Color(0.45, 0.04, 0.04)
	if departure <= today:
		return Color(0.72, 0.72, 0.72)
	if arrival < today and departure > today:
		return Color(1.0, 0.64, 0.52)
	if not is_assignment_complete(reservation):
		return Color.WHITE
	var requirements_ok = reservation_requirements_fulfilled(reservation)
	if arrival == today:
		return Color(0.36, 0.86, 0.36) if requirements_ok else Color(1.0, 0.86, 0.18)
	return Color(0.70, 0.93, 0.70) if requirements_ok else Color(1.0, 0.94, 0.42)


func is_rejected_reservation(reservation: Dictionary) -> bool:
	if ui.reservation_source != null and ui.reservation_source.has_method("is_rejected_reservation"):
		return bool(ui.reservation_source.is_rejected_reservation(reservation))
	return str(reservation.get("status", "")) == "rejected_today"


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
